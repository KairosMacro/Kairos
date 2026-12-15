#include "font_templates.hpp"
#include "hive_prompt_masks.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <new>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace {

std::mutex g_trace_mu;
std::string g_trace_log_path;
std::string g_trace_tag;

constexpr double MIN_MARKER_GRAY = 0.42;
constexpr double MIN_MARKER_QUALITY = 0.38;
constexpr double MIN_DIGIT_GRAY = 0.40;
constexpr double MIN_DIGIT_QUALITY = 0.35;
constexpr double INK_LOW_CUTOFF = 110.0;
constexpr double INK_RANGE = 133.0;
constexpr float STROKE_THRESHOLD = 0.30f;
constexpr float OUTLINE_THRESHOLD = 0.10f;
constexpr float DIST_INF = 1e9f;
constexpr int MAX_ROI_WIDTH = 160;
constexpr int MAX_ROI_HEIGHT = 96;
constexpr int MAX_GLYPH_GAP = 8;

struct GlyphRef {
	int label;
	int w;
	int h;
	double calibration;
	std::vector<float> tmpl;
	std::vector<uint8_t> outline;
	std::vector<uint8_t> strokes;
	std::vector<float> dist;
	int stroke_pixels;
	int mask_count;
	double tmpl_mean;
	double tmpl_norm;
	std::vector<float> tmpl_centered;
};

struct RoiSample {
	int w;
	int h;
	std::vector<float> gray;
	std::vector<float> ink;
	std::vector<uint8_t> strokes;
	std::vector<float> dist;
};

struct DigitHit {
	int digit;
	int x;
	int y;
	int w;
	int h;
	double quality;
};

static void compute_edt_1d(const float *f, float *d, int n) {
	std::vector<int> v(n);
	std::vector<float> z(n + 1);
	int k = 0;
	v[0] = 0;
	z[0] = -DIST_INF;
	z[1] = DIST_INF;

	for (int q = 1; q < n; ++q) {
		float s = 0.0f;
		while (true) {
			int r = v[k];
			s = ((f[q] + static_cast<float>(q * q)) -
					 (f[r] + static_cast<float>(r * r))) /
				static_cast<float>(2 * (q - r));
			if (s > z[k]) break;
			--k;
		}
		++k;
		v[k] = q;
		z[k] = s;
		z[k + 1] = DIST_INF;
	}

	k = 0;
	for (int q = 0; q < n; ++q) {
		while (z[k + 1] < static_cast<float>(q))
			++k;
		float dx = static_cast<float>(q - v[k]);
		d[q] = dx * dx + f[v[k]];
	}
}

static std::vector<float> compute_l2_edt(
	const std::vector<uint8_t> &fg, int w, int h) {
	std::vector<float> grid(static_cast<size_t>(w) * h, DIST_INF);
	for (int i = 0; i < w * h; ++i) {
		if (fg[i]) grid[i] = 0.0f;
	}

	std::vector<float> col_in(h);
	std::vector<float> col_out(h);
	for (int x = 0; x < w; ++x) {
		for (int y = 0; y < h; ++y)
			col_in[y] = grid[y * w + x];
		compute_edt_1d(col_in.data(), col_out.data(), h);
		for (int y = 0; y < h; ++y)
			grid[y * w + x] = col_out[y];
	}

	std::vector<float> row_in(w);
	std::vector<float> row_out(w);
	for (int y = 0; y < h; ++y) {
		for (int x = 0; x < w; ++x)
			row_in[x] = grid[y * w + x];
		compute_edt_1d(row_in.data(), row_out.data(), w);
		for (int x = 0; x < w; ++x)
			grid[y * w + x] = std::sqrt(row_out[x]);
	}

	return grid;
}

static GlyphRef build_glyph_ref(const GlyphTemplate &g) {
	GlyphRef r;
	r.label = g.label;
	r.w = g.width;
	r.h = g.height;
	r.calibration = g.calibration;

	const int n = r.w * r.h;
	r.tmpl.assign(n, 0.0f);
	r.outline.assign(n, 0);
	r.strokes.assign(n, 0);
	r.stroke_pixels = 0;

	for (int y = 0; y < r.h; ++y) {
		std::uint64_t row_bits = g.rows[y];
		for (int x = 0; x < r.w; ++x) {
			float v = static_cast<float>((row_bits >> (2 * x)) & 3ULL) / 3.0f;
			r.tmpl[y * r.w + x] = v;
			if (v > STROKE_THRESHOLD) {
				r.strokes[y * r.w + x] = 1;
				++r.stroke_pixels;
			}
		}
	}

	for (int y = 0; y < r.h; ++y) {
		for (int x = 0; x < r.w; ++x) {
			float max_v = 0.0f;
			for (int dy = -1; dy <= 1; ++dy) {
				int ny = y + dy;
				if (ny < 0 || ny >= r.h) continue;
				for (int dx = -1; dx <= 1; ++dx) {
					int nx = x + dx;
					if (nx < 0 || nx >= r.w) continue;
					max_v = std::max(max_v, r.tmpl[ny * r.w + nx]);
				}
			}
			if (max_v > OUTLINE_THRESHOLD) r.outline[y * r.w + x] = 1;
		}
	}

	r.dist = compute_l2_edt(r.strokes, r.w, r.h);

	double sum = 0.0;
	r.mask_count = 0;
	for (int i = 0; i < n; ++i) {
		if (!r.outline[i]) continue;
		sum += r.tmpl[i];
		++r.mask_count;
	}
	r.tmpl_mean = (r.mask_count > 0) ? (sum / r.mask_count) : 0.0;
	r.tmpl_centered.assign(n, 0.0f);
	double norm_sq = 0.0;
	for (int i = 0; i < n; ++i) {
		if (!r.outline[i]) continue;
		double d = r.tmpl[i] - r.tmpl_mean;
		r.tmpl_centered[i] = static_cast<float>(d);
		norm_sq += d * d;
	}
	r.tmpl_norm = std::sqrt(norm_sq);
	return r;
}

static const std::vector<GlyphRef> &get_glyph_refs() {
	static const std::vector<GlyphRef> refs = []() {
		std::vector<GlyphRef> out;
		out.reserve(GLYPH_BANK.size());
		for (const auto &g : GLYPH_BANK) {
			if (g.width > 0 && g.height > 0) out.push_back(build_glyph_ref(g));
		}
		return out;
	}();
	return refs;
}

static bool sample_roi(const uint8_t *bgra, int img_w, int img_h, int stride,
	int x1, int y1, int x2, int y2, double scale, RoiSample &out) {
	if (!bgra || img_w <= 0 || img_h <= 0 || stride <= 0) return false;
	if (scale < 0.5 || scale > 4.0) scale = 1.0;

	int rx1 = std::max(0, x1);
	int ry1 = std::max(0, y1);
	int rx2 = std::min(img_w, x2);
	int ry2 = std::min(img_h, y2);
	int src_w = rx2 - rx1;
	int src_h = ry2 - ry1;
	if (src_w <= 4 || src_h <= 4) return false;

	int dst_w =
		std::clamp(static_cast<int>(std::round(src_w / scale)), 1, MAX_ROI_WIDTH);
	int dst_h = std::clamp(
		static_cast<int>(std::round(src_h / scale)), 1, MAX_ROI_HEIGHT);
	out.w = dst_w;
	out.h = dst_h;
	const int n = dst_w * dst_h;
	out.gray.assign(n, 0.0f);
	out.ink.assign(n, 0.0f);
	out.strokes.assign(n, 0);

	for (int dy = 0; dy < dst_h; ++dy) {
		double sy0 = ry1 + dy * scale;
		double sy1 = std::min(static_cast<double>(ry2), sy0 + scale);
		int iy0 = std::max(ry1, static_cast<int>(std::floor(sy0)));
		int iy1 = std::min(ry2 - 1, static_cast<int>(std::floor(sy1 - 1e-6)));
		if (iy1 < iy0) iy1 = iy0;

		for (int dx = 0; dx < dst_w; ++dx) {
			double sx0 = rx1 + dx * scale;
			double sx1 = std::min(static_cast<double>(rx2), sx0 + scale);
			int ix0 = std::max(rx1, static_cast<int>(std::floor(sx0)));
			int ix1 = std::min(rx2 - 1, static_cast<int>(std::floor(sx1 - 1e-6)));
			if (ix1 < ix0) ix1 = ix0;

			double sum_r = 0.0, sum_g = 0.0, sum_b = 0.0;
			int cnt = 0;
			for (int sy = iy0; sy <= iy1; ++sy) {
				const uint8_t *row = bgra + static_cast<size_t>(sy) * stride;
				for (int sx = ix0; sx <= ix1; ++sx) {
					const uint8_t *px = row + sx * 4;
					sum_b += px[0];
					sum_g += px[1];
					sum_r += px[2];
					++cnt;
				}
			}
			double r = sum_r / cnt;
			double g = sum_g / cnt;
			double b = sum_b / cnt;
			double gray_v = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
			double lo = std::min({r, g, b});
			double ink_v = std::clamp((lo - INK_LOW_CUTOFF) / INK_RANGE, 0.0, 1.0);

			int idx = dy * dst_w + dx;
			out.gray[idx] = static_cast<float>(gray_v);
			out.ink[idx] = static_cast<float>(ink_v);
			if (ink_v > STROKE_THRESHOLD) out.strokes[idx] = 1;
		}
	}

	out.dist = compute_l2_edt(out.strokes, dst_w, dst_h);
	return true;
}

