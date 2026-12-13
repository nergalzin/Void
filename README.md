<div align="center">

# 💠 Void

**A fork of [end4-pC](https://github.com/pctrade/end4-pC) by [@pctrade](https://github.com/pctrade), itself built on [illogical-impulse](https://github.com/end-4/dots-hyprland) by [@end-4](https://github.com/end-4)**
Customized and maintained by **[@nergalzin](https://github.com/nergalzin)**

</div>

---

## ✨ What's different in this fork

| | |
|---|---|
| ⌨️ **Keybind cheat sheet** | `Super + /` opens a sheet (rounded window or full screen, your choice) with all your Hyprland keybinds grouped into cards (Shell, Window, Workspace, Apps, Media, your own custom binds…) with a live filter. The launcher no longer lists keybinds with `<`. A bind in your `custom/keybinds.lua` replaces the default bind with the same key combo. |
| 🖥️ **System tab** | The cheat sheet has a second tab, **System** (`Ctrl + Tab`): CPU, GPU and memory specs, live CPU/GPU usage, temperatures, clocks, VRAM, RAM/swap and per-drive usage for every HDD/SSD/NVMe. AMD, NVIDIA and Intel; no root needed. Clicking the bar's resources widget also opens this tab (click again to close). |
| 💽 **Drive health** | Each drive card in the **System** tab shows its **SMART health**: a *Good / Caution / Bad* badge, remaining life (NVMe and SSDs that report it), power-on time and total data written, plus a *Details* list (reallocated / pending / uncorrectable sectors, spare blocks, media errors, temperature…) with a plain-language hint per row. Values are read from **UDisks2** (the same data GNOME Disks shows), so no root, `smartctl` or sudoers rule is needed, and nothing is written to the drive or started on it (no self-tests). USB sticks and drives without SMART show *SMART not available*. Needs the `udisks2` service (installed with most desktops). |
| 🤖 **AI usage tab** | Third cheat sheet tab with the plan limits of **Claude** and **ChatGPT** side by side, each with its logo: usage %, reset countdowns (Claude: 5-hour session + weekly, plus per-model limits when your plan has them; ChatGPT/Codex: the plan's usage windows), extra usage / credits and Claude's weekly usage per product. Reads the local **Claude Code** (`~/.claude/.credentials.json`) and **Codex / ChatGPT desktop** (`~/.codex/auth.json`) logins; **both are off by default** — turn each one on with the button in the tab or in *Settings › Interface › Cheat sheet › AI usage tab*; until then nothing is read or sent. Tokens are only sent to `api.anthropic.com` / `chatgpt.com` and are never refreshed by the shell. Uses the same unofficial endpoints as Claude Code's `/usage` and Codex's `/status`, so it may break if they change. |
| 🌀 **Fans tab (CoolerControl)** | Fourth cheat sheet tab that controls the **GPU fan** through the [CoolerControl](https://gitlab.com/coolercontrol/coolercontrol) daemon: live GPU temperatures and fan speed, a list of curves (plus the driver's automatic control) where clicking only **selects** and the **Apply** / **Delete** buttons act on the selection (an *In use* badge marks what the fan follows), and a graph editor for the selected curve — drag points, click to add, right-click to remove, choose the temperature sensor, rename, create, *Save* or *Save and apply*. The speed can only stay the same or rise with temperature, and the point count/temperature range follow what the card accepts (e.g. 2–5 points, 25–100 °C on RDNA). Needs `coolercontrold` running and an access token (see *Fans tab setup* below); it only talks to the daemon on this PC. Open it with `qs ipc call cheatsheet fans` or the optional `fanCurvesToggle` keybind. |
| 📊 **AI Usage bar widget** | The bar's *AI Usage* widget shows **Claude Code** and **Codex** side by side, each with its own logo and the plan usage % (Claude: 5-hour session; Codex: the plan window, e.g. monthly on Go). Hover for every limit with progress bars and reset countdown + time (Claude 5-hour and weekly, Codex plan windows, extra usage/credits when on) plus the Claude Code sessions running on the PC. Click the Claude logo to open the **Claude** app, the Codex logo to open the **ChatGPT desktop** app (falls back to the website). Show/hide each one in *Settings › Bar › AI Usage*; the numbers use the same opt-in switches as the AI usage tab (off by default; until on, the widget shows "—"). |
| 🎛️ **Cheat sheet styling** | *Settings › Interface › Cheat sheet*: window or fullscreen mode, Super key symbol (Arch, ⌘, Windows… Nerd Font glyphs), macOS-style modifier symbols, F-key and mouse symbols, split keycaps, font sizes. Same `cheatsheet.*` options as illogical-impulse. |
| 🌙 **Night light menu** | Right-click the night light button in the right sidebar (or *Settings › General › Night light*): set the **on/off times** of the automatic schedule, the color temperature, and what happens **when the PC starts** (off, on, or follow the schedule). Starts **off** by default. |
| 🎵 **Media players overlay** | New widget in the `Super + G` overlay (music note icon in its top bar): every media player open right now with its app icon and name; switch between them, previous / play-pause / next and per-app volume. Works with the controller too. |
| 🎮 **Gamepad support** | *Settings › Services › Gamepad*: press a controller button (default: the Xbox / PS / Nintendo *home* button) to open the widget overlay, the same as `Super + G`, or any other panel you pick. While the overlay is open you can **drive it with the controller**: d-pad / left stick moves a focus ring between every button, tab (e.g. Output/Input, CPU/RAM/Swap) and slider, the bottom button (A / ✕ / B) selects, left/right changes a focused slider (e.g. an app's volume), the right button (B / ○ / A) or Start closes it and the bumpers change the system volume. While it's open the controller works **only in the overlay** (buttons, sticks, touchpad and motion sensors are taken from the game/app behind it until you close it), and the focused game can be **paused** until you close it: separate switches for Xbox/standard controllers and for PlayStation/Nintendo ones (on by default, since emulators and Steam read those directly). A hint bar shows your controller's **brand logo** (Xbox, PlayStation or Nintendo) and its button labels. Works with USB and Bluetooth controllers plugged in at any time; outside the overlay games receive every button as usual. Off by default; needs `python-evdev` (`sudo pacman -S python-evdev`). |
| 💊 **Workspaces capsule** | *Settings › Bar › Workspaces › Workspaces on a capsule* (GNOME, Dots and Ticks styles): the workspace indicator sits on a soft rounded capsule, and the GNOME dots get a little bigger, in the horizontal and the vertical bar. Off by default. |
| ✨ **Highlighted Hug bar** | The **Hug** and **Split Hug** bar styles (horizontal bar) use the Material look of M3 / M3 Hug: widgets on highlighted pills, round launcher button and a round, cookie-shaped **power button**. |
| 🎮 **Controller battery widget** | The bar's *Controller Battery* widget (Xbox, DualSense…) shows the charge of every connected controller. **Hover it** for a card with the battery bar, charging state, time left, connection type (Bluetooth / USB) and a **Turn off controller** button (Bluetooth controllers only; it disconnects the pad, which powers it off). **Right-click** it for a menu (turn off, Bluetooth settings, gamepad settings, battery notifications). The low / critical battery notifications carry a **Turn off controller** button too, and a new *controller fully charged* notification can be switched off in *Settings › General › Device batteries*. The hover card also draws the **battery history of the last 6 hours** (saved on disk) and, when the controller reports no time left (DualSense), shows an **estimate** (`~`) from the pace measured in that history. For a **DualSense** it has a *Light bar* row (also in *Settings › Services › Gamepad*): **Normal** (untouched), **Theme** (the light bar takes the colour of your wallpaper theme) or **Off** (saves battery); it writes to the controller's hidraw node, so it needs the `steam-devices` udev rules (or any rule that makes the DualSense hidraw writable). |
| 🛡️ **Privacy indicator** | A small chip appears next to the bar's system icons **only while an app uses the microphone, the camera or shares your screen** (a blinking dot plus an icon for each; it turns **red while the screen is shared**). **Hover it** to see which app uses what, **click it** to mute/unmute the microphone. Detection goes through PipeWire (ignoring EasyEffects, audio visualizers and level meters) plus apps that open `/dev/video*` directly. *Settings › Bar › Privacy indicator* turns it off or enables a notification when an app starts using one of them. |
| 🔍 **Search inside Settings** | A **Search** button in the Settings sidebar (or `Ctrl + F`) finds any page, section or option by keyword and jumps straight to it. |
| 📐 **Roomier Settings panel** | Bigger, better-proportioned window; nothing is cut off at the bottom of the sidebar. |
| 🔐 **Login screen (SDDM)** | *Settings › Login screen*: restyle the [sddm-theme-corners](https://github.com/aczw/sddm-theme-corners) login screen from the shell. Pick the **current wallpaper** or any other image as the background, **generate the colors from your wallpaper palette** (login button, fields, popups, session/power buttons, date and time), choose the **font**, the **date / clock size and weight** (defaults taken from the dotfiles: Atkinson Hyperlegible, date 36 regular, clock 48 bold, 12-hour), **override the color of any element** (date, clock, text boxes, login / session / power buttons, menus…) with a hex value, and pick the features: user photo, show password, 24-hour clock, corner radius, login button text. Nothing changes until you press **Apply to SDDM**. Needs a one-time setup, see [Login screen (SDDM)](#-login-screen-sddm-optional). |

| 🔒 **Offline Translator** | *Settings › Interface › Left Sidebar › Offline Translator tab*: a **Translator** tab in the left sidebar that translates **entirely on your PC**. Nothing you type is sent anywhere (the script blocks every network socket while translating). The first time the tab opens it offers a one-click setup that creates a private Python environment under `~/.local/share/void/translate` (no `sudo`, nothing installed system-wide) and downloads the [Argos Translate](https://github.com/argosopentech/argos-translate) language packs once (**Brazilian Portuguese** by default, code `pb`; European Portuguese is `pt`; add more with `scripts/translate/setup.sh <codes>`). Language is detected offline. Replaces the old `trans` + Google tab. Spanish → English uses an old package format that is not supported yet. |
| 🔠 **Offline Screen Translator** | *Settings › Interface › Left Sidebar › Screen Translator (offline)* adds a **Translate text** button to the screenshot region selector (`Super + Shift + S`). Pick a region (pause the movie or anime first): the screen freezes, the text is read with **tesseract** (white / yellow subtitles with a dark outline get their own pass) and translated **on your PC**, and the translation is drawn over the original text. *Copy* puts it in the clipboard; `Esc` or a click outside closes. Optional shortcut: `hl.bind("SUPER + SHIFT + Y", hl.dsp.global("quickshell:regionTranslate"), { description = "Utilities: Translate text on screen (offline)" })` in your Hyprland keybinds, or `qs -c Void ipc call region translate`. Needs the offline Translator installed and the tesseract data of the languages you read (`sudo pacman -S tesseract-data-por`). Nothing leaves the computer. |
| 🧹 **Features removed** | The online *Translator* (Google), the online *Screen Translator* (Google Cloud, `Super + Shift + T`), **Google Lens** (image search button), **music recognition** (SongRec button), the Gemini clock auto-styling and the Gemini *translation generator* (welcome screen and *Settings › General › Language*) were removed. The **Dynamic Island** bar widget and the **Niri compositor support** (Niri backend, settings page, backdrop; the *Niri Like* overview and animation styles still work on Hyprland) were removed. The **Glassy UI** (frosted-glass) option, the **Dashboard** style of the Settings panel and the **Football** sidebar page (sports betting parlays) are not included either. `Super + Shift + T` can open the System tab instead (see below). |
| 🖥️ **Local-only AI chat** | The *Intelligence* sidebar only talks to models running on your machine (Ollama, vLLM, or any OpenAI-compatible server on `localhost`). Online models, API keys and the `/key` command were removed. Click the model name at the top to pick a model (size, quantization, tools/vision/thinking badges, loaded-in-VRAM status, unload and delete buttons); temperature, system prompt, save/load/clear and attach are buttons too. The gear in the model list opens the *Ollama* card: start/stop Ollama (as a user service the shell owns, optional autostart), see which GPU/backend it uses, and choose the disk where models are stored (with an optional safe move of the models already downloaded). **Browse and download models** in the model list opens a catalog of the whole Ollama library ranked for your PC (best first or worst first, from your GPU memory, RAM and chosen context size; sizes and speeds are estimates), with filters, search and a download button per model (progress, cancel/resume, free-space check). The list is read from ollama.com and cached; offline it uses a bundled copy. The speed icon on an installed model runs a **one-click benchmark** (about 10 s, ~160 tokens): the measured tok/s and GPU share replace the estimate in the catalog, and the measurements calibrate the estimates of the models you haven't tried. **Free VRAM now** (on by default) ranks with the VRAM other apps leave free instead of the total, refreshed every 15 s while the catalog is open. Optional **game mode** (off by default, switch in the Ollama card): unloads the models from the GPU while a Steam/Proton (`steam_app_*`) or gamescope window is open, and again after each answer, so a game never loses VRAM to the AI. The `set_shell_config` function **asks for approval** (Reject / Approve) before changing anything, and cannot touch its own permissions, the Ollama settings or policies. |
| 🎨 **Clock presets** | *Settings › Desktop › Cookie clock settings › Clock preset*: choose a visual style for the cookie clock — None (manual), Abstract, Anime, City/Space, Minimalist, Landscape, Plants, Person. No AI or API key needed. |
| 🍅 **Digital Pomodoro** | The Pomodoro in the right sidebar (*Timer* tab) has a **digital clock** view next to the dial: phase, cycle, big countdown and progress bar, with **−/+** buttons to change the **focus** and **break** length right there (locked while it's running). Switch with the button at the top right, or in *Settings › General › Time › Pomodoro*, which also has the long break length and cycles. |
| 🖼️ **HD album covers** | Covers are upgraded to high resolution (up to 1000–1200 px): first by asking the player itself for a bigger image (YouTube/YouTube Music, Google, Jellyfin, Navidrome), then by looking the album up on **iTunes**, **Deezer** and **MusicBrainz / Cover Art Archive**. On YouTube the real album cover is preferred over the video thumbnail (also for "Artist - Topic" / VEVO channels); a music-note icon is shown instead of a blurry crop. Downloads never show a half-loaded image. *Clear cover cache* in the player's ⋮ menu. |
| 🎤 **Better synced lyrics** | Smarter LRCLIB lookups (several artist/title/album combinations, duration matching), so tracks with multiple artists find their lyrics. If LRCLIB has no synced lyrics, the shell also tries **BetterLyrics/Boidu** (TTML). Lyrics without timestamps still scroll along with the song, with a **Not synced** badge; when there are none you get *Lyrics not available* and a **Try again** button. Seeking resyncs the lyrics. In the left-sidebar player the waveform only shows when there are no lyrics. |
| 🎚️ **Player selector** | The left-sidebar player has a working app selector with friendly names (no duplicates, no `playerctld`). It **follows whatever starts playing**, but an app you picked by hand stays selected while it's playing; when it closes it goes back to automatic. |
| 🌐 **Webapps, isolated** | *Settings › Services › Webapps*: choose the **browser** (Automatic, Brave, Helium, Chromium, Chrome, Vivaldi, Edge, Thorium — whatever is installed) and give every webapp its **own isolated profile** (separate logins, cookies and cache, own window), like Linux Mint's *webapp-manager*. Removing a webapp also deletes its profile. Webapp icons **follow your icon theme** (e.g. Papirus' WhatsApp/YouTube Music icons) and fall back to the site's own icon. Rename a webapp or **click its icon to pick your own** (a theme icon or any image); the workspace indicator shows the webapp's icon too. |
| 🦆 **Duck.ai quick window** | `Super + Shift + D` shows/hides **Duck.ai** floating and centered over any workspace (the conversation stays there while hidden). In the app menu, type **`duck` + your question** and press Enter to ask it right away. It uses your Duck.ai webapp (created on first use, or again if you delete it, with your icon theme's DuckDuckGo icon); *Settings › Services › Webapps › Quick window* can put another webapp on the shortcut. Hyprland binding: `hl.bind("SUPER + SHIFT + D", hl.dsp.global("quickshell:webappQuickToggle"))`. |
| ☁️ **MEGA cloud next to your drives** | The cheat sheet's **System** tab (`Super + /`) shows a **MEGA** card in *Storage*, beside your drives: used / total space, whether it's synced, syncing (with %) or has a problem, your synced folders and transfers, plus a button to open MEGA (your MEGA webapp if you have one). There's also a **MEGA bar widget** (*Settings › Bar*): a simple sync-state icon; hover it to see how much MEGA space is used and free, synced folders and transfers, click to open MEGA, right click to refresh. Needs [MEGAcmd](https://github.com/meganz/MEGAcmd) (`paru -S megacmd`) and a one-time `mega-login you@email` in a terminal — the shell only reads the status and never sees your password. |
| 🎨 **Pick the theme color from your wallpaper** | *Settings › Quick › Wallpaper & Colors* shows up to 8 colors sampled from the current wallpaper (most vivid first; the thumbnail is used for video wallpapers). Click one to make it the main color of the whole theme; the check marks the active one. **Auto** goes back to the colors Void picks from the wallpaper. Changing the wallpaper also returns to Auto. It uses the same `switchwall.sh --color` accent that the eyedropper button on the wallpaper preview sets, so the Material scheme (Tonal Spot, Expressive…) still applies on top. |
| 📁 **Papirus folder color** | *Settings › Quick › Papirus folder color* shows every Papirus folder color (all 25, drawn with the real icons) plus **Auto** and **Default**. **Auto** picks, after every wallpaper or color change, the Papirus color closest to your wallpaper; a **fixed color** stays when the wallpaper changes; **Default** is plain Papirus. It builds a tiny theme (`Papirus-Dark-Folder-<color>`, about 3 MB, hidden from the icon-theme list) in `~/.local/share/icons` that inherits Papirus and only repoints the folder icons, so the system theme is never touched. Works with Papirus, Papirus-Dark and Papirus-Light; any other icon theme is left alone. |
| 🎞️ **Wallpaper Engine Workshop** | In the wallpaper selector pick **Steam Workshop**. **Online** (☁️) browses the public Workshop (trending, most recent, most subscribed, search, *Anime only*, and a type button: *Video*, *Scene* or both) with no login and no API key; click a wallpaper to open it in Steam and press *Subscribe*. **My library** (🎞️) lists everything Steam says you are subscribed to: **Downloaded**, **Not downloaded** (subscribed but the files are missing) and **Unsupported** (Web/Application, and Scene when `linux-wallpaperengine` is missing; shown dimmed), with the size on disk. A second row, **Source**, separates what came from the **Steam Workshop** from what did not: wallpapers *made in* or *built into* Wallpaper Engine, and the plain video files in your *Live Wallpaper Folder* (Settings › Interface). Only Workshop downloads can be deleted; click a downloaded Video or Scene to set it. **Download all** (and the ☁️ button on a card) asks your running Steam client to download every subscribed wallpaper missing from the PC, with a progress bar and *Cancel*, without opening any window. It also brings back wallpapers you deleted here, which Steam alone never downloads again. It is off until you confirm it once (or turn on Settings › Interface › *Steam Workshop: download through Steam*): it uses Valve's Steamworks library (`libsteam_api.so`), fetched once from the Steamworks.NET project at a fixed version, checked against a fixed SHA-256 before every use and kept in `~/.local/share/quickshell/steamworks` (not in this repo). No password is used; while it downloads Steam shows you as playing Wallpaper Engine. Hover a card to **delete** its downloaded files (or use **Delete downloaded** for the whole list); deleting never unsubscribes you, the card has a button to open its Workshop page for that. A **18+** button shows or hides *Questionable* and *Mature* items (hidden by default, in both views). The ✅ **Requirements** button lists what is needed and what is missing: Steam (open and signed in for downloads), Wallpaper Engine installed in Steam (Scene wallpapers use its files), `mpvpaper`, `linux-wallpaperengine`, the Steam download helper (installed on the first *Download all*), `ffmpeg`, `xdg-open` and internet. *Video* wallpapers play with `mpvpaper`; *Scene* wallpapers play with [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) (`paru -S linux-wallpaperengine-git`; it uses the assets of your Wallpaper Engine install). It is unofficial: most scenes work, a few render with missing effects, and 3D scenes do not run yet (they are marked *Scene: won't run* and your previous wallpaper is kept). The theme colours come from a frame of the running scene, it pauses by itself when a game is fullscreen, and Settings › Background › Live wallpaper sets its FPS limit (default 30) and sound (off by default). *Web* and *Application* wallpapers cannot be applied. |
| 🔁 **Wallpaper rotation (your picks)** | In the wallpaper selector, **right-click** an image and press *Add to rotation* (or **Ctrl + click** it): selected images get a round **numbered badge** showing the order they come up in. In *Settings › Background*, set a *Wallpaper change interval*, turn on **Rotate only my selected images** and choose the **order** (*Random* or *Sequential*, which follows the badge numbers; the order is the order you picked them in). *Next now* changes the wallpaper right away and *Clear selection* empties the list. Without selected images (or with the switch off) the interval keeps picking a random wallpaper from the open folder. Deleting an image from the selector also removes it from the rotation. |
| 🖼️ **Automatic thumbnails** | The wallpaper selector builds the missing or outdated thumbnails of the folder it is showing by itself: when it opens, when you enter another folder, and a moment after a file is added or removed. It never leaves the folder you are in. Press **F5** in the selector to update them right away (there is no button for it any more; F5 works even with the automatic mode off). Turn it off in *Settings › Background › Update thumbnails automatically*. The ImageMagick fallback (used when GnomeDesktop is not installed) now also redoes thumbnails of images that changed and runs at most one job per CPU core. |
| 🔔 **Clear notification buttons** | Every button on a notification balloon has an icon **and** a label (✕ Close, ↗ Open, ⧉ Copy). Apps that send their click action with no label no longer get a blank button: it becomes **Open**. Copy shows **Copied!** for a moment. |
| 🐧 **Distro logos** | 27 single-color distro logos in the bar icon picker, and the shell detects your distro and uses its own logo instead of borrowing its parent's. |
| 🗂️ **File search and direct websites in the launcher** | Type `/` followed by a path (`/Documents`, `~/.config`) or a name (`/report`) and the launcher lists matching folders and files (folders are read directly, names are found with `fd` inside your home). `Enter` opens it with the default app, the **Show in folder** button reveals it in the file manager. Typing a site (`github.com`, `https://…`) puts **Open directly in browser** on top. Everything stays on your PC. Both can be switched off in *Settings › Services › Search*. Launcher actions (`/dark`, …) still work: they come first once you type a full action name. Needs `fd` (optional, for name search). |
| 🤖 **AI shortcuts in the launcher** | Type `claude <text>`, `gpt <text>` (or `chatgpt <text>`) to open the Claude / ChatGPT desktop app on a new conversation with the text already in its message box (the text travels in the app's deep link, `claude://` or `codex://` — ChatGPT desktop on Linux is the Codex app — and also stays in the clipboard; Claude shows its own warning for prompts that arrive through a link), or `ai <text>` to ask the sidebar AI chat. The keyword must be a whole word, so `airplane` still searches normally. Nothing is sent anywhere until you press `Enter`. Can be switched off in *Settings › Services › Search*. |
| 🎚️ **Audio mixer in the sidebar** | A card at the bottom of the sidebar (below the date row) with **Output** and **Input** rows: click one to open the list of devices and pick another. Works with both quick-toggle styles. When **Easy Effects** is installed the choice is applied there too (it keeps its own output/input device and only reads it at startup, so it is restarted for about a second; if it follows the default device nothing is touched). A third **Apps** row lists what is playing, one volume slider each. Switches in *Settings › Interface › Right Sidebar › Audio mixer*; the card can be moved like the other sidebar sections. Needs nothing beyond PipeWire; Easy Effects is optional. |
| 🔲 **Desktop selection rectangle** | Click and drag with the left button on the empty desktop to draw a selection rectangle in your theme colour, like on a Windows/KDE desktop. With desktop widgets locked it is only visual; with them unlocked it still selects widgets as before. Switch it off in *Settings › Background › Canvas › Selection rectangle when dragging on the desktop* (on by default). |
| 📋 **Clipboard history control** | *Settings › Services › Search*: **Save clipboard history** switches the recording on/off (nothing you copy is stored while it is off, and what you copy meanwhile is not saved when you switch it back on); **Clear history** erases everything after a second click. `/wipeclipboard` in the launcher now does the same. The shell starts the `wl-paste` watchers itself (`scripts/clipboard/watch.py`), so the two `wl-paste ... cliphist store` lines in Hyprland's `execs.lua` are no longer needed (they are stopped automatically if still there). |
| 🛠️ **Reliability fixes** | The *Keep system awake* toggle keeps working when a monitor disconnects/reconnects (before, the PC could still suspend while the toggle looked on). The icon theme you chose is kept across color changes and shell reloads. The shell no longer crashes on a reload or a color-scheme change. The *Game mode* toggle shows the right state at startup. |
| 📁 **Install-folder independent** | *About › Update Dots* works whatever the folder is called, so Void can live next to `end4-pC` and `ii`. |

Everything else (bar, widgets, wallpapers, Hyprland settings, presets…) comes from end4-pC and is kept in sync with it.

---

## 📸 Screenshots

<div align="center">


| 🌐 Offline Translator tab | 🔠 Screen Translator: text of a window | 🔠 Screen Translator: subtitle |
| ![Translator tab](screenshots/void/translator-tab.webp) | ![Screen Translator on a window](screenshots/void/screen-translator-ui.webp) | ![Screen Translator on a subtitle](screenshots/void/screen-translator-subtitle.webp) |
| ⌨️ Keybind cheat sheet (`Super + /`) |
|:---:|
| ![Keybind cheat sheet](screenshots/void/cheatsheet-keybinds.webp) |
| 🖥️ **System tab** — specs, usage, temperatures and drives |
| ![System tab](screenshots/void/cheatsheet-system.webp) |

| 🎵 HD cover, synced lyrics, player selector | 🌙 Night light menu |
|:---:|:---:|
| ![Left sidebar player](screenshots/void/sidebar-player.webp) | ![Night light menu](screenshots/void/night-light-menu.webp) |

| 🎵 Media players overlay | 🍅 Digital Pomodoro |
|:---:|:---:|
| ![Media players widget](screenshots/void/overlay-media-players.webp) | ![Digital Pomodoro](screenshots/void/pomodoro-digital.webp) |

| 🎮 Gamepad hint bar in the overlay (controller brand + button labels) |
|:---:|
| ![Gamepad hint bar](screenshots/void/overlay-gamepad-hints.webp) |

| 🎨 Theme color from the wallpaper: Auto | 🎨 …or one of its colors |
|:---:|:---:|
| ![Wallpaper color picker, Auto](screenshots/void/wallpaper-color-picker-auto.webp) | ![Wallpaper color picker, color chosen](screenshots/void/wallpaper-color-picker-chosen.webp) |

| 🔍 Search inside Settings | 🌐 Webapps: browser choice + isolated profiles |
|:---:|:---:|
| ![Settings search](screenshots/void/settings-search.webp) | ![Webapps settings](screenshots/void/settings-webapps.webp) |

</div>

### From end4-pC
<div align="center">

| 🎵 Lyrics | 🖼️ Online Wallpapers |
|:---:|:---:|
| ![Screenshot 1](screenshots/1.webp) | ![Screenshot 2](screenshots/2.webp) |
| 🪟 Desktop Widgets | 🔧 Hyprland Configs |
| ![Screenshot 5](screenshots/5.webp) | ![Screenshot 6](screenshots/6.webp) |
| ⚙️ Configurable Bar | ✨ And More |
| ![Screenshot 3](screenshots/3.webp) | ![Screenshot 4](screenshots/4.webp) |

<sub>Screenshots from upstream end4-pC.</sub>

</div>

---

## 🎨 Presets

Save your whole desktop look as a preset in **Settings → your profile (top of the sidebar) → Presets**, export it as a ZIP or import one. You can also browse the **[end4-pCpresets](https://github.com/pctrade/end4-pCpresets)** community gallery and press **Download** to try a preset or **Install** to keep it. Uploading presets to the gallery was removed from this fork.

---

## ⚡ Installation

> [!NOTE]
> This fork lives in its own folder (`~/.config/quickshell/Void`) and does **not** touch `ii` or `end4-pC`. It requires [illogical-impulse](https://github.com/end-4/dots-hyprland) to be installed, since it uses its Hyprland config, scripts and keyring entry.

```bash
cd ~/.config/quickshell/
git clone https://github.com/nergalzin/Void.git
killall qs 2>/dev/null; qs -c Void > /dev/null 2>&1 & disown
```

### 🔧 Set as your default shell

The illogical-impulse keybinds (launcher on `Super`, clipboard, emoji, etc.) talk to the shell named in `qsConfig`. If it doesn't match the running shell, they fall back to fuzzel. To use this fork for real, edit:

```bash
~/.config/hypr/hyprland/variables.lua
```

and set:

```lua
hl.env("qsConfig", "Void")
```

> [!TIP]
> After saving, restart Hyprland or run `hyprctl reload`. To go back, put the previous value (`ii` or `end4-pC`) back.

### ⚙️ Settings keybind

To open the settings panel, add this to your Hyprland config:

```lua
hl.bind("SUPER + escape", hl.dsp.global("quickshell:settingsToggle"), {description = "Toggle settings"})
```

> **Note:** Settings is an overlay panel, not a regular window, so `Super + Q` won't close it. Use the same keybind or press `Escape`.

### 🖥️ System info keybind (optional)

To open the cheat sheet straight on the **System** tab (hardware, usage, temperatures), add this to `~/.config/hypr/custom/keybinds.lua`:

```lua
hl.unbind("SUPER + SHIFT + T") -- free the old screen translator bind
hl.bind("SUPER + SHIFT + T", hl.dsp.global("quickshell:systemInfoToggle"), {description = "Utilities: System info and temperatures"})
```

### 🌀 Fans tab setup (CoolerControl) (optional)

1. Install and start CoolerControl: `sudo pacman -S coolercontrol` (or the AUR/your distro package), then `sudo systemctl enable --now coolercontrold`.
2. Open CoolerControl (app or `http://127.0.0.1:11987`), go to **Settings › Access Tokens** and create a token **with write access**.
3. Save the token in your keyring (paste it when asked; nothing is shown):

```bash
read -rsp "CoolerControl token: " t; printf %s "$t" | secret-tool store --label="CoolerControl (Void)" service void-coolercontrol; unset t
```

4. Open the cheat sheet (`Super + /`) and go to the **Fans** tab (`Ctrl + Tab`).

Optional keybind in `~/.config/hypr/custom/keybinds.lua`:

```lua
hl.bind("SUPER + SHIFT + F", hl.dsp.global("quickshell:fanCurvesToggle"), {description = "Utilities: GPU fan curves"})
```

To remove the access: delete the token in CoolerControl and run `secret-tool clear service void-coolercontrol`.

### 🔐 Login screen (SDDM) (optional)

Requires SDDM with the `corners` theme installed (`paru -S sddm-theme-corners-git`) and selected (`Current=corners` in `/etc/sddm.conf` or `/etc/sddm.conf.d/`).

**Install** (once; asks for your password):

```bash
bash ~/.config/quickshell/Void/scripts/sddm/install.sh
```

This copies a small helper to `/usr/local/bin/sddm-corners-apply` (owned by root) and adds a sudoers rule that lets your user run **only that file** without a password. The helper accepts only known theme keys, `#rrggbb` colors and a PNG/JPG/WEBP image from your home folder; it copies the image into the theme's `backgrounds/` folder and rewrites `theme.conf` (the original is saved once as `theme.conf.orig`).

**Use:** open *Settings › Login screen*, choose the image and options, press **Apply to SDDM**. Log out to see the result (the lock screen is not affected). Live/video wallpapers cannot be used; pick a still image.

**Update:** *Update Dots* / `git pull` updates the page and scripts. If `scripts/sddm/sddm-corners-apply` changed (it did when fonts, sizes and per-element colors were added), run `install.sh` again, otherwise *Apply* is rejected by the old helper.

**Uninstall:**

```bash
bash ~/.config/quickshell/Void/scripts/sddm/uninstall.sh
```

This removes the helper and the sudoers rule. To also restore the original look: `sudo cp /usr/share/sddm/themes/corners/theme.conf.orig /usr/share/sddm/themes/corners/theme.conf`.

### 🌐 Offline translator (optional)

Powers the left-sidebar **Translator** tab and the **Screen Translator**. Everything runs on your PC: while translating, the script blocks every network socket, so nothing you type or capture can leave the computer.

**Install** (once, no `sudo`, nothing is installed system-wide):

1. Turn it on in *Settings › Interface › Left Sidebar* (**Offline Translator tab** and, for the screenshot tool, **Screen Translator (offline)**).
2. Open the **Translator** tab and press **Install (Brazilian Portuguese)**, or run it yourself:

```bash
bash ~/.config/quickshell/Void/scripts/translate/setup.sh pb        # Brazilian Portuguese (code pb) + English
bash ~/.config/quickshell/Void/scripts/translate/setup.sh pb fr de  # more languages
```

It creates a private Python environment in `~/.local/share/void/translate` (about 150 MB: `ctranslate2`, `sentencepiece`, `langdetect`, `numpy`, `pillow`) and downloads the [Argos Translate](https://github.com/argosopentech/argos-translate) packs once (about 80 MB per direction). `pt` is European Portuguese, `pb` is Brazilian. Spanish to English uses an old package format that is not supported yet.

**Screen Translator:** needs `tesseract` and the data of the languages you read, e.g. `sudo pacman -S tesseract tesseract-data-por tesseract-data-eng`. Press `Super + Shift + S`, choose **Translate text**, select the region. It reads clean text (sites, windows, documents) well; subtitles over video are hit and miss. Pause the video first. To bind it to a key, add this to your Hyprland keybinds (this fork's author uses `Super + Shift + Y`):

```lua
hl.bind("SUPER + SHIFT + Y", hl.dsp.global("quickshell:regionTranslate"), { description = "Utilities: Translate text on screen (offline)" })
```

**Update:** *Update Void* / `git pull` updates the scripts. To add or refresh a language, run `setup.sh <code>` again.

**Uninstall:**

```bash
rm -rf ~/.local/share/void/translate
```

Then remove the keybind line (if you added one) and turn the two options off in *Settings › Interface*.

### 🔄 Updating

*Settings › About › Update Dots* re-downloads this repository into the folder the shell is running from and restarts it. Or manually:

```bash
cd ~/.config/quickshell/Void && git pull
```

### 🗑️ Uninstalling

1. If you made this fork your default shell, put the previous `qsConfig` value (`ii` or `end4-pC`) back in `~/.config/hypr/hyprland/variables.lua` and run `hyprctl reload`.
2. If you installed the login-screen helper, remove it **before** deleting the folder: `bash ~/.config/quickshell/Void/scripts/sddm/uninstall.sh`.
3. If you removed the two `wl-paste ... --watch ... cliphist store` lines from Hyprland's `execs.lua` (the fork records the clipboard history itself), put them back, or the clipboard history stops being recorded.
4. If you installed the offline translator, delete its data: `rm -rf ~/.local/share/void/translate` (and remove the Screen Translator keybind line you added, if any).
5. Stop the shell and delete the folder:

```bash
killall qs; rm -rf ~/.config/quickshell/Void
```

6. Start the shell you want to use again: `qs -c ii > /dev/null 2>&1 & disown` (or `end4-pC`).

Your settings live in `~/.config/illogical-impulse/config.json`, which `ii` and `end4-pC` share, so leave it where it is.

---

## ❓ FAQ

### How do I see my keybinds?

Press `Super + /`. Type in the filter at the bottom to narrow them down (by description, category or key). `Esc` clears the filter, then closes.

### How do I find a setting?

Open Settings and click **Search** in the sidebar (or press `Ctrl + F`), type a keyword (`blur`, `wallpaper`, `font`…) and press `Enter`. You can also type the keyword in the launcher (`Super`).

### How do I use the AI chat?

Install [Ollama](https://ollama.com), pull a model (e.g. `ollama pull llama3.2`), open the left sidebar and click the model name at the top (or type `/refresh`, then `/model`) to choose one. Other local OpenAI-compatible servers can be added in `ai.extraModels` in `~/.config/illogical-impulse/config.json` (endpoints that aren't on `localhost` are ignored).

### Why is my SATA SSD/HDD temperature missing in the System tab?

NVMe drives report their temperature out of the box. SATA drives need the `drivetemp` kernel module: run `sudo modprobe drivetemp`, and to load it on every boot, `echo drivetemp | sudo tee /etc/modules-load.d/drivetemp.conf`.

---

## 🙏 Credits

- **[@end-4](https://github.com/end-4)**: creator of [dots-hyprland](https://github.com/end-4/dots-hyprland) / illogical-impulse 🫡
- **[@pctrade](https://github.com/pctrade)**: creator and maintainer of [end4-pC](https://github.com/pctrade/end4-pC), which this fork is based on
- **[@gh0stzk](https://github.com/gh0stzk)**: weather API integration
- **[@simeulinuxkaliaiwr](https://github.com/simeulinuxkaliaiwr)**: shader transitions

---

<div align="center">

Licensed under the [GPL-3.0](LICENSE), like the projects it's based on.

</div>
