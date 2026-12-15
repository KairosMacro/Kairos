const TestCounterFeature = {
	unsubscribers: [],
	container: null,
	bridge: null,

	async syncDiscordProfile(userId, isPuck = false) {
		if (!this.container) return;
		const prefix = isPuck ? "puck" : "dully";
		try {
			const res = await fetch(`https://japi.rest/discord/v1/user/${userId}`);
			const json = await res.json();
			if (json && json.data) {
				const u = json.data;

				const elAvatar = this.container.querySelector(`#avatar-${prefix}`);
				if (elAvatar && u.avatarURL) {
					elAvatar.src = u.avatarURL;
				}

				if (isPuck) {
					const elBannerImg =
						this.container.querySelector("#banner-img-puck");
					if (elBannerImg && u.bannerURL) {
						const bUrl = u.bannerURL.includes("?")
							? u.bannerURL + "&size=1024"
							: u.bannerURL + "?size=1024";
						elBannerImg.src = bUrl;
					}
				} else {
					const elBannerBox =
						this.container.querySelector("#banner-dully");
					if (elBannerBox && u.banner_color) {
						elBannerBox.style.backgroundColor = u.banner_color;
					}
				}

				const elName = this.container.querySelector(`#name-${prefix}`);
				if (elName) {
					if (u.global_name) elName.innerText = u.global_name;
					if (
						u.display_name_styles &&
						Array.isArray(u.display_name_styles.colors) &&
						u.display_name_styles.colors.length > 0
					) {
						const hexes = u.display_name_styles.colors.map(
							(c) => "#" + c.toString(16).padStart(6, "0"),
						);
						if (hexes.length >= 2) {
							elName.style.background = `linear-gradient(90deg, ${hexes[0]}, ${hexes[1]})`;
							elName.style.webkitBackgroundClip = "text";
							elName.style.webkitTextFillColor = "transparent";
						} else {
							elName.style.color = hexes[0];
						}
					}
				}
			}

			const connRes = await fetch(
				`https://japi.rest/discord/v1/user/${userId}/connections`,
			);
			const connJson = await connRes.json();
			if (connJson && Array.isArray(connJson.data)) {
				const targetList = this.container.querySelector(
					`#connections-${prefix}`,
				);
				if (targetList) {
					connJson.data.forEach((conn) => {
						let finalUrl = conn.url;
						if (!finalUrl && conn.type === "roblox" && conn.id) {
							finalUrl = `https://www.roblox.com/users/${conn.id}/profile`;
						}
						if (finalUrl) {
							const targetRow = targetList.querySelector(
								`.connection-row[data-type="${conn.type}"]`,
							);
							if (targetRow) {
								targetRow.setAttribute("data-url", finalUrl);
							}
						}
					});
				}
			}

			try {
				const presenceRes = await fetch(
					`https://api.lanyard.rest/v1/users/${userId}`,
				);
				const presenceJson = await presenceRes.json();
				if (presenceJson && presenceJson.success && presenceJson.data) {
					const status = presenceJson.data.discord_status || "offline";
					const elStatus = this.container.querySelector(
						`#status-dot-${prefix}`,
					);
					if (elStatus) {
						elStatus.className = `profile-status-dot ${status}`;
						elStatus.title =
							status.charAt(0).toUpperCase() + status.slice(1);
					}
					const customAct = presenceJson.data.activities
						? presenceJson.data.activities.find((a) => a.type === 4)
						: null;
					if (customAct && customAct.state) {
						const elQuote = this.container.querySelector(
							`#card-${prefix} .bubble-quote-text`,
						);
						if (elQuote) {
							elQuote.innerText = customAct.state;
						} else {
							const elBubble = this.container.querySelector(
								`#card-${prefix} .bubble-text`,
							);
							if (elBubble) elBubble.innerText = customAct.state;
						}
					}
				}
			} catch (ep) {}
		} catch (e) {}
	},

	async mount(container, bridge) {
		this.container = container;
		this.bridge = bridge;
		this.unsubscribers = [];

		this.syncDiscordProfile("522940239904243712", false);
		this.syncDiscordProfile("819960471863689237", true);
		this.renderCommunityRoles();

		const extLinks = container.querySelectorAll(".external-link");
		extLinks.forEach((link) => {
			const onOpenLink = async (e) => {
				e.preventDefault();
				e.stopPropagation();
				const url = link.getAttribute("data-url");
				if (!url) return;

				try {
					await bridge.send("system:open_url", { url });
					bridge.toast(`Opening: ${url}`, "info");
				} catch (err) {
					try {
						window.open(url, "_blank", "noopener,noreferrer");
					} catch (e2) {
						bridge.toast(`URL: ${url}`, "info");
					}
				}
			};
			link.addEventListener("click", onOpenLink);
			this.unsubscribers.push(() =>
				link.removeEventListener("click", onOpenLink),
			);
		});

		const messageBtns = container.querySelectorAll(".message-btn");
		messageBtns.forEach((btn) => {
			const onMessage = async (e) => {
				e.preventDefault();
				e.stopPropagation();
				const id = btn.getAttribute("data-id");
				if (!id) return;

				const discordUri = `discord://-/users/${id}`;
				const webUrl = `https://discord.com/users/${id}`;

				try {
					await bridge.send("system:open_url", { url: discordUri });
					bridge.toast("Opening Discord profile...", "info");
				} catch (err) {
					try {
						await bridge.send("system:open_url", { url: webUrl });
					} catch (_) {
						window.open(webUrl, "_blank", "noopener,noreferrer");
					}
					bridge.toast("Opening Discord web profile...", "info");
				}
			};
			btn.addEventListener("click", onMessage);
			this.unsubscribers.push(() =>
				btn.removeEventListener("click", onMessage),
			);
		});

		let avatarClickCount = 0;
		let avatarClickTimer = null;

		const onDevAvatarClick = async (e) => {
			avatarClickCount++;
			clearTimeout(avatarClickTimer);
			avatarClickTimer = setTimeout(() => {
				avatarClickCount = 0;
			}, 2200);

			const img = e.currentTarget;
			img.classList.remove(
				"avatar-bounce",
				"avatar-unlocked",
				"avatar-locked",
			);
			void img.offsetWidth;
			img.classList.add("avatar-bounce");

			if (avatarClickCount >= 7) {
				avatarClickCount = 0;
				const currentMode =
					bridge?.getState?.("macro_settings", "advanced_mode", 0) == 1 ||
					bridge?.getState?.("settings", "advanced_mode", 0) == 1 ||
					window.Bridge?.getState?.(
						"macro_settings",
						"advanced_mode",
						0,
					) == 1 ||
					window.Bridge?.getState?.("settings", "advanced_mode", 0) == 1;
				const newMode = currentMode ? 0 : 1;

				img.classList.remove("avatar-bounce");
				void img.offsetWidth;
				if (newMode === 1) {
					img.classList.add("avatar-unlocked");
				} else {
					img.classList.add("avatar-locked");
				}

				try {
					await bridge.send("settings:update_setting", {
						section: "main",
						key: "advanced_mode",
						value: newMode,
					});
				} catch (err) {
					console.warn("[Credits] Failed to persist advanced_mode:", err);
				}

				const bridges = [bridge, window.Bridge].filter(Boolean);
				bridges.forEach((b) => {
					if (typeof b.updateState === "function") {
						b.updateState("macro_settings", { advanced_mode: newMode });
						b.updateState("settings", { advanced_mode: newMode });
					} else if (b.state) {
						if (!b.state.macro_settings) b.state.macro_settings = {};
						if (!b.state.settings) b.state.settings = {};
						b.state.macro_settings.advanced_mode = newMode;
						b.state.settings.advanced_mode = newMode;
					}
				});

				if (typeof window.updateSubnavTabs === "function") {
					const acct = bridge.getState("home", "account_type", "Main");
					window.updateSubnavTabs(acct);
				}

				if (newMode === 1) {
					bridge.toast("Developer Mode Enabled!", "success");
				} else {
					const activeTab = document.querySelector(".subnav-item.active");
					if (activeTab && activeTab.id === "tab-path-runner") {
						document.getElementById("tab-home")?.click();
					}
					bridge.toast("Developer Mode Disabled", "info");
				}
			}
		};

		const devAvatars = container.querySelectorAll(
			"#avatar-dully, #avatar-puck",
		);
		devAvatars.forEach((av) => {
			av.style.cursor = "pointer";
			av.addEventListener("click", onDevAvatarClick);
			this.unsubscribers.push(() =>
				av.removeEventListener("click", onDevAvatarClick),
			);
		});

		const moreBtns = container.querySelectorAll(".more-options-btn");
		moreBtns.forEach((btn) => {
			const onMore = (e) => {
				e.preventDefault();
				e.stopPropagation();
				const a_super_secret_link =
					"https://www.youtube.com/watch?v=dQw4w9WgXcQ";
				const easterEggQuotes = [
					"Puck is the goat",
					"Bee cub when?",
					`Click me 😉`,
					"I want to tell you, ᶦ'ᵐ ᴸ",
				];
				const quote =
					easterEggQuotes[
						Math.floor(Math.random() * easterEggQuotes.length)
					];
				const onClick = quote.startsWith("Click me 😉")
					? () =>
							bridge.send("system:open_url", {
								url: a_super_secret_link,
							})
					: null;
				bridge.toast(quote, "info", 4000, onClick);
			};
			btn.addEventListener("click", onMore);
			this.unsubscribers.push(() =>
				btn.removeEventListener("click", onMore),
			);
		});
	},

	renderCommunityRoles() {
		if (!this.container) return;

		const COMMUNITY_ROLES = [
			{
				key: "contributors",
				title: "Contributor",
				color: "#5c7cfa",
				members: [
					{
						id: "723656121180487691",
						name: "Ferox",
						username: "ferox7274",
						role: "Contributor",
						roleColor: "#5c7cfa",
						quote: "",
						tooltip: "Aurex - detection architecture & fixes",
						status: "online",
						avatar:
							"https://cdn.discordapp.com/avatars/723656121180487691/abeb5b17894e82a73eb4cc20bb824f39.png",
					},
				],
			},
			{
				key: "testers",
				title: "Tester",
				color: "#cb2b72",
				members: [
					{
						id: "1031412455546568754",
						name: "Ace",
						username: "acebss",
						role: "Tester",
						roleColor: "#cb2b72",
						quote: "",
						tooltip: "I just wanna be here - Ace",
						status: "online",
						avatar:
							"https://cdn.discordapp.com/avatars/1031412455546568754/faae6b663c05440c3f7d8efaae27b6a3.png",
					},
				],
			},
		];

		COMMUNITY_ROLES.forEach((role) => {
			const countEl = this.container.querySelector(`#count-${role.key}`);
			const gridEl = this.container.querySelector(`#grid-${role.key}`);
			if (countEl) countEl.innerText = role.members.length;
			if (!gridEl) return;
			gridEl.innerHTML = "";

			role.members.forEach((m) => {
				const card = document.createElement("div");
				card.className = "tester-pill-card";
				card.setAttribute("data-id", m.id);
				card.setAttribute("data-role", m.role);

				if (m.tooltip) {
					card.classList.add("has-easter-tooltip");
					card.setAttribute("data-tooltip", m.tooltip);
				}

				const initialQuote = m.quote ? `"${m.quote}"` : `@${m.username}`;

				card.innerHTML = `
                    <div class="tester-avatar-box">
                        <img class="tester-avatar-img" id="member-avatar-${m.id}" src="${m.avatar}" onerror="this.src='https://cdn.discordapp.com/embed/avatars/3.png'" alt="${m.name}">
                        <span class="tester-status-dot ${m.status}" id="member-status-${m.id}" title="${m.status}"></span>
                    </div>
                    <div class="tester-info-box">
                        <div class="tester-primary-row">
                            <span class="tester-name" id="member-name-${m.id}" style="color: ${m.roleColor}">${m.name}</span>
                        </div>
                        <span class="tester-status-text" id="member-quote-${m.id}">${initialQuote}</span>
                    </div>

                `;

				const onOpenDiscord = async (e) => {
					e.preventDefault();
					e.stopPropagation();
					const discordUri = `discord://-/users/${m.id}`;
					const webUrl = `https://discord.com/users/${m.id}`;
					try {
						await this.bridge.send("system:open_url", {
							url: discordUri,
						});
						this.bridge.toast(`Opening ${m.name} on Discord...`, "info");
					} catch (_) {
						try {
							await this.bridge.send("system:open_url", { url: webUrl });
						} catch (err) {
							window.open(webUrl, "_blank", "noopener,noreferrer");
						}
					}
				};
				card.addEventListener("click", onOpenDiscord);
				this.unsubscribers.push(() =>
					card.removeEventListener("click", onOpenDiscord),
				);

				gridEl.appendChild(card);
				this.syncMemberLive(m);
			});
		});
	},

	async syncMemberLive(m) {
		try {
			const res = await fetch(`https://japi.rest/discord/v1/user/${m.id}`);
			const json = await res.json();
			if (json && json.data) {
				const u = json.data;
				const elAvatar = this.container.querySelector(
					`#member-avatar-${m.id}`,
				);
				if (elAvatar && u.avatarURL) elAvatar.src = u.avatarURL;

				const elName = this.container.querySelector(`#member-name-${m.id}`);
				if (elName && u.global_name) elName.innerText = u.global_name;
			}
		} catch (_) {}

		try {
			const presRes = await fetch(
				`https://api.lanyard.rest/v1/users/${m.id}`,
			);
			const presJson = await presRes.json();
			if (presJson && presJson.success && presJson.data) {
				const st = presJson.data.discord_status || "offline";
				const elDot = this.container.querySelector(
					`#member-status-${m.id}`,
				);
				if (elDot) {
					elDot.className = `tester-status-dot ${st}`;
					elDot.title = st.charAt(0).toUpperCase() + st.slice(1);
				}
				const customAct = presJson.data.activities
					? presJson.data.activities.find((a) => a.type === 4)
					: null;
				const gameAct = presJson.data.activities
					? presJson.data.activities.find((a) => a.type === 0)
					: null;
				const elQuote = this.container.querySelector(
					`#member-quote-${m.id}`,
				);
				if (elQuote) {
					if (customAct && customAct.state)
						elQuote.innerText = `"${customAct.state}"`;
					else if (gameAct && gameAct.name)
						elQuote.innerText = `Playing ${gameAct.name}`;
				}
			}
		} catch (_) {}
	},
	unmount() {
		if (this.unsubscribers) {
			for (const unsub of this.unsubscribers) {
				try {
					unsub();
				} catch (e) {
					console.error(e);
				}
			}
			this.unsubscribers = [];
		}
		this.container = null;
		this.bridge = null;
	},
};

const CreditsFeature = TestCounterFeature;
window.Bridge.registerFeature("credits", CreditsFeature);
window.Bridge.registerFeature("test_counter", TestCounterFeature);