static double masked_ncc(const std::vector<float> &img, int img_w, int ox,
	int oy, const GlyphRef &ref) {
	if (ref.mask_count <= 0 || ref.tmpl_norm <= 1e-6) return -1.0;

	double sum_i = 0.0;
	double sum_ii = 0.0;
	double sum_it = 0.0;

	for (int ty = 0; ty < ref.h; ++ty) {
		const float *img_row = img.data() + (oy + ty) * img_w + ox;
		const int ref_off = ty * ref.w;
		for (int tx = 0; tx < ref.w; ++tx) {
			int r_idx = ref_off + tx;
			if (!ref.outline[r_idx]) continue;
			double iv = img_row[tx];
			sum_i += iv;
			sum_ii += iv * iv;
			sum_it += iv * ref.tmpl_centered[r_idx];
		}
	}

	double var_i = sum_ii - (sum_i * sum_i) / ref.mask_count;
	if (var_i <= 1e-6) return -1.0;
	return sum_it / (std::sqrt(var_i) * ref.tmpl_norm);
}

static double chamfer_error(
	const RoiSample &roi, int ox, int oy, const GlyphRef &ref) {
	if (ref.stroke_pixels <= 0) return 10.0;

	double missing_sum = 0.0;
	double extra_sum = 0.0;
	int obs_count = 0;

	for (int ty = 0; ty < ref.h; ++ty) {
		const int roi_row = (oy + ty) * roi.w + ox;
		const int ref_row = ty * ref.w;
		for (int tx = 0; tx < ref.w; ++tx) {
			int r_idx = ref_row + tx;
			int o_idx = roi_row + tx;
			if (ref.strokes[r_idx]) missing_sum += roi.dist[o_idx];
			if (roi.strokes[o_idx]) {
				extra_sum += ref.dist[r_idx];
				++obs_count;
			}
		}
	}

	if (obs_count == 0) return 10.0;

	double missing = missing_sum / ref.stroke_pixels;
	double extra = extra_sum / obs_count;
	double coverage = std::min(1.0, (2.0 * obs_count) / ref.stroke_pixels);
	return (0.5 * missing + 0.5 * extra) * coverage * coverage;
}

static bool find_marker(const RoiSample &roi, const std::vector<GlyphRef> &refs,
	int target_label, double min_gray, double min_quality, int min_x,
	int max_search_x, int &out_x, int &out_y, int &out_w, int &out_h,
	double *out_q = nullptr) {
	double best_q = min_quality;
	bool found = false;

	for (const auto &ref : refs) {
		if (ref.label != target_label) continue;
		if (ref.w > roi.w || ref.h > roi.h) continue;

		const int max_y = roi.h - ref.h;
		const int start_x = std::max(0, min_x);
		const int max_x = std::min(
			roi.w - ref.w, (max_search_x >= 0) ? max_search_x : (roi.w - ref.w));
		for (int y = 0; y <= max_y; ++y) {
			for (int x = start_x; x <= max_x; ++x) {
				double gray_s = masked_ncc(roi.gray, roi.w, x, y, ref);
				if (gray_s < min_gray) continue;
				double ink_s = masked_ncc(roi.ink, roi.w, x, y, ref);
				if (ink_s < 0.0) continue;
				int dark_px = 0;
				for (int ty = 0; ty < ref.h; ++ty) {
					for (int tx = 0; tx < ref.w; ++tx) {
						if (ref.outline[ty * ref.w + tx] &&
							roi.gray[(y + ty) * roi.w + (x + tx)] < 0.46f &&
							roi.ink[(y + ty) * roi.w + (x + tx)] < 0.30f)
							++dark_px;
					}
				}
				if (dark_px < 2) continue;
				double err = chamfer_error(roi, x, y, ref);
				double q =
					0.35 * gray_s + 0.65 * ink_s - 0.1 * err - ref.calibration;
				if (q > best_q) {
					best_q = q;
					out_x = x;
					out_y = y;
					out_w = ref.w;
					out_h = ref.h;
					if (out_q) *out_q = q;
					found = true;
				}
			}
		}
	}
	return found;
}

