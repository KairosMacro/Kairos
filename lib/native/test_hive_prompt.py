import ctypes
import os
import re
import unittest
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
MASKS_PATH = Path(__file__).resolve().parents[0] / "hive_prompt_masks.hpp"
DLL_PATH = Path(
	os.environ.get(
		"KAIROS_SCREEN_DETECT_DLL",
		REPOSITORY_ROOT / "scripts" / "bin" / "screen_detect.dll",
	)
)


def load_mask(name: str) -> tuple[int, int, list[int]]:
	source = MASKS_PATH.read_text(encoding="utf-8")
	dimensions = re.search(
		rf"inline constexpr int {name}_width=(\d+), {name}_height=(\d+);",
		source,
	)
	values = re.search(
		rf"inline constexpr std::array<std::uint64_t, \d+> {name}\s*\{{(.*?)\}};",
		source,
		re.DOTALL,
	)
	if dimensions is None or values is None:
		raise ValueError(f"Mask definition not found: {name}")
	width, height = (int(value) for value in dimensions.groups())
	bits = [
		int(value, 16) for value in re.findall(r"0x([0-9a-fA-F]+)ULL", values.group(1))
	]
	expected = ((width + 63) // 64) * height
	if len(bits) != expected:
		raise ValueError(f"Unexpected mask length for {name}: {len(bits)} != {expected}")
	return width, height, bits


def new_frame(width: int = 640, height: int = 160) -> bytearray:
	image = bytearray(width * height * 4)
	image[3::4] = b"\xff" * (width * height)
	return image


def set_pixel(image: bytearray, width: int, x: int, y: int, value: int) -> None:
	index = (y * width + x) * 4
	image[index : index + 3] = bytes((value, value, value))


def draw_mask(
	image: bytearray,
	frame_width: int,
	x_offset: int,
	y_offset: int,
	mask_width: int,
	mask_height: int,
	bits: list[int],
	value: int,
) -> None:
	words_per_row = (mask_width + 63) // 64
	for y in range(mask_height):
		for x in range(mask_width):
			word = bits[y * words_per_row + x // 64]
			if word & (1 << (x % 64)):
				set_pixel(image, frame_width, x_offset + x, y_offset + y, value)


def draw_scaled_mask(
	image: bytearray,
	frame_width: int,
	x_offset: int,
	y_offset: int,
	mask_width: int,
	mask_height: int,
	bits: list[int],
	draw_width: int,
	draw_height: int,
	value: int,
) -> None:
	words_per_row = (mask_width + 63) // 64
	for y in range(draw_height):
		source_y = y * mask_height // draw_height
		for x in range(draw_width):
			source_x = x * mask_width // draw_width
			word = bits[source_y * words_per_row + source_x // 64]
			if word & (1 << (source_x % 64)):
				set_pixel(image, frame_width, x_offset + x, y_offset + y, value)


def prompt_frame(prompt_name: str) -> bytearray:
	width = 640
	image = new_frame(width)
	for y in range(20, 60):
		for x in range(30, 70):
			set_pixel(image, width, x, y, 245)

	key_width, key_height, key = load_mask("interact_key")
	if (key_width, key_height) != (18, 32):
		raise ValueError("Unexpected interaction-key mask dimensions")
	draw_mask(image, width, 41, 24, key_width, key_height, key, 0)

	text_width, text_height, text = load_mask(prompt_name)
	if text_height != 32:
		raise ValueError("Unexpected prompt mask height")
	draw_mask(image, width, 73, 24, text_width, text_height, text, 245)
	return image


def draw_small_key_candidate(
	image: bytearray, frame_width: int, x: int, y: int
) -> None:
	for row in range(14):
		for col in range(10):
			set_pixel(image, frame_width, x + col, y + row, 245)

	key_width, key_height, key = load_mask("interact_key")
	draw_scaled_mask(
		image, frame_width, x + 2, y + 1, key_width, key_height, key, 6, 12, 0
	)


@unittest.skipUnless(os.name == "nt", "The detector DLL is Windows-only.")
class HivePromptDetectionTests(unittest.TestCase):
	@classmethod
	def setUpClass(cls) -> None:
		cls.module = ctypes.WinDLL(str(DLL_PATH))
		cls.detect = cls.module.detect_hive_prompt
		cls.detect.argtypes = (
			ctypes.POINTER(ctypes.c_ubyte),
			ctypes.c_int,
			ctypes.c_int,
			ctypes.c_int,
		)
		cls.detect.restype = ctypes.c_int

	def detect_frame(self, image: bytearray, width: int = 640, height: int = 160) -> int:
		pixels = (ctypes.c_ubyte * len(image)).from_buffer(image)
		return self.detect(pixels, width, height, width * 4)

	def test_empty_frame_is_not_a_prompt(self) -> None:
		self.assertEqual(self.detect_frame(new_frame()), 0)

	def test_each_hive_prompt_matches_its_state(self) -> None:
		for prompt_name, expected in (
			("claim_hive", 1),
			("make_honey", 2),
			("stop_honey", 3),
		):
			with self.subTest(prompt=prompt_name):
				self.assertEqual(self.detect_frame(prompt_frame(prompt_name)), expected)

	def test_small_key_like_ui_glyph_does_not_make_prompt_ambiguous(self) -> None:
		image = prompt_frame("claim_hive")
		draw_small_key_candidate(image, 640, 520, 24)
		self.assertEqual(self.detect_frame(image), 1)

	def test_flower_fields_hint_is_detected(self) -> None:
		width, height, bits = load_mask("flower_fields")
		image = new_frame()
		draw_mask(image, 640, 80, 20, width, height, bits, 245)
		self.assertEqual(self.detect_frame(image), 4)

	def test_invalid_image_is_rejected(self) -> None:
		self.assertEqual(self.detect(None, 0, 0, 0), -1)
