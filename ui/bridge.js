class KairosBridge {
	constructor() {
		this.reqId = 0;
		this.pendingRequests = new Map();
		this.eventListeners = new Map();
		this.stateListeners = new Map();
		this.state = {};
		this.features = new Map();
		this.assetCache = new Map();
		this._assetInflight = new Map();
		this._mountSeq = 0;
		this.activeFeature = null;
		this.activeFeatureName = null;
		this.isReady = false;
		this._listenerAttached = false;

		this.scrubbyConfig = {
			defaultSensitivity: 18,
			fineSensitivity: 26,
			dragThreshold: 3,
		};

		this._setupMessageListener();

		document.addEventListener(
			"pointerdown",
			(e) => {
				if (e.target && e.target.tagName === "SELECT") {
					this.notifyWindowPosition();
				}
			},
			true,
		);
	}

	_getHostRouter() {
		const host = window.chrome?.webview?.hostObjects;
		return (
			host?.IpcDispatch ||
			host?.IpcRouter ||
			host?.sync?.IpcDispatch ||
			host?.sync?.IpcRouter ||
			null
		);
	}

	async init() {
		if (this.isReady && this._getHostRouter()) {
			return true;
		}

		const startTime = Date.now();
		const maxWaitMs = 2000;

		while (Date.now() - startTime < maxWaitMs) {
			if (this._getHostRouter()) break;
			await new Promise((r) => setTimeout(r, 40));
		}

		const router = this._getHostRouter();
		if (!router) {
			return false;
		}

		this._setupMessageListener();

		for (let retry = 0; retry < 3; retry++) {
			try {
				const res = await this.send("system:ready", {}, 2000);
				if (res && res.slices) {
					for (const [sliceName, sliceData] of Object.entries(
						res.slices,
					)) {
						this.state[sliceName] = { ...(sliceData || {}) };
					}
				}
				this.isReady = true;
				this._emit("bridge:ready", { app: res ? res.app : null });
				return true;
			} catch (err) {
				console.warn(`[Bridge] system:ready retry ${retry + 1}/3:`, err);
				await new Promise((r) => setTimeout(r, 100));
			}
		}
		return false;
	}

	async send(channel, payload = {}, timeoutMs = 5000) {
		const id = `req_${++this.reqId}_${Date.now()}`;
		const packet = {
			id,
			type: "action",
			channel,
			payload,
			timestamp: Date.now(),
		};
		const rawJson = JSON.stringify(packet);

		const router = this._getHostRouter();
		if (router) {
			try {
				let resStr = null;
				if (typeof router.func === "function") {
					resStr = await router.func(rawJson);
				} else if (typeof router.Dispatch === "function") {
					resStr = await router.Dispatch(rawJson);
				}
				if (resStr) {
					const res =
						typeof resStr === "string" ? JSON.parse(resStr) : resStr;
					if (res.status === "ok") {
						return res.data;
					} else {
						throw new Error(res.message || "Unknown AHK RPC error");
					}
				}
			} catch (hostErr) {
				if (
					hostErr &&
					hostErr.message &&
					!hostErr.message.includes("is not a function")
				) {
					throw hostErr;
				}
				console.warn(
					"[Bridge] HostObject invocation failed, falling back to message transport:",
					hostErr,
				);
			}
		}

		return new Promise((resolve, reject) => {
			const timer = setTimeout(() => {
				if (this.pendingRequests.has(id)) {
					this.pendingRequests.delete(id);
					reject(
						new Error(
							`[Bridge] RPC timeout for channel '${channel}' (req ${id})`,
						),
					);
				}
			}, timeoutMs);

			this.pendingRequests.set(id, {
				resolve,
				reject,
				timer,
				channel,
				startTime: performance.now(),
			});

			try {
				if (window.chrome?.webview?.postMessage) {
					window.chrome.webview.postMessage(rawJson);
				} else {
					clearTimeout(timer);
					this.pendingRequests.delete(id);
					reject(new Error("[Bridge] No transport mechanism available"));
				}
			} catch (err) {
				clearTimeout(timer);
				this.pendingRequests.delete(id);
				reject(err);
			}
		});
	}

	on(channel, callback) {
		if (
			!this.eventListeners.Has?.(channel) &&
			!this.eventListeners.has(channel)
		) {
			this.eventListeners.set(channel, new Set());
		}
		this.eventListeners.get(channel).add(callback);
		return () => this.eventListeners.get(channel)?.delete(callback);
	}

	onState(slice, callback) {
		if (!this.stateListeners.has(slice)) {
			this.stateListeners.set(slice, new Set());
		}
		this.stateListeners.get(slice).add(callback);

		if (this.state[slice]) {
			try {
				callback(this.state[slice], {});
			} catch (e) {
				console.error(e);
			}
		}

		return () => this.stateListeners.get(slice)?.delete(callback);
	}

	getState(slice, key = null, defaultVal = null) {
		if (!this.state[slice]) return defaultVal;
		if (key === null) return { ...this.state[slice] };
		return this.state[slice][key] !== undefined
			? this.state[slice][key]
			: defaultVal;
	}

	updateState(slice, delta = {}) {
		if (!this.state[slice]) this.state[slice] = {};
		Object.assign(this.state[slice], delta);
		const listeners = this.stateListeners.get(slice);
		if (listeners) {
			for (const cb of listeners) {
				try {
					cb(this.state[slice], delta);
				} catch (e) {
					console.error(e);
				}
			}
		}
	}

	setState(slice, newState = {}) {
		this.updateState(slice, newState);
	}

	registerFeature(name, module) {
		this.features.set(name, module);
	}

	async _fetchFeatureAssets(name) {
		if (this.assetCache.has(name)) {
			return this.assetCache.get(name);
		}
		if (this._assetInflight.has(name)) {
			return this._assetInflight.get(name);
		}
		const p = this.send("system:get_feature_assets", { name })
			.then((assets) => {
				if (assets && assets.html) {
					this.assetCache.set(name, assets);
				}
				return assets;
			})
			.finally(() => {
				this._assetInflight.delete(name);
			});
		this._assetInflight.set(name, p);
		return p;
	}

	async preloadFeatures(names = []) {
		if (!this.isReady) return;
		await Promise.all(
			names.map(async (name) => {
				if (!name || this.assetCache.has(name)) return;
				try {
					const assets = await this._fetchFeatureAssets(name);
					if (assets?.html && assets.html.includes("<img")) {
						const matches = assets.html.matchAll(/<img[^>]+src=["']([^"']+)["']/gi);
						for (const m of matches) {
							if (m[1] && !m[1].startsWith("data:")) {
								const img = new Image();
								img.src = m[1];
							}
						}
					}
				} catch (_) {}
			}),
		);
	}

	async mountFeature(name, container, options = {}) {
		if (typeof container === "string") {
			container = document.querySelector(container);
		}
		if (!container) {
			throw new Error(`[Bridge] Container not found for feature '${name}'`);
		}

		if (
			this.activeFeatureName === name &&
			this.activeFeature &&
			container.firstElementChild &&
			!container.querySelector(".feature-error-card")
		) {
			return;
		}

		const mySeq = ++this._mountSeq;
		const direction = Number(options.direction || 0);

		if (!this.isReady) {
			const ok = await this.init();
			if (mySeq !== this._mountSeq) return;
			if (!ok) {
				container.innerHTML = `
                    <div class="feature-error-card">
                        <div class="error-title">Connecting to Macro Core...</div>
                        <div class="error-detail">Waiting for communication bridge. Click Retry to connect.</div>
                        <button class="btn btn-secondary" onclick="window.location.reload()">Retry</button>
                    </div>
                `;
				return;
			}
		}

		const isCached = this.assetCache.has(name);

		if (direction !== 0 && container.firstElementChild) {
			container.classList.remove(
				"tab-slide-out-left",
				"tab-slide-out-right",
				"tab-slide-in-left",
				"tab-slide-in-right",
				"tab-prep-left",
				"tab-prep-right",
				"tab-sliding",
			);
			void container.offsetWidth;
			container.classList.add(
				"tab-sliding",
				direction > 0 ? "tab-slide-out-left" : "tab-slide-out-right",
			);
			await new Promise((r) => setTimeout(r, 145));
			if (mySeq !== this._mountSeq) return;
		}

		if (this.activeFeature && this.activeFeature.unmount) {
			try {
				this.activeFeature.unmount();
			} catch (e) {
				console.error(e);
			}
		}

		if (!isCached) {
			container.innerHTML = `<div class="loading-spinner"><div class="spinner"></div><span>Loading ${name}...</span></div>`;
		}

		try {
			const assets = await this._fetchFeatureAssets(name);
			if (mySeq !== this._mountSeq) return;
			if (!assets || !assets.html) {
				container.classList.remove(
					"tab-slide-out-left",
					"tab-slide-out-right",
					"tab-slide-in-left",
					"tab-slide-in-right",
					"tab-prep-left",
					"tab-prep-right",
					"tab-sliding",
				);
				container.innerHTML = `
                    <div class="card feature-pending-card fade-in" style="margin:20px 0; text-align:center; padding:32px;">
                        <h2 style="font-size:16px; font-weight:600; color:white; margin-bottom:8px;">${name.toUpperCase()} FEATURE</h2>
                        <p style="color:var(--text-muted); font-size:12px;">This module is scheduled for the next migration sprint.</p>
                    </div>
                `;
				return;
			}

			let styleEl = document.getElementById("feature-stylesheet");
			if (!styleEl) {
				styleEl = document.createElement("style");
				styleEl.id = "feature-stylesheet";
				document.head.appendChild(styleEl);
			}
			styleEl.textContent = assets.css || "";

			if (direction !== 0) {
				container.classList.remove(
					"tab-slide-out-left",
					"tab-slide-out-right",
				);
				container.classList.add(
					"tab-sliding",
					direction > 0 ? "tab-prep-right" : "tab-prep-left",
				);
			}

			container.innerHTML = assets.html;

			if (!this.features.has(name) && assets.js) {
				try {
					const scriptFn = new Function(assets.js);
					scriptFn.call(window);
				} catch (jsErr) {
					console.error(
						`[Bridge] Error evaluating view.js for '${name}':`,
						jsErr,
					);
				}
			}

			const module = this.features.get(name);
			if (module && typeof module.mount === "function") {
				this.activeFeature = module;
				this.activeFeatureName = name;
				await module.mount(container, this);
			} else {
				this.activeFeature = null;
				this.activeFeatureName = name;
			}

			if (direction !== 0 && mySeq === this._mountSeq) {
				void container.offsetWidth;
				container.classList.remove("tab-prep-right", "tab-prep-left");
				container.classList.add(
					direction > 0 ? "tab-slide-in-right" : "tab-slide-in-left",
				);
				setTimeout(() => {
					if (mySeq === this._mountSeq) {
						container.classList.remove(
							"tab-slide-in-right",
							"tab-slide-in-left",
							"tab-sliding",
						);
					}
				}, 230);
			}

			this._emit("feature:mounted", { name });
		} catch (err) {
			container.classList.remove(
				"tab-slide-out-left",
				"tab-slide-out-right",
				"tab-slide-in-left",
				"tab-slide-in-right",
				"tab-prep-left",
				"tab-prep-right",
				"tab-sliding",
			);
			this.activeFeatureName = null;
			console.error(`[Bridge] Error mounting feature '${name}':`, err);
			container.innerHTML = `
                <div class="feature-error-card">
                    <div class="error-title">Failed to load feature '${name}'</div>
                    <div class="error-detail">${err.message}</div>
                    <button class="btn btn-secondary" onclick="window.location.reload()">Retry</button>
                </div>
            `;
			this.toast(`Error loading ${name}: ${err.message}`, "error");
		}
	}

	drag() {
		const host = window.chrome?.webview?.hostObjects;
		try {
			host?.sync?.DragWindow?.();
			return;
		} catch (e) {}
		try {
			host?.sync?.drag?.func?.();
			return;
		} catch (e) {}
		try {
			host?.DragWindow?.();
			return;
		} catch (e) {}
		try {
			host?.drag?.func?.();
			return;
		} catch (e) {}
		this.send("system:drag", {}).catch(() => {});
	}

	minimize() {
		const host = window.chrome?.webview?.hostObjects;
		try {
			host?.sync?.Minimize?.();
			return;
		} catch (e) {}
		try {
			host?.sync?.minimizeWindow?.func?.();
			return;
		} catch (e) {}
		try {
			host?.Minimize?.();
			return;
		} catch (e) {}
		try {
			host?.minimizeWindow?.func?.();
			return;
		} catch (e) {}
		this.send("system:minimize", {}).catch(() => {});
	}

	close() {
		const host = window.chrome?.webview?.hostObjects;
		try {
			host?.sync?.Close?.();
			return;
		} catch (e) {}
		try {
			host?.sync?.closeWindow?.func?.();
			return;
		} catch (e) {}
		try {
			host?.Close?.();
			return;
		} catch (e) {}
		try {
			host?.closeWindow?.func?.();
			return;
		} catch (e) {}
		this.send("system:close", {}).catch(() => {});
	}

	notifyWindowPosition() {
		const host = window.chrome?.webview?.hostObjects;
		try {
			host?.sync?.NotifyParentWindowPositionChanged?.();
			return;
		} catch (e) {}
		try {
			host?.NotifyParentWindowPositionChanged?.();
			return;
		} catch (e) {}
		this.send("window:notify_position", {}).catch(() => {});
	}

	openLink(url) {
		if (window.chrome?.webview?.hostObjects?.openLink?.func) {
			window.chrome.webview.hostObjects.openLink.func(url);
		} else {
			this.send("system:open_url", { url }).catch(() => {});
		}
	}

	async ping() {
		const start = performance.now();
		const res = await this.send("system:ping", { client_time: Date.now() });
		const latency = (performance.now() - start).toFixed(2);
		return { latency, ...res };
	}

	toast(message, type = "info", duration = 3000, onClick = null) {
		const container = document.getElementById("toast-container");
		if (!container) return;

		const el = document.createElement("div");
		el.className = `toast toast-${type} fade-in`;
		el.innerHTML = `<span>${message}</span>`;
		if (typeof onClick === "function") {
			el.style.cursor = "pointer";
			el.addEventListener("click", onClick);
		}
		container.appendChild(el);

		setTimeout(() => {
			el.classList.add("fade-out");
			setTimeout(() => el.remove(), 300);
		}, duration);
	}

	debounce(fn, delayMs = 250) {
		let timer = null;
		return (...args) => {
			clearTimeout(timer);
			timer = setTimeout(() => fn(...args), delayMs);
		};
	}

	throttle(fn, limitMs = 100) {
		let lastRan = 0;
		return (...args) => {
			const now = Date.now();
			if (now - lastRan >= limitMs) {
				lastRan = now;
				fn(...args);
			}
		};
	}

	async readClipboard() {
		try {
			const res = await this.send("system:clipboard_read", {});
			if (res && res.text !== undefined) {
				return String(res.text);
			}
		} catch (e) {
			console.warn("[Bridge] Native clipboard read failed:", e);
		}
		return "";
	}

	async writeClipboard(text) {
		try {
			await this.send("system:clipboard_write", { text: String(text) });
			return true;
		} catch (e) {
			console.warn("[Bridge] Native clipboard write failed:", e);
		}
		return false;
	}

	_handleResponse(msg) {
		if (!msg) return;
		if (typeof msg === "string") {
			try {
				msg = JSON.parse(msg);
			} catch (e) {
				return;
			}
		}
		if (!msg || typeof msg !== "object") return;

		if (msg.type === "response" && msg.id) {
			const pending = this.pendingRequests.get(msg.id);
			if (pending) {
				clearTimeout(pending.timer);
				this.pendingRequests.delete(msg.id);
				if (msg.status === "ok") {
					pending.resolve(msg.data);
				} else {
					pending.reject(
						new Error(msg.message || "Unknown AHK RPC error"),
					);
				}
			}
		}
	}

	_setupMessageListener() {
		if (!window.chrome || !window.chrome.webview) return;
		if (this._listenerAttached) return;
		this._listenerAttached = true;

		window.chrome.webview.addEventListener("message", (event) => {
			let msg = event.data;
			if (typeof msg === "string") {
				try {
					msg = JSON.parse(msg);
				} catch (e) {
					return;
				}
			}
			if (!msg || typeof msg !== "object") return;

			if (msg.type === "response" && msg.id) {
				this._handleResponse(msg);
				return;
			}

			if (msg.type === "state:sync" && msg.slice) {
				const slice = msg.slice;
				const delta = msg.data || {};
				if (!this.state[slice]) this.state[slice] = {};
				Object.assign(this.state[slice], delta);

				const listeners = this.stateListeners.get(slice);
				if (listeners) {
					for (const cb of listeners) {
						try {
							cb(this.state[slice], delta);
						} catch (e) {
							console.error(e);
						}
					}
				}
				return;
			}

			if (msg.type === "event" && msg.channel) {
				const listeners = this.eventListeners.get(msg.channel);
				if (listeners) {
					for (const cb of listeners) {
						try {
							cb(msg.payload);
						} catch (e) {
							console.error(e);
						}
					}
				}
			}
		});
	}

	_emit(event, data) {
		const listeners = this.eventListeners.get(event);
		if (listeners) {
			for (const cb of listeners) {
				try {
					cb(data);
				} catch (e) {
					console.error(e);
				}
			}
		}
	}

	_loadScript(src) {
		return new Promise((resolve, reject) => {
			const script = document.createElement("script");
			script.src = src;
			script.onload = () => resolve();
			script.onerror = () =>
				reject(new Error(`Failed to load script: ${src}`));
			document.head.appendChild(script);
		});
	}

	logMacro(msg) {
		const now = new Date();
		const timeStr = [
			String(now.getHours()).padStart(2, "0"),
			String(now.getMinutes()).padStart(2, "0"),
			String(now.getSeconds()).padStart(2, "0"),
		].join(":");
		const entryText = `[${timeStr}] ${msg}`;
		if (!this._macroLogs) this._macroLogs = [];
		this._macroLogs.push(entryText);
		if (this._macroLogs.length > 500) this._macroLogs.shift();

		const consoleEl = document.getElementById("macro-log-console");
		if (consoleEl) {
			const placeholder = consoleEl.querySelector(".log-placeholder");
			if (placeholder) placeholder.remove();
			const div = document.createElement("div");
			div.className = "log-entry";
			div.innerText = entryText;
			consoleEl.appendChild(div);
			consoleEl.scrollTop = consoleEl.scrollHeight;
		}
	}

	getMacroLogs() {
		return this._macroLogs || [];
	}

	clearMacroLogs() {
		this._macroLogs = [];
		const consoleEl = document.getElementById("macro-log-console");
		if (consoleEl) {
			consoleEl.innerHTML =
				'<div class="log-placeholder" style="color: #4b5563; font-style: italic; text-align: center; padding: 20px 0;">No activity logged yet...</div>';
		}
	}

	autoScaleInput(inputEl, options = {}) {
		if (!inputEl) return null;
		if (typeof inputEl === "string")
			inputEl = document.querySelector(inputEl);
		if (!inputEl) return null;

		const minW = options.minWidth || 28;
		const maxW = options.maxWidth || 110;
		const padding = options.padding !== undefined ? options.padding : 10;

		if (!this._measureCanvas) {
			this._measureCanvas = document.createElement("canvas");
			this._measureCtx = this._measureCanvas.getContext("2d");
		}

		const adjust = () => {
			const val = inputEl.value;
			const ph = inputEl.placeholder || "";
			const textToMeasure =
				val !== "" && val !== null && val !== undefined ? String(val) : ph;

			let font = "11px Segoe UI, sans-serif";
			let boxChrome = 0;
			let letterSpacing = 0;
			try {
				const style = window.getComputedStyle(inputEl);
				const family =
					style.fontFamily && style.fontFamily !== ""
						? style.fontFamily
						: "Segoe UI, sans-serif";
				const size =
					style.fontSize && style.fontSize !== ""
						? style.fontSize
						: "11px";
				const weight = style.fontWeight || "400";
				font = `${weight} ${size} ${family}`;
				if (style.boxSizing === "border-box") {
					boxChrome =
						(parseFloat(style.paddingLeft) || 0) +
						(parseFloat(style.paddingRight) || 0) +
						(parseFloat(style.borderLeftWidth) || 0) +
						(parseFloat(style.borderRightWidth) || 0);
				}
				letterSpacing = parseFloat(style.letterSpacing) || 0;
			} catch (_) {}

			this._measureCtx.font = font;
			const textWidth =
				this._measureCtx.measureText(textToMeasure).width +
				Math.max(0, textToMeasure.length - 1) * letterSpacing;
			const totalExtra = Math.max(padding, boxChrome + 4);
			const targetWidth = Math.max(
				minW,
				Math.min(maxW, Math.ceil(textWidth + totalExtra)),
			);

			inputEl.style.width = `${targetWidth}px`;
		};

		if (inputEl._autoScaleAdjust) {
			inputEl.removeEventListener("input", inputEl._autoScaleAdjust);
			inputEl.removeEventListener("change", inputEl._autoScaleAdjust);
			inputEl.removeEventListener("focus", inputEl._autoScaleAdjust);
			inputEl.removeEventListener("blur", inputEl._autoScaleAdjust);
		}

		inputEl.classList.add("auto-scaled-input");
		inputEl.addEventListener("input", adjust);
		inputEl.addEventListener("change", adjust);
		inputEl.addEventListener("focus", adjust);
		inputEl.addEventListener("blur", adjust);

		inputEl._autoScaleAdjust = adjust;

		if (!inputEl._autoScaleIntercepted) {
			inputEl._autoScaleIntercepted = true;
			const origDescriptor = Object.getOwnPropertyDescriptor(
				HTMLInputElement.prototype,
				"value",
			);
			if (origDescriptor && origDescriptor.set) {
				Object.defineProperty(inputEl, "value", {
					get() {
						return origDescriptor.get.call(this);
					},
					set(val) {
						origDescriptor.set.call(this, val);
						if (typeof this._autoScaleAdjust === "function") {
							this._autoScaleAdjust();
						}
					},
					configurable: true,
				});
			}
		}

		requestAnimationFrame(adjust);
		return adjust;
	}

	attachScrubby(inputEl, labelEl = null, options = {}) {
		if (!inputEl) return;
		if (typeof inputEl === "string")
			inputEl = document.querySelector(inputEl);
		if (!inputEl) return;

		if (options.min != null && typeof options.min !== "function")
			inputEl.setAttribute("min", options.min);
		if (options.max != null && typeof options.max !== "function")
			inputEl.setAttribute("max", options.max);
		if (options.step != null && typeof options.step !== "function")
			inputEl.setAttribute("step", options.step);

		if (options.autoScale !== false) {
			const scaleOpts =
				typeof options.autoScale === "object"
					? options.autoScale
					: {
							minWidth: options.minWidth || 28,
							maxWidth: options.maxWidth || 80,
							padding:
								options.padding !== undefined ? options.padding : 10,
						};
			this.autoScaleInput(inputEl, scaleOpts);
		}

		const getMin = () => {
			if (typeof options.min === "function")
				return parseFloat(options.min());
			if (options.min != null) return parseFloat(options.min);
			const m = inputEl.getAttribute("min");
			return m !== null && m !== "" ? parseFloat(m) : -Infinity;
		};

		const getMax = () => {
			if (typeof options.max === "function")
				return parseFloat(options.max());
			if (options.max != null) return parseFloat(options.max);
			const m = inputEl.getAttribute("max");
			return m !== null && m !== "" ? parseFloat(m) : Infinity;
		};

		inputEl.addEventListener("change", () => {
			const v = parseFloat(inputEl.value);
			if (!isNaN(v)) {
				const minVal = getMin();
				const maxVal = getMax();
				if (v < minVal) {
					inputEl.value = minVal;
					inputEl.dispatchEvent(new Event("input", { bubbles: true }));
				} else if (v > maxVal) {
					inputEl.value = maxVal;
					inputEl.dispatchEvent(new Event("input", { bubbles: true }));
				}
			}
		});
	}

	setupCustomDropdown(wrap, selectEl, options = {}) {
		if (!wrap || !selectEl) return null;
		const trigger = wrap.querySelector(".custom-select-trigger");
		const menu = wrap.querySelector(".custom-select-menu");
		const text = wrap.querySelector(".custom-select-text");
		if (!trigger || !menu || !text) return null;

		const syncOptions = () => {
			menu.innerHTML = "";
			Array.from(selectEl.options).forEach((opt) => {
				const item = document.createElement("div");
				item.className = "custom-select-option";
				item.dataset.value = opt.value;
				item.innerHTML = `<span class="custom-select-option-text">${opt.textContent}</span>`;
				if (opt.value === selectEl.value) item.classList.add("selected");
				item.addEventListener("click", (e) => {
					e.stopPropagation();
					if (selectEl.value !== opt.value) {
						selectEl.value = opt.value;
						selectEl.dispatchEvent(
							new Event("change", { bubbles: true }),
						);
					}
					syncSelection();
					menu.classList.add("hidden");
					wrap.classList.remove("open");
				});
				menu.appendChild(item);
			});
			syncSelection();
		};

		const syncSelection = () => {
			const opt =
				selectEl.querySelector(`option[value="${selectEl.value}"]`) ||
				selectEl.options[0];
			text.textContent = opt ? opt.textContent : selectEl.value || "";
			menu.querySelectorAll(".custom-select-option").forEach((el) => {
				el.classList.toggle(
					"selected",
					el.dataset.value === selectEl.value,
				);
			});
		};

		const onTriggerClick = (e) => {
			e.stopPropagation();
			const isOpen = wrap.classList.contains("open");
			document.querySelectorAll(".custom-select-wrap.open").forEach((w) => {
				if (w !== wrap) {
					w.classList.remove("open");
					w.querySelector(".custom-select-menu")?.classList.add("hidden");
				}
			});
			if (isOpen) {
				menu.classList.add("hidden");
				wrap.classList.remove("open");
			} else {
				menu.classList.remove("hidden");
				wrap.classList.add("open");
				const cur = menu.querySelector(".custom-select-option.selected");
				if (cur) cur.scrollIntoView({ block: "nearest" });
			}
		};

		const onDocClick = (e) => {
			if (!wrap.contains(e.target)) {
				menu.classList.add("hidden");
				wrap.classList.remove("open");
			}
		};

		trigger.addEventListener("click", onTriggerClick);
		document.addEventListener("click", onDocClick);

		if (menu.children.length === 0 || options.syncOnInit) {
			syncOptions();
		} else {
			syncSelection();
		}

		return {
			syncOptions,
			syncSelection,
			destroy() {
				trigger.removeEventListener("click", onTriggerClick);
				document.removeEventListener("click", onDocClick);
			},
		};
	}
}

window.Bridge = new KairosBridge();