static int decode_digits(const RoiSample &roi,
	const std::vector<GlyphRef> &refs, int start_x, int max_end_x, int anchor_y,
	int anchor_h, bool use_y_band, int marker_end_x, int default_val,
	std::string *trace_out = nullptr, int min_val = 0, int max_val = 0) {
	const int min_y = use_y_band ? std::max(0, anchor_y - 5) : 0;

	std::vector<DigitHit> candidates;
	for (const auto &ref : refs) {
		if (ref.label < 0 || ref.label > 9) continue;
		if (ref.w > roi.w || ref.h > roi.h) continue;
		if (use_y_band && max_val > 0 && max_val <= 99 && ref.h < 13) continue;
		if (use_y_band && max_val >= 100 && max_val <= 999 && ref.h < 11)
			continue;
		if (use_y_band && anchor_h >= 8 &&
			(ref.h < anchor_h - 1 || ref.h > anchor_h + 5))
			continue;

		const int max_y =
			use_y_band ? std::min(roi.h - ref.h, anchor_y + 2) : (roi.h - ref.h);
		const int max_x = (max_end_x >= 0)
			? std::min(roi.w - ref.w, max_end_x - ref.w + 2)
			: (roi.w - ref.w);
		for (int y = min_y; y <= max_y; ++y) {
			for (int x = start_x; x <= max_x; ++x) {
				double gray_s = masked_ncc(roi.gray, roi.w, x, y, ref);
				if (gray_s < MIN_DIGIT_GRAY) continue;
				double ink_s = masked_ncc(roi.ink, roi.w, x, y, ref);
				if (ink_s < 0.0) continue;
				int left_dark = 0;
				int right_dark = 0;
				const int half_w = ref.w / 2;
				const float dark_thresh = (ref.label == 1) ? 0.46f : 0.36f;
				for (int ty = 0; ty < ref.h; ++ty) {
					for (int tx = 0; tx < ref.w; ++tx) {
						if (ref.outline[ty * ref.w + tx] &&
							roi.gray[(y + ty) * roi.w + (x + tx)] < dark_thresh) {
							if (tx < half_w)
								++left_dark;
							else
								++right_dark;
						}
					}
				}
				if (ref.label == 1) {
					if (left_dark + right_dark < 2) continue;
				} else if (left_dark + right_dark < 3 || left_dark < 2 ||
					right_dark < 2) {
					continue;
				}
				int white_px = 0;
				for (int ty = 0; ty < ref.h; ++ty) {
					for (int tx = 0; tx < ref.w; ++tx) {
						if (ref.strokes[ty * ref.w + tx] &&
							roi.ink[(y + ty) * roi.w + (x + tx)] >= 0.55f)
							++white_px;
					}
				}
				if (white_px < 3) continue;
				double err = chamfer_error(roi, x, y, ref);
				double q =
					0.35 * gray_s + 0.65 * ink_s - 0.1 * err - ref.calibration;
				if (ref.label == 2 || ref.label == 9) {
					int bot_right_hits = 0;
					const int by = y + ref.h - 2;
					for (int bx = x + std::max(0, ref.w - 3); bx <= x + ref.w - 2;
						++bx) {
						if (roi.ink[by * roi.w + bx] >= 0.50f) ++bot_right_hits;
					}
					int upper_left_hits = 0;
					const int ul_y_end = y + std::max(4, ref.h / 2);
					for (int uy = y + 3; uy < ul_y_end; ++uy) {
						for (int ux = x + 1; ux <= x + std::min(2, ref.w - 2); ++ux) {
							if (roi.ink[uy * roi.w + ux] >= 0.50f) ++upper_left_hits;
						}
					}
					if (ref.label == 9 && bot_right_hits >= 2 &&
						upper_left_hits == 0)
						q -= 0.18;
					else if (ref.label == 2 && upper_left_hits >= 2 &&
						bot_right_hits == 0)
						q -= 0.18;
					else if (ref.label == 2 && bot_right_hits >= 2 &&
						upper_left_hits == 0)
						q += 0.06;
				}
				if (ref.label == 0 || ref.label == 3) {
					const int cy0 = y + std::max(2, ref.h / 2 - 1);
					const int cy1 = std::min(y + ref.h - 3, y + ref.h / 2 + 1);
					const int cx0 = x + std::max(2, ref.w / 2 - 1);
					const int cx1 = std::min(x + ref.w - 3, x + ref.w / 2 + 1);
					bool has_center_bar = false;
					for (int cy = cy0; cy <= cy1 && !has_center_bar; ++cy) {
						for (int cx = cx0; cx <= cx1; ++cx) {
							if (roi.ink[cy * roi.w + cx] >= 0.45f) {
								has_center_bar = true;
								break;
							}
						}
					}
					bool has_mid_left = false;
					int mid_left_ink_rows = 0;
					int mid_left_dark_px = 0;
					for (int ly = cy0; ly <= cy1; ++ly) {
						bool row_ink = false;
						const int lx = x + std::min(2, ref.w - 2);
						if (roi.ink[ly * roi.w + lx] >= 0.45f) row_ink = true;
						if (roi.gray[ly * roi.w + lx] < 0.45f) ++mid_left_dark_px;
						if (row_ink) {
							has_mid_left = true;
							++mid_left_ink_rows;
						}
					}
					const bool solid_left_bar =
						(mid_left_ink_rows == (cy1 - cy0 + 1)) &&
						(mid_left_dark_px == 0);
					if (ref.label == 0 && has_center_bar && !has_mid_left)
						q -= 0.20;
					else if (ref.label == 3 && solid_left_bar)
						q -= 0.20;
				}
				if (ref.label == 3 || ref.label == 8) {
					const int uy = y + std::min(4, std::max(3, ref.h / 2 - 1));
					const int ly = y + std::min(ref.h - 4, ref.h / 2 + 2);
					float ul_ink = 0.0f;
					float ll_ink = 0.0f;
					for (int lx = x + 2; lx <= x + std::min(3, ref.w - 2); ++lx) {
						ul_ink = std::max(ul_ink, roi.ink[uy * roi.w + lx]);
						ll_ink = std::max(ll_ink, roi.ink[ly * roi.w + lx]);
					}
					if (ref.label == 8 && (ul_ink < 0.25f || ll_ink < 0.30f))
						q -= 0.15;
					else if (ref.label == 3 && ul_ink >= 0.45f && ll_ink >= 0.45f)
						q -= 0.15;
				}
				if (q <= MIN_DIGIT_QUALITY) continue;
				if (ref.label == 1 && q <= 0.60) continue;
				if (ref.label == 1) {
					bool is_border_line = false;
					int mid_x = x + ref.w / 2;
					bool top_bleed = (y > 0) &&
						(roi.strokes[(y - 1) * roi.w + mid_x] != 0) &&
						(roi.strokes[y * roi.w + mid_x] != 0);
					bool bot_bleed = (y + ref.h < roi.h) &&
						(roi.strokes[(y + ref.h) * roi.w + mid_x] != 0) &&
						(roi.strokes[(y + ref.h - 1) * roi.w + mid_x] != 0);
					if (top_bleed && bot_bleed) is_border_line = true;
					if (!is_border_line) {
						int active_rows = 0;
						int stem_h = std::max(1, ref.h - 2);
						for (int ry = y + 1; ry < y + ref.h - 1; ++ry) {
							bool row_hit = false;
							for (int cx = x + 1; cx < x + ref.w - 1; ++cx) {
								if (roi.strokes[ry * roi.w + cx] &&
									roi.gray[ry * roi.w + cx] >= 0.72f) {
									row_hit = true;
									break;
								}
							}
							if (row_hit) ++active_rows;
						}
						if (active_rows * 10 < stem_h * 7) is_border_line = true;
					}
					if (!is_border_line) {
						bool has_top_nonwhite =
							(roi.ink[y * roi.w + mid_x] < 0.35f) ||
							(y + 1 < roi.h &&
								roi.ink[(y + 1) * roi.w + mid_x] < 0.35f) ||
							(y > 0 && roi.ink[(y - 1) * roi.w + mid_x] < 0.35f);
						if (!has_top_nonwhite) is_border_line = true;
					}
					if (!is_border_line) {
						int left_dark_rows = 0;
						int right_dark_rows = 0;
						for (int ry = y + 2; ry < y + ref.h - 2; ++ry) {
							bool has_left_nonwhite = false;
							for (int cx = x; cx < mid_x; ++cx) {
								if (roi.ink[ry * roi.w + cx] < 0.35f) {
									has_left_nonwhite = true;
									break;
								}
							}
							if (has_left_nonwhite) ++left_dark_rows;
							bool has_right_nonwhite = false;
							for (int cx = mid_x + 1; cx < x + ref.w; ++cx) {
								if (roi.ink[ry * roi.w + cx] < 0.35f) {
									has_right_nonwhite = true;
									break;
								}
							}
							if (has_right_nonwhite) ++right_dark_rows;
						}
						if (left_dark_rows < 2 || right_dark_rows < 2)
							is_border_line = true;
					}
					if (is_border_line) continue;
				}
				candidates.push_back({ref.label, x, y, ref.w, ref.h, q});
			}
		}
	}

	if (candidates.empty()) return default_val;

	std::sort(candidates.begin(), candidates.end(),
		[](const DigitHit &a, const DigitHit &b) {
			double ta = (a.digit != 1)
				? ((a.digit == 0) ? (a.quality >= 0.65 ? 0.08 : 0.0)
										: (a.quality >= 0.65 ? 0.08 : 0.0))
				: 0.0;
			double tb = (b.digit != 1)
				? ((b.digit == 0) ? (b.quality >= 0.65 ? 0.08 : 0.0)
										: (b.quality >= 0.65 ? 0.08 : 0.0))
				: 0.0;
			double sa = ta + a.quality + (a.digit != 1 ? 0.008 * a.w : 0.0);
			double sb = tb + b.quality + (b.digit != 1 ? 0.008 * b.w : 0.0);
			return sa > sb;
		});

	const int baseline_y = use_y_band ? anchor_y : candidates.front().y;
	const int primary_h = candidates.front().h;
	const double primary_q = candidates.front().quality;
	std::vector<DigitHit> chosen;
	for (const auto &c : candidates) {
		if (std::abs(c.y - baseline_y) > (use_y_band ? 5 : 3)) continue;
		if (!use_y_band && std::abs(c.h - primary_h) > 2) continue;
		if (!use_y_band && primary_q >= 0.70 && c.quality < 0.48) continue;
		bool overlaps = false;
		for (const auto &k : chosen) {
			int left = std::max(c.x, k.x);
			int right = std::min(c.x + c.w - 2, k.x + k.w - 2);
			int max_pad_overlap = 1;
			if (right - left > max_pad_overlap) {
				overlaps = true;
				break;
			}
			if (c.digit == 1 && k.digit == 1 &&
				std::abs((c.x + c.w / 2) - (k.x + k.w / 2)) < 3) {
				overlaps = true;
				break;
			}
		}
		if (!overlaps) chosen.push_back(c);
	}

	if (chosen.empty()) return default_val;

	int best_x = chosen.front().x;
	std::sort(chosen.begin(), chosen.end(),
		[](const DigitHit &a, const DigitHit &b) { return a.x < b.x; });

	size_t start_idx = 0;
	size_t end_idx = chosen.size();
	if (marker_end_x < 0) {
		size_t seed = 0;
		for (size_t i = 0; i < chosen.size(); ++i) {
			if (chosen[i].x == best_x) {
				seed = i;
				break;
			}
		}
		start_idx = seed;
		while (start_idx > 0) {
			int gap = chosen[start_idx].x -
				(chosen[start_idx - 1].x + chosen[start_idx - 1].w - 2);
			if (gap > 3) break;
			--start_idx;
		}
		end_idx = seed + 1;
		while (end_idx < chosen.size()) {
			int gap = chosen[end_idx].x -
				(chosen[end_idx - 1].x + chosen[end_idx - 1].w - 2);
			if (gap > 3) break;
			++end_idx;
		}
	}

	int value = 0;
	int prev_end = (marker_end_x >= 0)
		? marker_end_x
		: (chosen[start_idx].x + chosen[start_idx].w - 2);
	int count = 0;
	for (size_t i = start_idx; i < end_idx; ++i) {
		const auto &d = chosen[i];
		if (count > 0 || marker_end_x >= 0) {
			if ((d.x - prev_end) > MAX_GLYPH_GAP) break;
		}
		value = value * 10 + d.digit;
		prev_end = d.x + d.w - 2;
		++count;
		if (count >= 4) break;
	}

	if (trace_out) {
		char buf[160];
		*trace_out = "digits=[";
		for (size_t i = start_idx; i < end_idx; ++i) {
			const auto &d = chosen[i];
			if (i > start_idx) *trace_out += ", ";
			double alt_q = -1.0;
			int alt_d = -1;
			for (const auto &cand : candidates) {
				if (cand.digit == d.digit) continue;
				if (std::abs(cand.x - d.x) <= 2 && std::abs(cand.y - d.y) <= 2 &&
					cand.quality > alt_q) {
					alt_q = cand.quality;
					alt_d = cand.digit;
				}
			}
			if (alt_d >= 0) {
				std::snprintf(buf, sizeof(buf), "%d@%d,%d(%dx%d):%.2f|alt=%d:%.2f",
					d.digit, d.x, d.y, d.w, d.h, d.quality, alt_d, alt_q);
			} else {
				std::snprintf(buf, sizeof(buf), "%d@%d,%d(%dx%d):%.2f", d.digit,
					d.x, d.y, d.w, d.h, d.quality);
			}
			*trace_out += buf;
		}
		*trace_out += "]";
	}

	if (count == 0) return default_val;
	if (marker_end_x >= 0 && value <= 1) return default_val;
	if (max_val > 0 && (value < min_val || value > max_val)) return default_val;
	return value;
}

static void write_trace_line(const std::string &log_path,
	const std::string &tag, int x1, int y1, int x2, int y2, int mode, int result,
	const std::string &marker_info, const std::string &digits_info) {
	if (log_path.empty()) return;
	FILE *fp = std::fopen(log_path.c_str(), "a");
	if (!fp) return;
	std::fprintf(fp, "[%s] roi=(%d,%d..%d,%d) mode=%d -> %d | %s | %s\n",
		tag.empty() ? "-" : tag.c_str(), x1, y1, x2, y2, mode, result,
		marker_info.c_str(), digits_info.c_str());
	std::fclose(fp);
}

} // namespace

extern "C" __declspec(dllexport) int __stdcall screen_detect_version() {
	return 1;
}

extern "C" __declspec(dllexport) void __stdcall set_digit_trace_log(
	const char *path) {
	std::lock_guard<std::mutex> lk(g_trace_mu);
	g_trace_log_path = (path && path[0]) ? path : "";
}

extern "C" __declspec(dllexport) void __stdcall set_digit_trace_tag(
	const char *tag) {
	std::lock_guard<std::mutex> lk(g_trace_mu);
	g_trace_tag = (tag && tag[0]) ? tag : "";
}

