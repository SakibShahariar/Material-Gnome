<h1 align="center"> Material-Gnome (Dotfiles) </h1>

<p align="center">
  <a href="https://github.com/SakibShahariar/Material-Gnome/stargazers">
    <img src="https://img.shields.io/github/stars/SakibShahariar/Material-Gnome?style=for-the-badge&logo=starship&color=4285F4&logoColor=white&labelColor=1F1F1F">
  </a>
  <a href="https://github.com/SakibShahariar/Material-Gnome/issues">
    <img src="https://img.shields.io/github/issues/SakibShahariar/Material-Gnome?style=for-the-badge&logo=gitbook&color=AA66CC&logoColor=white&labelColor=1F1F1F">
  </a>
  <a href="https://github.com/SakibShahariar/Material-Gnome/graphs/contributors">
    <img src="https://img.shields.io/github/contributors/SakibShahariar/Material-Gnome?style=for-the-badge&logo=github&color=00BFA5&logoColor=white&labelColor=1F1F1F">
  </a>
</p>

A full Matugen-powered, wallpaper-driven theming pipeline for GNOME — generates a consistent Material color palette from your wallpaper and pushes it across the desktop, terminal apps, media players, Qt apps, the file manager, and the browser.

This repo is built on top of the [Material-Gnome theme](https://github.com/SakibShahariar/material-gnome-theme) (GTK3/GTK4/Shell theme) — **that theme is a required dependency**, not optional.

## 📑 Contents

[Screenshots](#screenshots) · [What it does](#what-it-does) · [Repository Structure](#repository-structure) · [Requirements](#requirements) · [Installation](#installation) · [Flatpak Application Support](#flatpak-application-support) · [Usage](#usage) · [Scripts Reference](#scripts-reference) · [Configuration](#configuration) · [License](#license) · [Star History](#star-history)

---

## 📸 Screenshots

### 🔲 Without Blur
![Material-Gnome](https://github.com/user-attachments/assets/2033fb23-3fcc-4a13-94a2-32127f342c13)

### 🌀 With Blur
![Material-Gnome-blur](https://github.com/user-attachments/assets/d19b7e54-d1ad-48a0-8d92-b30d977187c1)

### 🌀 Wallpicker
https://github.com/user-attachments/assets/6cff0cf5-478b-481b-842e-4e49608963d0

---

## ✨ What it does

Run one script, pick a wallpaper, and the whole system re-themes itself:

- Sets the wallpaper for the current light/dark mode
- Generates a Material color palette from the wallpaper via [`matugen`](https://github.com/InioX/matugen)
- Applies the palette to GTK3/GTK4/GNOME Shell (via Material-Gnome)
- Recolors folder icons to match
- Pushes the palette into GNOME Shell extensions (O-Tiling hint color, lockscreen clock, eye pointer trail)
- Syncs the palette into Dark Reader (browser extension) and Zen Browser
- Themes terminal/CLI tools, media players, and Qt apps to match

---

## 📂 Repository Structure

```text
Material-Gnome/
├── matugen/            # Matugen config, color templates, and premade theme JSONs
├── Scripts/             # Orchestration scripts (matugen.fish is the main entry point)
├── gtk-3.0/             # GTK3 theme files (from material-gnome-theme)
├── gtk-4.0/             # GTK4/Libadwaita theme files (from material-gnome-theme)
├── colors/              # Generated CSS color files for GNOME extensions
├── colors.json          # Generated raw color palette
├── kitty/                # Kitty terminal theme
├── btop/                 # btop theme
├── cava/                 # cava (audio visualizer) theme + shaders
├── mpv/                  # mpv media player theme/config
├── qt5ct/ qt6ct/         # Qt app theming
├── Kvantum/              # Kvantum Qt theme engine config
├── yazi/                 # yazi file manager theme + plugins
├── micro/                # micro text editor theme
├── fish/                  # fish shell config
├── fastfetch/             # fastfetch system info config
├── kew/                   # kew terminal music player theme
├── starship.toml          # Starship prompt config
├── clock-rs/               # clock-rs config
└── zen.css                  # Zen Browser theme
```

---

## ✅ Requirements

> ⚠️ **Tested only on Fedora.** Other distros may need adjustments (package names, paths, etc.) — not yet verified.

### CLI dependencies
- [`matugen`](https://github.com/InioX/matugen) — palette generation
- [`gum`](https://github.com/charmbracelet/gum) — terminal UI prompts used by the script
- `jq` — JSON parsing
- `sqlite3` — used by `apply-theme.fish` to sync colors into Dark Reader's local storage
- `python3` — wallpaper picker (needs GTK4/Adw + Pillow) and color normalization scripts
- `fish` shell — scripts are written in fish
- `ripgrep` (`rg`) — used by `grad_icon.sh` to recolor Material-Grad icons (optional)

### GNOME Shell Extensions
- [**O-Tiling**](https://github.com/oliwebd/o-tiling)
- [**Space Bar**](https://extensions.gnome.org/extension/5090/space-bar/)
- [**Vitals**](https://extensions.gnome.org/extension/1460/vitals/)
- [**Search Light**](https://extensions.gnome.org/extension/5489/search-light/)
- [**Logo Menu**](https://extensions.gnome.org/extension/4451/logo-menu/)

> The script also writes accent colors to O-Tiling, Clock on Lockscreen, and Eye Extended when those extensions are present — they are optional and not part of the current core rice.

### Theme dependency
- [Material-Gnome theme](https://github.com/SakibShahariar/material-gnome-theme) — required, provides the base GTK3/GTK4/Shell stylesheets this pipeline themes.
- Optional, for the icon recolor steps in `matugen.fish`: the **Material-Solo** icon theme (folder recolor), **Material-Grad** plus the materialicious project (duotone app/folder recolor, expects it at `~/Projects/materialicious` or `$MATERICIOUS_PROJECT`), and a **Bibata** cursor theme (cursor recolor). Without them those steps are skipped silently.

---

## 🚀 Installation

This repo is managed with [GNU Stow](https://www.gnu.org/software/stow/).

```bash
git clone https://github.com/SakibShahariar/Material-Gnome.git ~/.dotfiles
cd ~/.dotfiles
stow .
```

This symlinks each top-level folder into your `~/.config` (and home directory, for things like `fish`) following Stow's standard layout.

Make sure you've also installed the [Material-Gnome theme](https://github.com/SakibShahariar/material-gnome-theme) separately first, since this repo depends on it.

---

## 📦 Flatpak Application Support

Flatpak applications run in isolated sandboxes and cannot access your local theme/config directories by default. To make them follow your theme, run:

1. **Grant filesystem permission:**
```bash
flatpak override --user --filesystem=$HOME/.themes:ro
```

2. **Force the theme environment variable:**
```bash
flatpak override --user --env=GTK_THEME=Material-Gnome
```

---

## 🎨 Usage

There are two independent things you can change: the **color theme** and the **top bar layout**. Mix and match either.

### Color theme

Two ways to set the palette — pick one:

**Generate from a wallpaper:**

```bash
fish ~/Scripts/matugen.fish
```

You'll be prompted to:
1. **Pick Wallpaper** — browse wallpapers from your configured wallpaper directory
2. **Random Wallpaper** — let it choose one for you

From there, it automatically:
- Sets the wallpaper (light and dark backgrounds)
- Generates the palette with Matugen
- Applies folder icon colors
- Pushes the new colors into GNOME Shell, your required extensions, terminal apps, Qt apps, and the browser

**Or apply a premade theme:**

```bash
python3 ~/Scripts/theme-switcher.py
```

Lets you pick from the premade palettes in `matugen/themes/` (via `theme-wallpicker.py`), then calls `apply-theme.fish` internally to apply the chosen theme across the system.

### Top bar layout

Independent of the color theme — switch the GNOME Shell top bar style:

```bash
bash ~/Scripts/gnome-layout-switcher.sh
```

---

## 📜 Scripts Reference

| Script | Purpose |
|---|---|
| `matugen.fish` | Main entry point — wallpaper-based theme generation |
| `try-schemes.fish` | Tries every matugen scheme on a wallpaper one by one and saves the kept scheme to `wallpaper_schemes.json` |
| `theme-switcher.py` | Main entry point — applies a premade theme |
| `gnome-layout-switcher.sh` | Switches the GNOME Shell top bar layout |
| `apply-theme.fish` | Called internally by `theme-switcher.py` to apply the selected theme |
| `theme-wallpicker.py` | Picker UI for choosing a premade theme |
| `wallpicker.py` | Picker UI for choosing a wallpaper |
| `folder_icon.sh` | Recolors folder icons from the palette using color-distance matching |
| `grad_icon.sh` | Recolors Material-Grad duotone icons from the palette |
| `cursor_matugen.sh` | Recolors Bibata cursors from the palette (uses `color_match.py` + `themes.json`) |
| `gtk-themes-reload.sh` | Forces a GTK theme reload without logging out (flips the color scheme) |
| `choose-accent.sh` | Sets a custom accent color (`#rrggbb`) across configs — no dependencies |
| `color_picker.py` | Libadwaita "dual color picker" — visually pick colors from a palette |
| `avg-colors.py` | Computes the palette's average color and rewrites it into GTK/terminal theme files |
| `darkmode-listener.sh` | Watches for external dark/light toggles (Quick Settings) |
| `yazi-theme.py` | Renders `yazi`'s `theme.toml` from the generated palette + template |
| `gnome_logout.py` | Simple logout menu |
| `update-boost.js` | Syncs the generated theme into Zen Browser (called by `matugen.fish`) |
| `matugen_pick.fish` | Reserved for future use |
| `update.fish` | Auto-update helper for Fedora — superseded by [topgrade](https://github.com/topgrade-rs/topgrade), which is recommended instead |

---

## ⚙️ Configuration

- **Wallpaper directory:** set at the top of `Scripts/matugen.fish` (`$wallpaper_dir`)
- **Matugen scheme:** unmapped wallpapers use `scheme-smart`. To override per wallpaper, add an entry to `~/.config/matugen/wallpaper_schemes.json` mapping the wallpaper path relative to `$wallpaper_dir` to a scheme (e.g. `scheme-content`, `scheme-vibrant`, `scheme-expressive`); unknown scheme names are ignored with a warning. The `MATUGEN_SCHEME` environment variable overrides the map for a single run (used by `try-schemes.fish` to preview schemes)
- **Premade themes:** browse `matugen/themes/` for a large set of ready-made palettes you can apply without generating from a wallpaper

---

## 📜 License

This project is licensed under the **GPL-3.0 License** — see the [LICENSE](LICENSE) file for details.

This repo also bundles a few third-party components under their own licenses — see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for details.

## ⭐ Star History

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=SakibShahariar/Material-Gnome&type=Date&theme=dark">
  <img src="https://api.star-history.com/svg?repos=SakibShahariar/Material-Gnome&type=Date&theme=light" alt="Star History Chart">
</picture>

</div>

Full interactive chart: [star-history.com](https://star-history.com/#SakibShahariar/Material-Gnome)
