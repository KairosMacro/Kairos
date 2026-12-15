const StatMonitorFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,
	currentState: null,

	buffCategories: {
		buffs: [
			"melody",
			"black_bear",
			"brown_bear",
			"gummy_bear",
			"mother_bear",
			"panda_bear",
			"polar_bear",
			"science_bear",
			"beesmas_repentance",
			"baby_love",
			"beesmas_cheer",
			"clouds",
			"festive_mark",
			"flame_fuel",
			"tabby_love",
			"puppy_love",
			"unlimited_gumdrops",
			"festive_blessing",
			"whirligig_boost",
			"haste_plus",
			"bomb_sync_red",
			"bomb_sync_blue",
			"ant_challenge",
			"guiding_star_field",
		],
		items: [
			"super_smoothie",
			"marshmallow_bee",
			"jellybean_sharing",
			"oil",
			"enzyme",
			"extract_red",
			"extract_blue",
			"glue",
			"tropical_drink",
			"purple_potion",
			"stinger",
		],
		passives: [
			"pop_star",
			"scorching_star",
			"gummy_star",
			"guiding_star",
			"combo_coconut",
			"star_saw",
			"inspire_coconut",
			"petal_storm",
			"coconut_haste",
			"coconut_haste_surge",
			"emergency_coconut_shield",
			"haste_pulser",
			"focus_pulser",
			"bubble_bombs",
			"diamond_drain",
			"ignite",
			"coin_scatter",
		],
		wall: [
			"balloon_blessing",
			"bubble_bloat",
			"tide_blessing",
			"clock",
			"mondo",
			"comforting",
			"motivating",
			"satisfying",
			"refreshing",
			"invigorating",
			"tabby_blessing",
			"polar_power",
			"sticker_stack",
			"festive_nymph",
			"puffshroom_blessing",
			"robo_party",
			"galentine",
			"honeyday",
		],
		active: [
			"boost_red",
			"boost_blue",
			"boost_white",
			"haste",
			"focus",
			"precision",
			"bomb",
			"balloon_aura",
			"inspire",
			"reindeer_guidance",
			"cool_breeze",
			"map_corruption",
			"coconut_combo",
			"mechsquito_toxin",
			"honey_mark",
			"pollen_mark",
			"shower",
			"tide_power",
			"tide_surge",
			"rage",
			"precise_mark",
			"dark_heat",
			"flame_heat",
			"gummyballer_combo",
		],
		fields: [
			"sunflower",
			"dandelion",
			"mushroom",
			"blueflower",
			"clover",
			"spider",
			"bamboo",
			"strawberry",
			"pineapple",
			"stump",
			"cactus",
			"pumpkin",
			"pinetree",
			"rose",
			"mountaintop",
			"coconut",
			"pepper",
		],
	},

	buffNames: {
		melody: "Melody",
		morph: "Morph",
		bear_morph: "Bear Morph",
		black_bear: "Black Bear",
		brown_bear: "Brown Bear",
		gummy_bear: "Gummy Bear",
		mother_bear: "Mother Bear",
		panda_bear: "Panda Bear",
		polar_bear: "Polar Bear",
		science_bear: "Science Bear",
		beesmas_repentance: "Beesmas Repentance",
		baby_love: "Baby Love",
		beesmas_cheer: "Beesmas Cheer",
		clouds: "Clouds",
		festive_mark: "Festive Mark",
		flame_fuel: "Flame Fuel",
		tabby_blessing: "Tabby Blessing",
		puppy_love: "Puppy Love",
		unlimited_gumdrops: "Unlimited Gumdrops",
		coconut_haste: "Coconut Haste",
		festive_blessing: "Festive Blessing",
		whirligig_boost: "Whirligig Boost",
		haste_plus: "Haste+",
		bomb_sync_red: "Bomb Sync Red",
		bomb_sync_blue: "Bomb Sync Blue",
		ant_challenge: "Ant Challenge",
		guiding_star_field: "Guiding Star Field",

		super_smoothie: "Super Smoothie",
		marshmallow_bee: "Marshmallow Bee",
		jellybean_sharing: "Jellybean Sharing",
		oil: "Oil",
		enzyme: "Enzyme",
		extract_red: "Red Extract",
		extract_blue: "Blue Extract",
		glue: "Glue",
		tropical_drink: "Tropical Drink",
		purple_potion: "Purple Potion",
		stinger: "Stinger",

		pop_star: "Pop Star",
		scorching_star: "Scorching Star",
		gummy_star: "Gummy Star",
		guiding_star: "Guiding Star",
		combo_coconut: "Combo Coconut",
		star_saw: "Star Saw",
		inspire_coconut: "Inspire Coconut",
		petal_storm: "Petal Storm",
		coconut_haste_surge: "Coconut Haste Surge",
		emergency_coconut_shield: "Emergency Coconut Shield",
		haste_pulser: "Haste Pulser",
		focus_pulser: "Focus Pulser",
		bubble_bombs: "Bubble Bombs",
		diamond_drain: "Diamond Drain",
		ignite: "Ignite",
		coin_scatter: "Coin Scatter",

		balloon_blessing: "Balloon Blessing",
		bubble_bloat: "Bubble Bloat",
		tide_blessing: "Tide Blessing",
		clock: "Wealth Clock",
		mondo: "Mondo Blessing",
		comforting: "Comforting Nectar",
		motivating: "Motivating Nectar",
		satisfying: "Satisfying Nectar",
		refreshing: "Refreshing Nectar",
		invigorating: "Invigorating Nectar",
		tabby_love: "Tabby Love",
		polar_power: "Polar Power",
		sticker_stack: "Sticker Stack",
		festive_nymph: "Festive Nymph",
		puffshroom_blessing: "Puffshroom Blessing",
		robo_party: "Robo Party",
		galentine: "Galentine's Blessing",
		honeyday: "Honeyday Event",

		boost: "Field Boost",
		boost_red: "Red Field Boost",
		boost_blue: "Blue Field Boost",
		boost_white: "White Field Boost",
		haste: "Haste",
		crit: "Critical (Focus/Precision)",
		focus: "Focus",
		precision: "Precision",
		bomb: "Bomb Power",
		balloon_aura: "Balloon Aura",
		inspire: "Inspire",
		reindeer_guidance: "Reindeer Guidance",
		cool_breeze: "Cool Breeze",
		map_corruption: "Map Corruption",
		coconut_combo: "Coconut Combo",
		mechsquito_toxin: "Mechsquito Toxin",
		mark: "Mark (Honey/Pollen)",
		honey_mark: "Honey Mark",
		pollen_mark: "Pollen Mark",
		shower: "Star Shower",
		tide_power: "Tide Power",
		tide_surge: "Tide Surge",
		rage: "Rage",
		precise_mark: "Precise Mark",
		dark_heat: "Dark Heat",
		flame_heat: "Flame Heat",
		gummyballer_combo: "Gummyballer Combo",

		sunflower: "Sunflower",
		dandelion: "Dandelion",
		mushroom: "Mushroom",
		blueflower: "Blue Flower",
		clover: "Clover",
		spider: "Spider",
		bamboo: "Bamboo",
		strawberry: "Strawberry",
		pineapple: "Pineapple",
		stump: "Stump",
		cactus: "Cactus",
		pumpkin: "Pumpkin",
		pinetree: "Pine Tree",
		rose: "Rose",
		mountaintop: "Mountain Top",
		coconut: "Coconut",
		pepper: "Pepper",
	},

	activeBuffs: new Set(),

	getAllBuffs() {
		const set = new Set();
		Object.values(this.buffCategories).forEach((arr) => {
			arr.forEach((b) => set.add(b));
		});
		return Array.from(set);
	},

	getBuffIcon(b) {
		const iconMap = {
			blueflower: "blue_flower",
			pinetree: "pine_tree",
			mountaintop: "mountain_top",
			shower: "star_shower",
			scorch: "scorching_star",
			scorch_star: "scorching_star",
			morph: "brown_bear",
			bear_morph: "brown_bear",
			coconut_haste: "coconut_haste_surge",
			tabby_blessing: "tabby_love",
			tide_power: "tide_blessing",
			tide_surge: "tide_blessing",
			gummyballer_combo: "gummy_baller_combo",
			supersmoothie: "super_smoothie",
			precise: "precision",
			polar: "polar_bear",
			science: "science_bear",
			mother: "mother_bear",
			panda: "panda_bear",
			black: "black_bear",
			brown: "brown_bear",
			gummy: "gummy_bear",
			combo_coconut: "coconut_combo",
			combo: "coconut_combo",
		};
		return iconMap[b] || b;
	},

	formatDateExample(formatStr, now = new Date()) {
		const monthsShort = [
			"Jan",
			"Feb",
			"Mar",
			"Apr",
			"May",
			"Jun",
			"Jul",
			"Aug",
			"Sep",
			"Oct",
			"Nov",
			"Dec",
		];
		const monthsFull = [
			"January",
			"February",
			"March",
			"April",
			"May",
			"June",
			"July",
			"August",
			"September",
			"October",
			"November",
			"December",
		];

		const yyyy = now.getFullYear();
		const m = now.getMonth();
		const d = now.getDate();
		const pad2 = (n) => String(n).padStart(2, "0");

		let formatted = formatStr;
		formatted = formatted.replace(/yyyy/g, yyyy);
		formatted = formatted.replace(/MMMM/g, monthsFull[m]);
		formatted = formatted.replace(/MMM/g, monthsShort[m]);
		formatted = formatted.replace(/MM/g, pad2(m + 1));
		formatted = formatted.replace(/\bM\b/g, m + 1);
		formatted = formatted.replace(/dd/g, pad2(d));
		formatted = formatted.replace(/\bd\b/g, d);

		return formatted;
	},

	updateDateFormatOptions(container) {
		const selDate = container.querySelector("#sel-date-format");
		if (!selDate) return;
		const now = new Date();
		Array.from(selDate.options).forEach((opt) => {
			const format = opt.value;
			const example = this.formatDateExample(format, now);
			opt.textContent = `${example} (${format})`;
		});
		if (this.dateFormatDropdown) {
			this.dateFormatDropdown.syncOptions();
		}
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		const selLang = container.querySelector("#sel-ocr-lang");
		const selDate = container.querySelector("#sel-date-format");
		const chkAuto = container.querySelector("#chk-auto-graph");
		const chkBuffs = container.querySelector("#chk-all-buffs");
		const selExport = container.querySelector("#sel-export-format");

		this.updateDateFormatOptions(container);

		bridge
			.send("stat_monitor:get_ocr_languages", {})
			.then((res) => {
				if (res && res.languages && selLang) {
					selLang.innerHTML = "";
					res.languages.forEach((lang) => {
						const opt = document.createElement("option");
						opt.value = lang;
						opt.innerText = lang;
						selLang.appendChild(opt);
					});
					const cur =
						this.currentState?.ocr_language ||
						bridge.getState("stat_monitor", "ocr_language", "en-US");
					if (cur) selLang.value = cur;
					if (this.ocrLangDropdown) this.ocrLangDropdown.syncOptions();
				}
			})
			.catch(() => {});

		if (typeof bridge.setupCustomDropdown === "function") {
			const wrapLang = container.querySelector("#wrap-ocr-lang");
			const wrapDate = container.querySelector("#wrap-date-format");
			const wrapExport = container.querySelector("#wrap-export-format");

			if (wrapLang && selLang)
				this.ocrLangDropdown = bridge.setupCustomDropdown(
					wrapLang,
					selLang,
					{ syncOnInit: true },
				);
			if (wrapDate && selDate)
				this.dateFormatDropdown = bridge.setupCustomDropdown(
					wrapDate,
					selDate,
					{ syncOnInit: true },
				);
			if (wrapExport && selExport)
				this.exportFormatDropdown = bridge.setupCustomDropdown(
					wrapExport,
					selExport,
					{ syncOnInit: true },
				);
		}

		if (selLang) {
			selLang.addEventListener("change", async () => {
				await bridge
					.send("stat_monitor:update_setting", {
						key: "ocr_language",
						value: selLang.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		if (selDate) {
			selDate.addEventListener("change", async () => {
				await bridge
					.send("stat_monitor:update_setting", {
						key: "date_format",
						value: selDate.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		if (chkAuto) {
			chkAuto.addEventListener("change", async () => {
				const val = chkAuto.checked ? 1 : 0;
				await bridge
					.send("stat_monitor:update_setting", {
						key: "auto_open_graph",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		if (chkBuffs) {
			chkBuffs.addEventListener("change", async () => {
				const val = chkBuffs.checked ? 1 : 0;
				await bridge
					.send("stat_monitor:update_setting", {
						key: "generate_all_buffs",
						value: val,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		if (selExport) {
			selExport.addEventListener("change", async () => {
				await bridge
					.send("stat_monitor:update_setting", {
						key: "export_format",
						value: selExport.value,
					})
					.catch((e) => bridge.toast(e.message, "error"));
			});
		}

		const btnGen = container.querySelector("#btn-gen-test-graph");
		if (btnGen) {
			btnGen.addEventListener("click", async () => {
				try {
					const res = await bridge.send(
						"stat_monitor:generate_test_graph",
						{},
					);
					bridge.toast(res.message || "Generating test graph...", "info");
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnCopyDetected = container.querySelector("#btn-copy-detected");
		if (btnCopyDetected) {
			btnCopyDetected.addEventListener("click", async () => {
				try {
					const res = await bridge.send("stat_monitor:copy_detected", {});
					bridge.toast(
						res.message || "Copied detected buffs to clipboard",
						"info",
					);
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const chkDebugTooltip = container.querySelector("#chk-debug-tooltip");
		if (chkDebugTooltip) {
			chkDebugTooltip.addEventListener("change", async (e) => {
				try {
					await bridge.send("stat_monitor:toggle_debug_tooltip", {
						enabled: e.target.checked,
					});
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnOpenFolder = container.querySelector("#btn-open-folder");
		if (btnOpenFolder) {
			btnOpenFolder.addEventListener("click", async () => {
				try {
					await bridge.send("stat_monitor:open_graphs_folder", {});
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnDrawActive = container.querySelector("#btn-draw-active");
		if (btnDrawActive) {
			btnDrawActive.addEventListener("click", async () => {
				try {
					const res = await bridge.send(
						"stat_monitor:force_draw_active",
						{},
					);
					bridge.toast(res.message || "Drawing active graph...", "info");
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		const btnRedrawFile = container.querySelector("#btn-redraw-file");
		if (btnRedrawFile) {
			btnRedrawFile.addEventListener("click", async () => {
				try {
					const res = await bridge.send("stat_monitor:redraw_file", {});
					if (res && res.status === "ok") {
						bridge.toast("Redrawing from selected file", "info");
					}
				} catch (err) {
					bridge.toast(err.message, "error");
				}
			});
		}

		this.setupBuffModal();

		const unsub = bridge.onState("stat_monitor", (state) => {
			this.currentState = state;
			this.renderState(container, state);
		});
		this.unsubscribers.push(unsub);

		const initState = bridge.getState("stat_monitor");
		if (initState) {
			this.currentState = initState;
			this.renderState(container, initState);
		} else {
			const resp = await bridge
				.send("stat_monitor:get_state", {})
				.catch(() => null);
			if (resp) {
				this.currentState = resp;
				this.renderState(container, resp);
			}
		}
	},

	setupBuffModal() {
		const modal = this.container.querySelector("#buff-toggles-modal");
		const btnOpen = this.container.querySelector("#btn-open-buff-modal");
		const btnClose = this.container.querySelector("#btn-close-buff-modal");
		const btnSave = this.container.querySelector("#btn-save-buff-modal");
		const btnAll = this.container.querySelector("#btn-buff-select-all");
		const btnNone = this.container.querySelector("#btn-buff-deselect-all");
		const grid = this.container.querySelector("#buff-grid-scroll");
		const txtSearch = this.container.querySelector("#txt-buff-search");
		const btnClearSearch = this.container.querySelector(
			"#btn-clear-buff-search",
		);

		if (!modal || !btnOpen || !grid) return;

		const allBuffs = this.getAllBuffs();

		this.activeBuffs.clear();
		let html = "";
		allBuffs.forEach((b) => {
			const displayName = this.buffNames[b] || b.replace(/_/g, " ");
			const iconName = this.getBuffIcon(b);
			html += `
                <div class="buff-chip-toggle active" data-buff="${b}">
                    <img class="buff-chip-icon" src="../assets/packs/default/buff_icons/${iconName}.png" onerror="this.src='../assets/packs/default/buff_icons/warning.png'" alt="" />
                    <span class="buff-chip-name">${displayName}</span>
                </div>
            `;
			this.activeBuffs.add(b);
		});
		grid.innerHTML = html;

		const updateBuffCountDisplay = () => {
			const total = allBuffs.length;
			const monitored = this.activeBuffs.size;
			const ignored = total - monitored;
			const statusEl = this.container.querySelector("#buff-status-count");
			const modalEl = this.container.querySelector("#buff-modal-count");
			const summary = `${monitored} / ${total} Monitored (${ignored} Ignored)`;
			if (statusEl) statusEl.textContent = summary;
			if (modalEl) modalEl.textContent = summary;
		};

		const syncBuffStates = (buffsData) => {
			if (!buffsData) return;
			this.activeBuffs.clear();
			const groupFallbacks = {
				focus: "crit",
				precision: "crit",
				honey_mark: "mark",
				pollen_mark: "mark",
				boost_red: "boost",
				boost_blue: "boost",
				boost_white: "boost",
				black_bear: "bear_morph",
				brown_bear: "bear_morph",
				gummy_bear: "bear_morph",
				mother_bear: "bear_morph",
				panda_bear: "bear_morph",
				polar_bear: "bear_morph",
				science_bear: "bear_morph",
			};
			allBuffs.forEach((b) => {
				let isEnabled = true;
				if (buffsData[b] !== undefined) {
					isEnabled = buffsData[b] == 1;
				} else if (
					groupFallbacks[b] &&
					buffsData[groupFallbacks[b]] !== undefined
				) {
					isEnabled = buffsData[groupFallbacks[b]] == 1;
				} else if (b.endsWith("_bear")) {
					const shortColor = b.replace("_bear", "");
					if (buffsData[shortColor] !== undefined) {
						isEnabled = buffsData[shortColor] == 1;
					} else if (buffsData["morph"] !== undefined) {
						isEnabled = buffsData["morph"] == 1;
					}
				}
				if (isEnabled) this.activeBuffs.add(b);
			});
			grid.querySelectorAll(".buff-chip-toggle").forEach((el) => {
				el.classList.toggle(
					"active",
					this.activeBuffs.has(el.dataset.buff),
				);
			});
			updateBuffCountDisplay();
		};

		const fetchBuffs = () => {
			this.bridge
				.send("stat_monitor:get_detectable_buffs", {})
				.then((res) => {
					if (res && res.buffs) {
						syncBuffStates(res.buffs);
					}
				})
				.catch(() => {});
		};

		fetchBuffs();

		let currentCat = "all";
		let searchQuery = "";

		const filterGrid = () => {
			const chips = grid.querySelectorAll(".buff-chip-toggle");
			const q = searchQuery.trim().toLowerCase();

			chips.forEach((chip) => {
				const b = chip.dataset.buff;
				const displayName = (
					this.buffNames[b] || b.replace(/_/g, " ")
				).toLowerCase();
				if (q) {
					const searchMatch =
						b.toLowerCase().includes(q) || displayName.includes(q);
					chip.style.display = searchMatch ? "flex" : "none";
				} else {
					const catMatch =
						currentCat === "all" ||
						this.buffCategories[currentCat]?.includes(b);
					chip.style.display = catMatch ? "flex" : "none";
				}
			});
		};

		if (txtSearch) {
			txtSearch.addEventListener("input", () => {
				searchQuery = txtSearch.value;
				if (btnClearSearch) {
					btnClearSearch.style.display = searchQuery ? "flex" : "none";
				}
				filterGrid();
			});
		}

		if (btnClearSearch) {
			btnClearSearch.addEventListener("click", () => {
				if (txtSearch) {
					txtSearch.value = "";
					txtSearch.focus();
				}
				searchQuery = "";
				btnClearSearch.style.display = "none";
				filterGrid();
			});
		}

		const catBtns = this.container.querySelectorAll(".buff-tab-btn");
		catBtns.forEach((btn) => {
			btn.addEventListener("click", () => {
				catBtns.forEach((b) => b.classList.remove("active"));
				btn.classList.add("active");
				currentCat = btn.dataset.cat;
				filterGrid();
			});
		});

		grid.querySelectorAll(".buff-chip-toggle").forEach((chip) => {
			chip.addEventListener("click", () => {
				const b = chip.dataset.buff;
				if (this.activeBuffs.has(b)) {
					this.activeBuffs.delete(b);
					chip.classList.remove("active");
				} else {
					this.activeBuffs.add(b);
					chip.classList.add("active");
				}
				updateBuffCountDisplay();
			});
		});

		btnOpen.addEventListener("click", () => {
			if (txtSearch) {
				txtSearch.value = "";
				searchQuery = "";
			}
			if (btnClearSearch) btnClearSearch.style.display = "none";
			fetchBuffs();
			filterGrid();
			modal.classList.remove("hidden");
		});
		btnClose.addEventListener("click", () => modal.classList.add("hidden"));
		modal.addEventListener("click", (e) => {
			if (e.target === modal) modal.classList.add("hidden");
		});
		btnSave.addEventListener("click", async () => {
			const buffsObj = {};
			allBuffs.forEach((b) => {
				buffsObj[b] = this.activeBuffs.has(b) ? 1 : 0;
			});
			try {
				await this.bridge.send("stat_monitor:save_detectable_buffs", {
					buffs: buffsObj,
				});
				this.bridge.toast("Detectable buffs saved", "info");
			} catch (err) {
				this.bridge.toast(
					"Failed to save detectable buffs: " + err.message,
					"error",
				);
			}
			modal.classList.add("hidden");
		});

		if (btnAll) {
			btnAll.addEventListener("click", () => {
				const targetList =
					currentCat === "all"
						? allBuffs
						: this.buffCategories[currentCat] || [];
				targetList.forEach((b) => this.activeBuffs.add(b));
				grid.querySelectorAll(".buff-chip-toggle").forEach((el) => {
					if (targetList.includes(el.dataset.buff))
						el.classList.add("active");
				});
				updateBuffCountDisplay();
			});
		}

		if (btnNone) {
			btnNone.addEventListener("click", () => {
				const targetList =
					currentCat === "all"
						? allBuffs
						: this.buffCategories[currentCat] || [];
				targetList.forEach((b) => this.activeBuffs.delete(b));
				grid.querySelectorAll(".buff-chip-toggle").forEach((el) => {
					if (targetList.includes(el.dataset.buff))
						el.classList.remove("active");
				});
				updateBuffCountDisplay();
			});
		}
	},

	renderState(container, state) {
		if (!state) return;

		const selLang = container.querySelector("#sel-ocr-lang");
		const selDate = container.querySelector("#sel-date-format");
		const chkAuto = container.querySelector("#chk-auto-graph");
		const chkBuffs = container.querySelector("#chk-all-buffs");
		const selExport = container.querySelector("#sel-export-format");

		if (selLang && state.ocr_language) {
			let found = false;
			for (let i = 0; i < selLang.options.length; i++) {
				if (selLang.options[i].value === state.ocr_language) {
					found = true;
					break;
				}
			}
			if (!found) {
				const opt = document.createElement("option");
				opt.value = state.ocr_language;
				opt.textContent = state.ocr_language;
				selLang.appendChild(opt);
			}
			selLang.value = state.ocr_language;
		}

		if (selDate && state.date_format) {
			let found = false;
			for (let i = 0; i < selDate.options.length; i++) {
				if (selDate.options[i].value === state.date_format) {
					found = true;
					break;
				}
			}
			if (!found) {
				const opt = document.createElement("option");
				opt.value = state.date_format;
				const example = this.formatDateExample(state.date_format);
				opt.textContent = `${example} (${state.date_format})`;
				selDate.appendChild(opt);
			}
			selDate.value = state.date_format;
		}

		if (chkAuto && state.auto_open_graph !== undefined)
			chkAuto.checked = state.auto_open_graph == 1;
		if (chkBuffs && state.generate_all_buffs !== undefined)
			chkBuffs.checked = state.generate_all_buffs == 1;
		if (selExport && state.export_format)
			selExport.value = state.export_format;

		if (this.ocrLangDropdown) this.ocrLangDropdown.syncSelection();
		if (this.dateFormatDropdown) this.dateFormatDropdown.syncSelection();
		if (this.exportFormatDropdown) this.exportFormatDropdown.syncSelection();

		const cardTestGraph = container.querySelector("#card-test-graph");
		const isAdvanced =
			this.bridge?.getState("settings", "advanced_mode", 0) == 1;
		if (cardTestGraph) cardTestGraph.classList.remove("hidden");
	},

	unmount() {
		this.activeBuffs.clear();
		this.unsubscribers.forEach((u) => {
			try {
				u();
			} catch (e) {}
		});
		this.unsubscribers = [];
		this.container = null;
		this.bridge = null;
	},
};

window.Bridge.registerFeature("stat_monitor", StatMonitorFeature);