static int read_digits_impl(const uint8_t *bgra, int img_w, int img_h,
	int stride, int x1, int y1, int x2, int y2, double scale, int require_x,
	int default_val, int min_val, int max_val) {
	std::string log_path;
	std::string tag;
	{
		std::lock_guard<std::mutex> lk(g_trace_mu);
		log_path = g_trace_log_path;
		tag = g_trace_tag;
	}
	const bool do_trace = !log_path.empty();
	std::string *d_trace = do_trace ? new std::string() : nullptr;

	RoiSample roi;
	if (!sample_roi(bgra, img_w, img_h, stride, x1, y1, x2, y2, scale, roi)) {
		if (do_trace) {
			write_trace_line(log_path, tag, x1, y1, x2, y2, require_x, default_val,
				"marker=roi_fail", "digits=[]");
			delete d_trace;
		}
		return default_val;
	}

	const auto &refs = get_glyph_refs();
	if (require_x == 0) {
		int val = decode_digits(roi, refs, 0, -1, 0, 0, false, -1, default_val,
			d_trace, min_val, max_val);
		if (do_trace) {
			write_trace_line(log_path, tag, x1, y1, x2, y2, require_x, val,
				"marker=none", *d_trace);
			delete d_trace;
		}
		return val;
	}

	if (require_x == 2 || require_x == 3) {
		int px = 0, py = 0, pw = 0, ph = 0;
		double pq = 0.0;
		const int pct_min_x = roi.w / 3;
		if (find_marker(
				 roi, refs, -2, 0.36, 0.28, pct_min_x, -1, px, py, pw, ph, &pq)) {
			int val = decode_digits(roi, refs, 0, px, py, ph, true, -1,
				default_val, d_trace, min_val, max_val);
			if (do_trace) {
				char mbuf[80];
				std::snprintf(mbuf, sizeof(mbuf), "marker=%%@%d,%d(%dx%d):%.2f", px,
					py, pw, ph, pq);
				write_trace_line(
					log_path, tag, x1, y1, x2, y2, require_x, val, mbuf, *d_trace);
				delete d_trace;
			}
			return val;
		}
		if (require_x == 3) {
			if (do_trace) {
				write_trace_line(log_path, tag, x1, y1, x2, y2, require_x,
					default_val, "marker=%_miss", "digits=[]");
				delete d_trace;
			}
			return default_val;
		}
		int val = decode_digits(roi, refs, 0, -1, 0, 0, false, -1, default_val,
			d_trace, min_val, max_val);
		if (do_trace) {
			write_trace_line(log_path, tag, x1, y1, x2, y2, require_x, val,
				"marker=%_fallback", *d_trace);
			delete d_trace;
		}
		return val;
	}

	int mx = 0, my = 0, mw = 0, mh = 0;
	double mq = 0.0;
	const int x_max_x = (roi.w * 2) / 3;
	if (!find_marker(roi, refs, -1, MIN_MARKER_GRAY, MIN_MARKER_QUALITY, 0,
			 x_max_x, mx, my, mw, mh, &mq)) {
		RoiSample padded;
		padded.w = roi.w + 1;
		padded.h = roi.h;
		const int pn = padded.w * padded.h;
		padded.gray.assign(pn, 0.0f);
		padded.ink.assign(pn, 0.0f);
		padded.strokes.assign(pn, 0);
		for (int py = 0; py < roi.h; ++py) {
			for (int px = 0; px < roi.w; ++px) {
				const int si = py * roi.w + px;
				const int di = py * padded.w + (px + 1);
				padded.gray[di] = roi.gray[si];
				padded.ink[di] = roi.ink[si];
				padded.strokes[di] = roi.strokes[si];
			}
		}
		padded.dist = compute_l2_edt(padded.strokes, padded.w, padded.h);
		const int px_max = (padded.w * 2) / 3;
		if (!find_marker(padded, refs, -1, MIN_MARKER_GRAY, MIN_MARKER_QUALITY, 0,
				 px_max, mx, my, mw, mh, &mq)) {
			if (do_trace) {
				write_trace_line(log_path, tag, x1, y1, x2, y2, require_x,
					default_val, "marker=x_miss", "digits=[]");
				delete d_trace;
			}
			return default_val;
		}
		int start_x = std::max(0, mx + mw - 3);
		int val = decode_digits(padded, refs, start_x, -1, my, mh, true, mx + mw,
			default_val, d_trace, min_val, max_val);
		if (do_trace) {
			char mbuf[80];
			std::snprintf(mbuf, sizeof(mbuf), "marker=x_pad@%d,%d(%dx%d):%.2f", mx,
				my, mw, mh, mq);
			write_trace_line(
				log_path, tag, x1, y1, x2, y2, require_x, val, mbuf, *d_trace);
			delete d_trace;
		}
		return val;
	}

	int start_x = std::max(0, mx + mw - 3);
	int val = decode_digits(roi, refs, start_x, -1, my, mh, true, mx + mw,
		default_val, d_trace, min_val, max_val);
	if (do_trace) {
		char mbuf[80];
		std::snprintf(
			mbuf, sizeof(mbuf), "marker=x@%d,%d(%dx%d):%.2f", mx, my, mw, mh, mq);
		write_trace_line(
			log_path, tag, x1, y1, x2, y2, require_x, val, mbuf, *d_trace);
		delete d_trace;
	}
	return val;
}

extern "C" __declspec(dllexport) int __stdcall read_digits_ex(
	const uint8_t *bgra, int img_w, int img_h, int stride, int x1, int y1,
	int x2, int y2, double scale, int require_x, int default_val) {
	return read_digits_impl(bgra, img_w, img_h, stride, x1, y1, x2, y2, scale,
		require_x, default_val, 0, 0);
}

extern "C" __declspec(dllexport) int __stdcall read_digits_range(
	const uint8_t *bgra, int img_w, int img_h, int stride, int x1, int y1,
	int x2, int y2, double scale, int require_x, int default_val, int min_val,
	int max_val) {
	return read_digits_impl(bgra, img_w, img_h, stride, x1, y1, x2, y2, scale,
		require_x, default_val, min_val, max_val);
}

extern "C" __declspec(dllexport) int __stdcall read_buff_stack(
	const uint8_t *bgra, int img_w, int img_h, int stride, int x1, int y1,
	int x2, int y2, double scale) {
	return read_digits_ex(
		bgra, img_w, img_h, stride, x1, y1, x2, y2, scale, 1, 1);
}

extern "C" __declspec(dllexport) int __stdcall detect_y_offset(
	const uint8_t *bgra, int img_w, int img_h, int stride) {
	if (!bgra || img_w <= 20 || img_h <= 20 || stride <= 0) return -1;

	auto is_filled = [](const uint8_t *px) -> bool {
		if (px[3] < 240) return false;
		int b = px[0], g = px[1], r = px[2];
		return (g - r > 25 && g - b > 30) || (r - g > 25 && r - b > 40) ||
			(r - b > 35 && g - b > 25);
	};

	auto is_empty = [](const uint8_t *px) -> bool {
		if (px[3] < 240) return false;
		int b = px[0], g = px[1], r = px[2];
		int lo = std::min({r, g, b});
		int hi = std::max({r, g, b});
		return lo >= 55 && hi <= 165 && (hi - lo) <= 30;
	};

	auto is_border = [](const uint8_t *px) -> bool {
		if (px[3] < 240) return false;
		int b = px[0], g = px[1], r = px[2];
		int lo = std::min({r, g, b});
		int hi = std::max({r, g, b});
		return lo >= 165 && (r + g + b) >= 585 && (hi - lo) <= 100;
	};

	auto pixel_at = [&](int x, int y) -> const uint8_t * {
		return bgra + static_cast<size_t>(y) * stride + x * 4;
	};

	auto is_interior = [&](int x, int y) -> bool {
		const uint8_t *c = pixel_at(x, y);
		return !is_border(c) && (is_filled(c) || is_empty(c));
	};

	const int first = img_w / 2;
	const int last = (img_w * 9) / 10;
	const int limit = std::min(img_h, std::max(120, img_h / 5));

	for (int y = 1; y < limit; ++y) {
		for (int x = first; x < last;) {
			if (!is_interior(x, y)) {
				++x;
				continue;
			}
			const int left = x++;
			int right = x;
			while (x < last && !is_border(pixel_at(x, y))) {
				if (is_interior(x, y)) right = x + 1;
				++x;
			}
			const int width = right - left;
			if (width < img_w * 0.04 || width > img_w * 0.30 ||
				(left - first) < width * 0.18 || (left - first) > width * 0.40) {
				continue;
			}

			const double scale = width / 220.0;
			const int margin =
				std::max(1, static_cast<int>(std::round(scale * 2.0)));
			int top = y;
			int bottom = y + 1;
			const int inset =
				std::max(2, static_cast<int>(std::round(width * 0.025)));

			auto horizontal_edge = [&](int row) -> bool {
				int matches = 0;
				for (int col = left + inset; col < right - inset; ++col) {
					if (is_border(pixel_at(col, row))) ++matches;
				}
				return matches >= (width - 2 * inset) * 0.85;
			};

			while (top > margin && (y - top) < 40.0 * scale &&
				!horizontal_edge(top - 1))
				--top;
			while (bottom < limit && (bottom - top) < 40.0 * scale &&
				!horizontal_edge(bottom))
				++bottom;

			const int height = bottom - top;
			if (height < 24.0 * scale || height > 36.0 * scale) continue;

			auto edge = [&](int ex, int ey, bool horizontal) -> bool {
				for (int off = -margin; off <= margin; ++off) {
					int px = ex + (horizontal ? off : 0);
					int py = ey + (horizontal ? 0 : off);
					if (px >= 0 && py >= 0 && px < img_w && py < img_h &&
						is_border(pixel_at(px, py)))
						return true;
				}
				return false;
			};

			bool outlined = edge(left - margin, (top + bottom) / 2, true) &&
				edge(right + margin - 1, (top + bottom) / 2, true);
			for (int part = 0; part < 5 && outlined; ++part) {
				int sample = left + inset + ((width - 2 * inset - 1) * part) / 4;
				outlined = edge(sample, top - margin, false) &&
					edge(sample, bottom + margin - 1, false);
			}

			const double half_width = right - (img_w / 2.0) + 14.0 * scale;
			int honey_top = 0;
			int honey_bottom = 0;
			for (double part : {0.25, 0.5, 0.75}) {
				if (!outlined) break;
				int sample = static_cast<int>((img_w / 2.0) - half_width * part);
				honey_top += edge(sample, top - margin, false) ? 1 : 0;
				honey_bottom += edge(sample, bottom + margin - 1, false) ? 1 : 0;
			}
			if (!outlined || honey_top < 2 || honey_bottom < 2) continue;

			int y_off =
				std::max(0, static_cast<int>(std::round(top - 6.0 * scale)));
			return y_off;
		}
	}

	return -1;
}

namespace {

static void morph_close(
	std::vector<uint8_t> &mask, int w, int h, int rx, int ry) {
	std::vector<uint8_t> dilated(w * h, 0);
	for (int y = 0; y < h; ++y) {
		for (int x = 0; x < w; ++x) {
			uint8_t hit = 0;
			for (int dy = -ry; dy <= ry && !hit; ++dy) {
				int ny = y + dy;
				if (ny < 0 || ny >= h) continue;
				for (int dx = -rx; dx <= rx; ++dx) {
					int nx = x + dx;
					if (nx >= 0 && nx < w && mask[ny * w + nx]) {
						hit = 1;
						break;
					}
				}
			}
			dilated[y * w + x] = hit;
		}
	}
	for (int y = 0; y < h; ++y) {
		for (int x = 0; x < w; ++x) {
			uint8_t keep = 1;
			for (int dy = -ry; dy <= ry && keep; ++dy) {
				int ny = y + dy;
				if (ny < 0 || ny >= h) {
					keep = 0;
					break;
				}
				for (int dx = -rx; dx <= rx; ++dx) {
					int nx = x + dx;
					if (nx < 0 || nx >= w || !dilated[ny * w + nx]) {
						keep = 0;
						break;
					}
				}
			}
			mask[y * w + x] = keep;
		}
	}
}

struct CompBox {
	int x1;
	int y1;
	int x2;
	int y2;
	int area;
	bool touches_border;
};

static std::vector<CompBox> find_components(const std::vector<uint8_t> &mask,
	int w, int h, uint8_t target_val, bool eight_conn) {
	std::vector<uint8_t> visited(w * h, 0);
	std::vector<CompBox> boxes;
	std::vector<int> q;
	q.reserve(256);

	for (int sy = 0; sy < h; ++sy) {
		for (int sx = 0; sx < w; ++sx) {
			int sidx = sy * w + sx;
			if (visited[sidx] || mask[sidx] != target_val) continue;
			visited[sidx] = 1;
			q.clear();
			q.push_back(sidx);

			CompBox b{sx, sy, sx, sy, 0, false};
			for (size_t qi = 0; qi < q.size(); ++qi) {
				int idx = q[qi];
				int x = idx % w;
				int y = idx / w;
				++b.area;
				if (x < b.x1) b.x1 = x;
				if (x > b.x2) b.x2 = x;
				if (y < b.y1) b.y1 = y;
				if (y > b.y2) b.y2 = y;
				if (x == 0 || y == 0 || x == w - 1 || y == h - 1)
					b.touches_border = true;

				for (int dy = -1; dy <= 1; ++dy) {
					int ny = y + dy;
					if (ny < 0 || ny >= h) continue;
					for (int dx = -1; dx <= 1; ++dx) {
						if (!eight_conn && dx != 0 && dy != 0) continue;
						if (dx == 0 && dy == 0) continue;
						int nx = x + dx;
						if (nx < 0 || nx >= w) continue;
						int nidx = ny * w + nx;
						if (!visited[nidx] && mask[nidx] == target_val) {
							visited[nidx] = 1;
							q.push_back(nidx);
						}
					}
				}
			}
			boxes.push_back(b);
		}
	}
	return boxes;
}

struct GrayImage {
	int width = 0;
	int height = 0;
	std::vector<uint8_t> pixels;

	GrayImage() = default;
	GrayImage(int w, int h)
		 : width(w), height(h), pixels(static_cast<size_t>(w) * h, 0) {}

	bool empty() const { return width <= 0 || height <= 0 || pixels.empty(); }

	uint8_t &at(int x, int y) {
		return pixels[static_cast<size_t>(y) * width + x];
	}

	uint8_t at(int x, int y) const {
		return pixels[static_cast<size_t>(y) * width + x];
	}
};

template <size_t N>
static GrayImage decode_prompt_mask(
	int width, int height, const std::array<uint64_t, N> &bits) {
	GrayImage mask(width, height);
	const int words_per_row = (width + 63) / 64;
	for (int y = 0; y < height; ++y) {
		for (int x = 0; x < width; ++x) {
			const size_t index = static_cast<size_t>(y) * words_per_row + x / 64;
			if (index < bits.size() && (bits[index] & (uint64_t{1} << (x % 64))))
				mask.at(x, y) = 255;
		}
	}
	return mask;
}

static int reflect101(int coordinate, int length) {
	if (length <= 1) return 0;
	while (coordinate < 0 || coordinate >= length) {
		coordinate = coordinate < 0 ? -coordinate : 2 * length - coordinate - 2;
	}
	return coordinate;
}

static GrayImage resize_gray(const GrayImage &source, int width, int height) {
	if (source.empty() || width <= 0 || height <= 0) return {};
	if (source.width == width && source.height == height) return source;

	GrayImage resized(width, height);
	if (width <= source.width && height <= source.height) {
		const double scale_x = source.width / static_cast<double>(width);
		const double scale_y = source.height / static_cast<double>(height);
		for (int y = 0; y < height; ++y) {
			const double y0 = y * scale_y;
			const double y1 = (y + 1) * scale_y;
			const int first_y = static_cast<int>(std::floor(y0));
			const int last_y = static_cast<int>(std::ceil(y1));
			for (int x = 0; x < width; ++x) {
				const double x0 = x * scale_x;
				const double x1 = (x + 1) * scale_x;
				const int first_x = static_cast<int>(std::floor(x0));
				const int last_x = static_cast<int>(std::ceil(x1));
				double sum = 0.0;
				for (int sy = first_y; sy < last_y; ++sy) {
					const double overlap_y = std::max(0.0,
						std::min(y1, static_cast<double>(sy + 1)) -
							std::max(y0, static_cast<double>(sy)));
					for (int sx = first_x; sx < last_x; ++sx) {
						const double overlap_x = std::max(0.0,
							std::min(x1, static_cast<double>(sx + 1)) -
								std::max(x0, static_cast<double>(sx)));
						sum += source.at(sx, sy) * overlap_x * overlap_y;
					}
				}
				const int value =
					static_cast<int>(std::lround(sum / (scale_x * scale_y)));
				resized.at(x, y) = static_cast<uint8_t>(std::clamp(value, 0, 255));
			}
		}
		return resized;
	}

	const double scale_x = source.width / static_cast<double>(width);
	const double scale_y = source.height / static_cast<double>(height);
	for (int y = 0; y < height; ++y) {
		const double source_y = std::clamp((y + 0.5) * scale_y - 0.5, 0.0,
			static_cast<double>(source.height - 1));
		const int y0 = static_cast<int>(std::floor(source_y));
		const int y1 = std::min(y0 + 1, source.height - 1);
		const double fy = source_y - y0;
		for (int x = 0; x < width; ++x) {
			const double source_x = std::clamp((x + 0.5) * scale_x - 0.5, 0.0,
				static_cast<double>(source.width - 1));
			const int x0 = static_cast<int>(std::floor(source_x));
			const int x1 = std::min(x0 + 1, source.width - 1);
			const double fx = source_x - x0;
			const double top =
				source.at(x0, y0) * (1.0 - fx) + source.at(x1, y0) * fx;
			const double bottom =
				source.at(x0, y1) * (1.0 - fx) + source.at(x1, y1) * fx;
			const int value =
				static_cast<int>(std::lround(top * (1.0 - fy) + bottom * fy));
			resized.at(x, y) = static_cast<uint8_t>(std::clamp(value, 0, 255));
		}
	}
	return resized;
}

static GrayImage gaussian_blur3(const GrayImage &source) {
	if (source.empty()) return {};
	static constexpr double kernel[3] = {
		0.274068619061197, 0.451862761877606, 0.274068619061197};
	std::vector<float> horizontal(
		static_cast<size_t>(source.width) * source.height, 0.0f);
	for (int y = 0; y < source.height; ++y) {
		for (int x = 0; x < source.width; ++x) {
			double value = 0.0;
			for (int k = -1; k <= 1; ++k)
				value +=
					kernel[k + 1] * source.at(reflect101(x + k, source.width), y);
			horizontal[static_cast<size_t>(y) * source.width + x] =
				static_cast<float>(value);
		}
	}

	GrayImage blurred(source.width, source.height);
	for (int y = 0; y < source.height; ++y) {
		for (int x = 0; x < source.width; ++x) {
			double value = 0.0;
			for (int k = -1; k <= 1; ++k) {
				const int sy = reflect101(y + k, source.height);
				value += kernel[k + 1] *
					horizontal[static_cast<size_t>(sy) * source.width + x];
			}
			blurred.at(x, y) = static_cast<uint8_t>(
				std::clamp(static_cast<int>(std::lround(value)), 0, 255));
		}
	}
	return blurred;
}

static int pixel_saturation(int b, int g, int r, int &value) {
	const int high = std::max({b, g, r});
	const int low = std::min({b, g, r});
	value = high;
	return high == 0 ? 0 : ((high - low) * 255 + high / 2) / high;
}

static GrayImage threshold_bgra(const uint8_t *bgra, int stride, int x, int y,
	int width, int height, int min_value, int max_value, int max_saturation) {
	GrayImage mask(width, height);
	for (int row = 0; row < height; ++row) {
		const uint8_t *pixel =
			bgra + static_cast<size_t>(y + row) * stride + x * 4;
		for (int col = 0; col < width; ++col, pixel += 4) {
			int value = 0;
			const int saturation =
				pixel_saturation(pixel[0], pixel[1], pixel[2], value);
			if (value >= min_value && value <= max_value &&
				saturation <= max_saturation)
				mask.at(col, row) = 255;
		}
	}
	return mask;
}

static GrayImage crop_gray(
	const GrayImage &source, int x, int y, int width, int height) {
	if (source.empty() || x < 0 || y < 0 || width <= 0 || height <= 0 ||
		x + width > source.width || y + height > source.height)
		return {};
	GrayImage crop(width, height);
	for (int row = 0; row < height; ++row) {
		std::copy_n(
			source.pixels.data() + static_cast<size_t>(y + row) * source.width + x,
			width, crop.pixels.data() + static_cast<size_t>(row) * width);
	}
	return crop;
}

static GrayImage pad_gray(
	const GrayImage &source, int horizontal, int vertical) {
	if (source.empty()) return {};
	GrayImage padded(
		source.width + horizontal * 2, source.height + vertical * 2);
	for (int row = 0; row < source.height; ++row) {
		std::copy_n(
			source.pixels.data() + static_cast<size_t>(row) * source.width,
			source.width,
			padded.pixels.data() +
				static_cast<size_t>(row + vertical) * padded.width + horizontal);
	}
	return padded;
}

static GrayImage subsample_gray(const GrayImage &source, int step) {
	if (source.empty() || step <= 0) return {};
	const int width = (source.width + step - 1) / step;
	const int height = (source.height + step - 1) / step;
	GrayImage sampled(width, height);
	for (int y = 0; y < height; ++y) {
		for (int x = 0; x < width; ++x)
			sampled.at(x, y) = source.at(x * step, y * step);
	}
	return sampled;
}

class GrayIntegral {
 public:
	explicit GrayIntegral(const GrayImage &image)
		 : width_(image.width), height_(image.height),
			sums_(static_cast<size_t>(width_ + 1) * (height_ + 1), 0),
			squares_(static_cast<size_t>(width_ + 1) * (height_ + 1), 0) {
		const int integral_width = width_ + 1;
		for (int y = 0; y < height_; ++y) {
			int64_t row_sum = 0;
			int64_t row_squares = 0;
			for (int x = 0; x < width_; ++x) {
				const int value = image.at(x, y);
				row_sum += value;
				row_squares += value * value;
				const size_t index =
					static_cast<size_t>(y + 1) * integral_width + x + 1;
				sums_[index] = sums_[index - integral_width] + row_sum;
				squares_[index] = squares_[index - integral_width] + row_squares;
			}
		}
	}

	int64_t sum(int x, int y, int width, int height) const {
		return rect_sum(sums_, x, y, width, height);
	}

	int64_t sum_squares(int x, int y, int width, int height) const {
		return rect_sum(squares_, x, y, width, height);
	}

 private:
	int width_;
	int height_;
	std::vector<int64_t> sums_;
	std::vector<int64_t> squares_;

	int64_t rect_sum(const std::vector<int64_t> &integral, int x, int y,
		int width, int height) const {
		const int stride = width_ + 1;
		const size_t top_left = static_cast<size_t>(y) * stride + x;
		const size_t top_right = top_left + width;
		const size_t bottom_left = static_cast<size_t>(y + height) * stride + x;
		const size_t bottom_right = bottom_left + width;
		return integral[bottom_right] - integral[top_right] -
			integral[bottom_left] + integral[top_left];
	}
};

struct TemplatePoint {
	int x;
	int y;
	uint8_t value;
};

struct TemplateStats {
	int width;
	int height;
	int count;
	double sum;
	double variance;
	std::vector<TemplatePoint> points;
};

static TemplateStats get_template_stats(const GrayImage &reference, int step) {
	TemplateStats stats{(reference.width + step - 1) / step,
		(reference.height + step - 1) / step, 0, 0.0, 0.0, {}};
	stats.count = stats.width * stats.height;
	double sum_squares = 0.0;
	for (int y = 0; y < stats.height; ++y) {
		for (int x = 0; x < stats.width; ++x) {
			const int value = reference.at(x * step, y * step);
			stats.sum += value;
			sum_squares += value * value;
			if (value)
				stats.points.push_back(
					TemplatePoint{x, y, static_cast<uint8_t>(value)});
		}
	}
	stats.variance = sum_squares - stats.sum * stats.sum / stats.count;
	return stats;
}

static double normalized_correlation(const GrayImage &image,
	const GrayIntegral &integral, const TemplateStats &stats, int x, int y) {
	if (x < 0 || y < 0 || x + stats.width > image.width ||
		y + stats.height > image.height || stats.variance <= 1e-6)
		return -1.0;

	const double sum_image =
		static_cast<double>(integral.sum(x, y, stats.width, stats.height));
	const double sum_image_squares = static_cast<double>(
		integral.sum_squares(x, y, stats.width, stats.height));
	const double image_variance =
		sum_image_squares - sum_image * sum_image / stats.count;
	if (image_variance <= 1e-6) return -1.0;

	double sum_product = 0.0;
	for (const auto &point : stats.points)
		sum_product += point.value * image.at(x + point.x, y + point.y);
	const double covariance = sum_product - sum_image * stats.sum / stats.count;
	return covariance / std::sqrt(stats.variance * image_variance);
}

static double max_template_match(
	const GrayImage &image, const GrayImage &reference) {
	if (image.empty() || reference.empty() || reference.width > image.width ||
		reference.height > image.height)
		return 0.0;
	const GrayIntegral integral(image);
	const TemplateStats stats = get_template_stats(reference, 1);
	double best = 0.0;
	for (int y = 0; y <= image.height - reference.height; ++y) {
		for (int x = 0; x <= image.width - reference.width; ++x)
			best = std::max(
				best, normalized_correlation(image, integral, stats, x, y));
	}
	return best;
}

struct PromptCandidate {
	int x;
	int y;
	double score;
};

template <size_t N>
static void retain_candidate(std::array<PromptCandidate, N> &candidates,
	int &count, int x, int y, double score) {
	for (int i = 0; i < count; ++i) {
		if (std::abs(candidates[i].x - x) <= 1 &&
			std::abs(candidates[i].y - y) <= 1) {
			if (score <= candidates[i].score) return;
			for (int j = i; j + 1 < count; ++j)
				candidates[j] = candidates[j + 1];
			--count;
			break;
		}
	}

	int position = 0;
	while (position < count && candidates[position].score >= score)
		++position;
	if (position >= static_cast<int>(N)) return;
	if (count < static_cast<int>(N)) ++count;
	for (int i = count - 1; i > position; --i)
		candidates[i] = candidates[i - 1];
	candidates[position] = PromptCandidate{x, y, score};
}

class PhraseSearch {
 public:
	explicit PhraseSearch(const GrayImage &caption)
		 : softened_caption_(gaussian_blur3(caption)),
			coarse_caption_(subsample_gray(softened_caption_, 4)),
			full_integral_(softened_caption_), coarse_integral_(coarse_caption_) {}

	double find(const GrayImage &reference, double stop_after = 2.0) const {
		if (softened_caption_.empty() || reference.empty()) return 0.0;

		const int first_height = std::max(8, reference.height / 2);
		const int last_height =
			std::min(softened_caption_.height, reference.height * 2);
		double best = 0.0;

		for (int height = first_height; height <= last_height; height += 2) {
			const int width = static_cast<int>(std::lround(reference.width *
				(height / static_cast<double>(reference.height))));
			if (width < 2 || width > softened_caption_.width) continue;

			const GrayImage scaled_reference =
				gaussian_blur3(resize_gray(reference, width, height));
			const TemplateStats coarse_stats =
				get_template_stats(scaled_reference, 4);
			const TemplateStats full_stats =
				get_template_stats(scaled_reference, 1);
			const int coarse_width = (width + 3) / 4;
			const int coarse_height = (height + 3) / 4;
			if (coarse_width > coarse_caption_.width ||
				coarse_height > coarse_caption_.height)
				continue;

			std::array<PromptCandidate, 2> candidates{};
			int candidate_count = 0;
			for (int y = 0; y <= coarse_caption_.height - coarse_height; ++y) {
				for (int x = 0; x <= coarse_caption_.width - coarse_width; ++x) {
					const double score = normalized_correlation(
						coarse_caption_, coarse_integral_, coarse_stats, x, y);
					retain_candidate(candidates, candidate_count, x, y, score);
				}
			}

			for (int i = 0; i < candidate_count; ++i) {
				const int coarse_x = candidates[i].x * 4;
				const int coarse_y = candidates[i].y * 4;
				for (int dy = -3; dy <= 3; ++dy) {
					for (int dx = -3; dx <= 3; ++dx) {
						const int x = coarse_x + dx;
						const int y = coarse_y + dy;
						if (x < 0 || y < 0 || x + width > softened_caption_.width ||
							y + height > softened_caption_.height)
							continue;
						best = std::max(best,
							normalized_correlation(
								softened_caption_, full_integral_, full_stats, x, y));
						if (best >= stop_after) return best;
					}
				}
			}
		}
		return best;
	}

 private:
	GrayImage softened_caption_;
	GrayImage coarse_caption_;
	GrayIntegral full_integral_;
	GrayIntegral coarse_integral_;
};

static float compare_mask(const GrayImage &observed, const GrayImage &reference,
	double aspect_tolerance = 0.08) {
	if (observed.empty() || reference.empty() || observed.height < 6 ||
		observed.width < 2)
		return 0.0f;

	const double aspect =
		reference.width / static_cast<double>(reference.height);
	const double aspect_error =
		std::abs(observed.width - aspect * observed.height);
	if (aspect_error >
		std::max(3.0, aspect * 1.5 + observed.width * aspect_tolerance))
		return 0.0f;

	const int target_height = std::min({32, observed.height, reference.height});
	const int target_width =
		std::max(1, static_cast<int>(std::lround(aspect * target_height)));
	const GrayImage normalized_reference =
		gaussian_blur3(resize_gray(reference, target_width, target_height));

	float best = 0.0f;
	for (const int delta : {0, -1, 1, -2, 2}) {
		const int scaled_height = target_height + delta;
		if (scaled_height < 4) continue;
		const GrayImage scaled =
			gaussian_blur3(resize_gray(observed, target_width, scaled_height));
		const GrayImage padded = pad_gray(scaled, 2, 3);
		best = std::max(best,
			static_cast<float>(max_template_match(padded, normalized_reference)));
		if (best >= 0.94f) break;
	}
	return best;
}

struct PromptKey {
	int x;
	int y;
	int width;
	int height;
};

static std::vector<PromptKey> find_key_candidates(
	const uint8_t *bgra, int width, int height, int stride) {
	GrayImage light =
		threshold_bgra(bgra, stride, 0, 0, width, height, 165, 255, 90);
	morph_close(light.pixels, width, height, 1, 1);
	const std::vector<CompBox> components =
		find_components(light.pixels, width, height, 1, true);
	static const GrayImage key_reference = decode_prompt_mask(
		hive_prompt_masks::interact_key_width,
		hive_prompt_masks::interact_key_height, hive_prompt_masks::interact_key);
	std::vector<PromptKey> candidates;

	for (const auto &component : components) {
		const int box_width = component.x2 - component.x1 + 1;
		const int box_height = component.y2 - component.y1 + 1;
		if (box_width < 10 || box_height < 18 || box_width > 180 ||
			box_height > 180 || box_width < box_height * 0.70 ||
			box_width > box_height * 1.30 ||
			component.area < box_width * box_height * 0.45)
			continue;

		const int inner_x = component.x1 + box_width / 5;
		const int inner_y = component.y1 + box_height / 10;
		const int inner_width = std::max(1, box_width * 3 / 5);
		const int inner_height = std::max(1, box_height * 4 / 5);
		const GrayImage dark = threshold_bgra(bgra, stride, inner_x, inner_y,
			inner_width, inner_height, 0, 150, 100);

		int min_x = inner_width;
		int min_y = inner_height;
		int max_x = -1;
		int max_y = -1;
		for (int y = 0; y < inner_height; ++y) {
			for (int x = 0; x < inner_width; ++x) {
				if (!dark.at(x, y)) continue;
				min_x = std::min(min_x, x);
				min_y = std::min(min_y, y);
				max_x = std::max(max_x, x);
				max_y = std::max(max_y, y);
			}
		}
		if (max_x < min_x || max_y < min_y) continue;

		const int glyph_width = max_x - min_x + 1;
		const int glyph_height = max_y - min_y + 1;
		if (glyph_height < box_height * 0.4 || glyph_width < box_width * 0.15)
			continue;
		if (compare_mask(crop_gray(dark, min_x, min_y, glyph_width, glyph_height),
				 key_reference, 0.12) >= 0.68f) {
			candidates.push_back(
				PromptKey{component.x1, component.y1, box_width, box_height});
		}
	}
	return candidates;
}

static GrayImage extract_caption_mask(const uint8_t *bgra, int image_width,
	int image_height, int stride, const PromptKey &key) {
	const int left = key.x + key.width + std::max(2, key.height / 12);
	if (left >= image_width) return {};
	const int top = std::max(0, key.y - key.height / 8);
	const int height = std::min(key.height + key.height / 4, image_height - top);
	const int width = std::min(key.height * 18, image_width - left);
	if (height < 8 || width < key.height * 1.5) return {};
	return threshold_bgra(bgra, stride, left, top, width, height, 155, 255, 110);
}

struct PromptMask {
	int state;
	const GrayImage *pixels;
};

static std::array<PromptMask, 3> get_prompt_masks() {
	static const GrayImage claim =
		decode_prompt_mask(hive_prompt_masks::claim_hive_width,
			hive_prompt_masks::claim_hive_height, hive_prompt_masks::claim_hive);
	static const GrayImage make =
		decode_prompt_mask(hive_prompt_masks::make_honey_width,
			hive_prompt_masks::make_honey_height, hive_prompt_masks::make_honey);
	static const GrayImage stop =
		decode_prompt_mask(hive_prompt_masks::stop_honey_width,
			hive_prompt_masks::stop_honey_height, hive_prompt_masks::stop_honey);
	return {PromptMask{1, &claim}, PromptMask{2, &make}, PromptMask{3, &stop}};
}

} // namespace

extern "C" __declspec(dllexport) int __stdcall detect_hive_prompt(
	const uint8_t *bgra, int img_w, int img_h, int stride) {
	if (!bgra || img_w < 64 || img_h < 64 || stride <= 0 ||
		static_cast<int64_t>(stride) < static_cast<int64_t>(img_w) * 4)
		return -1;

	try {
		const int scaled_hint_height =
			static_cast<int>(static_cast<int64_t>(img_h) * 3 / 10);
		const int hint_search_height =
			std::min(img_h, std::max(80, scaled_hint_height));
		const GrayImage hint_search = threshold_bgra(
			bgra, stride, 0, 0, img_w, hint_search_height, 155, 255, 110);
		static const GrayImage flower_fields =
			decode_prompt_mask(hive_prompt_masks::flower_fields_width,
				hive_prompt_masks::flower_fields_height,
				hive_prompt_masks::flower_fields);
		const PhraseSearch hint_phrase_search(hint_search);
		if (hint_phrase_search.find(flower_fields, 0.50) >= 0.50) return 4;

		const int search_height =
			std::min(img_h, std::max(64, scaled_hint_height));
		const std::vector<PromptKey> keys =
			find_key_candidates(bgra, img_w, search_height, stride);
		if (keys.empty()) return 0;
		if (keys.size() != 1) return -1;

		const auto references = get_prompt_masks();
		double scores[3] = {0.0, 0.0, 0.0};
		const GrayImage caption =
			extract_caption_mask(bgra, img_w, search_height, stride, keys.front());
		const PhraseSearch caption_phrase_search(caption);
		for (const auto &reference : references)
			scores[reference.state - 1] =
				caption_phrase_search.find(*reference.pixels);

		int best_state = -1;
		double best_score = 0.0;
		double second_score = 0.0;
		for (int index = 0; index < 3; ++index) {
			if (scores[index] > best_score) {
				second_score = best_score;
				best_score = scores[index];
				best_state = index + 1;
			} else if (scores[index] > second_score) {
				second_score = scores[index];
			}
		}
		if (best_score < 0.65 || best_score - second_score < 0.04) return -1;
		return best_state;
	} catch (const std::bad_alloc &) {
		return -2;
	} catch (const std::length_error &) {
		return -2;
	}
}

extern "C" __declspec(dllexport) int __stdcall detect_hive_view(
	const uint8_t *bgra, int img_w, int img_h, int stride) {
	if (!bgra || img_w < 320 || img_h < 200 || stride <= 0) return 0;

	const double shrink = 640.0 / std::max(img_w, img_h);
	const int gw = std::max(1, static_cast<int>(std::lround(img_w * shrink)));
	const int gh = std::max(1, static_cast<int>(std::lround(img_h * shrink)));
	const double scale_x = static_cast<double>(img_w) / gw;
	const double scale_y = static_cast<double>(img_h) / gh;

	std::vector<uint8_t> gold(gw * gh, 0);
	const int y_start = static_cast<int>(gh * 0.15);
	const int y_end = static_cast<int>(gh * 0.65);
	const int x_start = static_cast<int>(gw * 0.20);
	const int x_end = static_cast<int>(gw * 0.80);

	for (int y = y_start; y < y_end; ++y) {
		double sy = std::clamp(
			(y + 0.5) * scale_y - 0.5, 0.0, static_cast<double>(img_h - 2));
		int iy = static_cast<int>(std::floor(sy));
		double dy = sy - iy;
		const uint8_t *row = bgra + static_cast<size_t>(iy) * stride;
		for (int x = x_start; x < x_end; ++x) {
			double sx = std::clamp(
				(x + 0.5) * scale_x - 0.5, 0.0, static_cast<double>(img_w - 2));
			int ix = static_cast<int>(std::floor(sx));
			double dx = sx - ix;
			const uint8_t *p = row + ix * 4;
			auto ch = [&](int c) -> int {
				double v = (1.0 - dy) * ((1.0 - dx) * p[c] + dx * p[c + 4]) +
					dy * ((1.0 - dx) * p[stride + c] + dx * p[stride + c + 4]);
				return static_cast<int>(v + 0.5);
			};
			int b = ch(0), g = ch(1), r = ch(2), a = ch(3);
			if (a >= 251 && r >= 120 && g * 100 >= r * 63 && g * 100 <= r * 105 &&
				b * 100 <= r * 70)
				gold[y * gw + x] = 1;
		}
	}

	morph_close(gold, gw, gh, 2, 2);

	const auto holes = find_components(gold, gw, gh, 0, true);
	std::vector<CompBox> cells;
	for (const auto &h : holes) {
		if (h.touches_border) continue;
		int bw = h.x2 - h.x1 + 1;
		int bh = h.y2 - h.y1 + 1;
		double cx = h.x1 + bw * 0.5;
		double cy = h.y1 + bh * 0.5;
		if (bw < 8 || bh < 8 || bw > 140 || bh > 140 || cy > gh * 0.5) continue;
		double aspect = static_cast<double>(bw) / bh;
		double fill = static_cast<double>(h.area) / (bw * bh);
		if (aspect < 1.1 || aspect > 1.6 || fill < 0.55 || fill > 0.85) continue;

		for (const auto &other : cells) {
			int ow = other.x2 - other.x1 + 1;
			int oh = other.y2 - other.y1 + 1;
			double ox = other.x1 + ow * 0.5;
			if ((cx < gw * 0.44 || cx > gw * 0.56) &&
				(ox < gw * 0.44 || ox > gw * 0.56))
				continue;
			int mh = std::max(bh, oh);
			double dcx = std::abs(cx - ox);
			double dcy = std::abs(cy - (other.y1 + oh * 0.5));
			if (std::min(bh, oh) * 2 < mh || dcy < std::min(bh, oh) * 0.5 ||
				dcy > mh * 4.0 || dcx > std::max(bw, ow) * 1.5)
				continue;
			return 1;
		}
		cells.push_back(h);
	}

	for (size_t i = 0; i < cells.size(); ++i) {
		for (size_t j = i + 1; j < cells.size(); ++j) {
			const auto &a = cells[i];
			const auto &b = cells[j];
			int aw = a.x2 - a.x1 + 1, ah = a.y2 - a.y1 + 1;
			int bw = b.x2 - b.x1 + 1, bh = b.y2 - b.y1 + 1;
			double ax = a.x1 + aw * 0.5, bx = b.x1 + bw * 0.5;
			double ay = a.y1 + ah * 0.5, by = b.y1 + bh * 0.5;
			double mw = (aw + bw) * 0.5, mh = (ah + bh) * 0.5;
			if (std::min(ax, bx) >= gw * 0.44 || std::max(ax, bx) <= gw * 0.56 ||
				std::abs((ax + bx) * 0.5 - gw * 0.5) > gw * 0.035 ||
				std::min(aw, bw) < std::max(aw, bw) * 0.8 ||
				std::min(ah, bh) < std::max(ah, bh) * 0.8 ||
				std::abs(ay - by) > mh * 0.25 || std::abs(ax - bx) < mw * 2.0 ||
				std::abs(ax - bx) > mw * 4.25)
				continue;

			for (size_t k = 0; k < cells.size(); ++k) {
				if (k == i || k == j) continue;
				const auto &nb = cells[k];
				int nw = nb.x2 - nb.x1 + 1, nh = nb.y2 - nb.y1 + 1;
				double nx = nb.x1 + nw * 0.5, ny = nb.y1 + nh * 0.5;
				if (nw < mw * 0.8 || nw > mw * 1.25 || nh < mh * 0.8 ||
					nh > mh * 1.25)
					continue;
				auto aligned = [&](double px, double py) {
					return std::abs(nx - px) < mw * 0.3 &&
						std::abs(ny - py) > mh * 0.7 && std::abs(ny - py) < mh * 1.5;
				};
				if (aligned(ax, ay) || aligned(bx, by)) return 1;
			}
		}
	}
	return 0;
}

extern "C" __declspec(dllexport) int __stdcall detect_spawn_view(
	const uint8_t *bgra, int img_w, int img_h, int stride) {
	if (!bgra || img_w < 320 || img_h < 200 || stride <= 0) return 0;

	const double scale = 640.0 / std::max(img_w, img_h);
	const int sw = std::max(1, static_cast<int>(std::lround(img_w * scale)));
	const int sh = std::max(1, static_cast<int>(std::lround(img_h * scale)));

	std::vector<uint8_t> small_bgra(static_cast<size_t>(sw) * sh * 4, 0);
	for (int y = 0; y < sh; ++y) {
		int sy0 = std::min(img_h - 1,
			static_cast<int>(std::floor(y * img_h / static_cast<double>(sh))));
		int sy1 = std::min(img_h,
			std::max(sy0 + 1,
				static_cast<int>(
					std::floor((y + 1) * img_h / static_cast<double>(sh)))));
		for (int x = 0; x < sw; ++x) {
			int sx0 = std::min(img_w - 1,
				static_cast<int>(std::floor(x * img_w / static_cast<double>(sw))));
			int sx1 = std::min(img_w,
				std::max(sx0 + 1,
					static_cast<int>(
						std::floor((x + 1) * img_w / static_cast<double>(sw)))));
			int sb = 0, sg = 0, sr = 0, sa = 0, cnt = 0;
			for (int sy = sy0; sy < sy1; ++sy) {
				const uint8_t *row = bgra + static_cast<size_t>(sy) * stride;
				for (int sx = sx0; sx < sx1; ++sx) {
					const uint8_t *p = row + sx * 4;
					sb += p[0];
					sg += p[1];
					sr += p[2];
					sa += p[3];
					++cnt;
				}
			}
			uint8_t *dst = &small_bgra[(static_cast<size_t>(y) * sw + x) * 4];
			dst[0] = static_cast<uint8_t>(sb / cnt);
			dst[1] = static_cast<uint8_t>(sg / cnt);
			dst[2] = static_cast<uint8_t>(sr / cnt);
			dst[3] = static_cast<uint8_t>(sa / cnt);
		}
	}

	for (double exposure : {1.0, 0.7, 0.5}) {
		std::vector<uint8_t> white(sw * sh, 0);
		int y_lo = static_cast<int>(sh * 0.20);
		int y_hi = static_cast<int>(sh * 0.60);
		for (int y = y_lo; y < y_hi; ++y) {
			for (int x = 0; x < sw; ++x) {
				const uint8_t *p =
					&small_bgra[(static_cast<size_t>(y) * sw + x) * 4];
				int b = p[0], g = p[1], r = p[2], a = p[3];
				int lo = std::min({r, g, b}), hi = std::max({r, g, b});
				if (a >= 251 && lo >= 185.0 * exposure &&
					(hi - lo) < 40.0 * exposure)
					white[y * sw + x] = 1;
			}
		}

		morph_close(white, sw, sh, 4, 1);
		const auto comps = find_components(white, sw, sh, 1, true);
		std::vector<std::pair<CompBox, bool>> platforms;

		for (const auto &box : comps) {
			int bw = box.x2 - box.x1 + 1;
			int bh = box.y2 - box.y1 + 1;
			if (bw < sw * 0.04 || bw > sw * 0.30 || bh < 3 ||
				(box.y2 + 1) > sh * 0.45 || bw < bh * 2.5 || bw > bh * 16.0 ||
				box.area < bw * bh * 0.4)
				continue;

			int red = 0;
			for (int y = box.y1; y <= box.y2; ++y) {
				for (int x = box.x1; x <= box.x2; ++x) {
					const uint8_t *p =
						&small_bgra[(static_cast<size_t>(y) * sw + x) * 4];
					if (p[2] > 150.0 * exposure && p[2] > p[1] * 1.6 &&
						p[2] > p[0] * 1.6)
						++red;
				}
			}

			int gold = 0, total = 0;
			int gy0 = std::max(0, box.y1 - static_cast<int>(sh * 0.18));
			for (int y = gy0; y < box.y1; ++y) {
				for (int x = box.x1; x <= box.x2; ++x) {
					const uint8_t *p =
						&small_bgra[(static_cast<size_t>(y) * sw + x) * 4];
					++total;
					if (p[2] >= 80.0 * exposure && p[1] >= p[2] * 0.6 &&
						p[1] <= p[2] * 1.05 && p[0] <= p[2] * 0.7)
						++gold;
				}
			}
			if (gold * 4 < total) continue;

			bool available = (red > 0 && gold >= total * 0.65);
			double cx = box.x1 + bw * 0.5;
			for (const auto &[other, other_red] : platforms) {
				int ow = other.x2 - other.x1 + 1;
				double ox = other.x1 + ow * 0.5;
				if ((!available && !other_red) || std::min(cx, ox) > sw * 0.45 ||
					std::max(cx, ox) < sw * 0.55 ||
					std::abs(box.y1 - other.y1) > sh * 0.06)
					continue;
				return 1;
			}
			platforms.emplace_back(box, available);
		}
		for (const auto &[center, _] : platforms) {
			const int ch = center.y2 - center.y1 + 1;
			const int cw = center.x2 - center.x1 + 1;
			auto aligned = [&](const CompBox &other) -> bool {
				const int oh = other.y2 - other.y1 + 1;
				const int ow = other.x2 - other.x1 + 1;
				return std::abs(center.y1 - other.y1) <= std::max(ch, oh) &&
					std::min(cw, ow) * 2 >= std::max(cw, ow);
			};
			bool has_left = false;
			bool has_right = false;
			for (const auto &[box, __] : platforms) {
				if (box.x2 + 1 < center.x1 && box.x2 + 1 < sw * 0.45 &&
					aligned(box))
					has_left = true;
				if (box.x1 > center.x2 + 1 && box.x1 > sw * 0.55 && aligned(box))
					has_right = true;
			}
			if (has_left && has_right) return 1;
		}
	}
	return 0;
}
