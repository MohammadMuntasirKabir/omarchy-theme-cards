# Theme Cards

An [Omarchy](https://omarchy.org/) shell plugin that turns theme and wallpaper selection into a single, visual gesture. Every card is a **theme + wallpaper pair**, so all backgrounds of all themes are reachable from one place.

![Theme Cards — wallpaper preview and card fan](preview.png)

## Screenshots

| Full-screen wallpaper preview | Tiled GUI preview (press `G`) |
| --- | --- |
| ![Wallpaper and card fan](screenshots/wallpaper.png) | ![Tiled GUI preview](screenshots/gui.png) |

![Themed GUI preview](screenshots/themed.png)

## Features

- **One card per theme/wallpaper pair** — all backgrounds of every installed theme are selectable, not just each theme's first wallpaper.
- **Hand-of-cards carousel** — skewed, fanned cards along the bottom of the screen; the selected card is upright and accented.
- **Live full-screen preview** — the selected wallpaper fills the desktop behind the cards and cross-fades as you browse.
- **Tiled GUI preview** — press `G` to overlay four themed mock windows: terminal, Neovim, file manager and browser. Press `G` again to hide them so the wallpaper is unobstructed. The windows are painted from the selected theme's real `colors.toml`.
- **Exact background application** — applying a card sets that precise wallpaper and remembers it for the theme, so later theme switches restore your choice instead of cycling.
- **Smooth transitions** — fanned-card motion, wallpaper cross-fade, staggered GUI-panel reveal, and animated color changes. All durations respect `omarchy toggle animations`.
- **Fast and quiet** — decoded wallpapers and card rows are released when the overlay closes; no timers or animations run while it is hidden.
- **Tolerant of new content** — theme names with spaces or unicode, spaced filenames, video wallpapers, duplicate previews, and malformed colour files are handled without breaking the picker.

## Requirements

- Omarchy Quattro (developed and tested on 4.5.0) with the Quickshell-based shell.
- Stock shell commands: `omarchy-theme-switcher`, `omarchy-theme-set`, `omarchy-theme-bg-set`, `omarchy-menu-images`.
- `bash`, `find`, `sort`, `cat`, `readlink`, `mkdir` (coreutils/findutils — all present on Omarchy).
- No network access, no `sudo`, and no packages beyond a stock Omarchy install.

## Installation

From the marketplace (once listed):

```bash
omarchy plugin add https://github.com/MohammadMuntasirKabir/omarchy-theme-cards.git --enable
```

Or manually:

```bash
git clone https://github.com/MohammadMuntasirKabir/omarchy-theme-cards.git \
  ~/.config/omarchy/plugins/rownak.theme-cards
```

Then add the plugin id to the `plugins` array in `~/.config/omarchy/shell.json`:

```json
{
  "id": "rownak.theme-cards"
}
```

Save the file — the shell hot-reloads it.

### Keybinding

The plugin does not change your keybindings for you. Add this to `~/.config/hypr/bindings.lua`, then run `hyprctl reload`:

```lua
-- Omarchy binds SUPER + T to toggle floating/tiling by default; replace it.
hl.unbind("SUPER + T")
o.bind("SUPER + T", "Theme cards", "omarchy-shell shell toggle rownak.theme-cards")
```

Pick any other key you prefer by changing the binding.

## Usage

Open with `Super + T` (or your chosen shortcut).

| Key | Action |
| --- | --- |
| `←` / `→`, `Tab` | Browse cards |
| `Enter` or click the selected card | Apply theme + exact wallpaper |
| `G` | Show / hide the tiled GUI preview |
| Type letters | Filter themes or background names |
| `Backspace` | Edit the filter |
| `Esc` or click outside | Close |

Use `Shift + G` to type a capital G into the filter if needed.

## How it works

`list-cards.sh` asks Omarchy's own theme switcher for its theme list, then enumerates every background in each theme (user backgrounds first, then user themes, then stock themes), de-duplicating shared names. `theme-colors.sh` reads the selected theme's `colors.toml` only while the GUI preview is visible. Applying a card uses `omarchy-theme-set` when the theme changes, followed by `omarchy-theme-bg-set` to pin the exact wallpaper, and records that choice in `~/.local/state/omarchy/theme-backgrounds/<theme>`.

The plugin runs unsandboxed inside the Omarchy shell like any other shell plugin. It reads local theme files and state, writes only the per-theme background preference, and executes only stock Omarchy commands with validated arguments. It makes no network requests.

## Performance

Measured on the author's machine with Quickshell PID sampling:

| State | CPU over 5 s | RSS |
| --- | --- | --- |
| Plugin loaded, closed | ~1 tick (~0%) | baseline |
| Open, GUI preview hidden | ~2 ticks | +~14 MB |
| Open, GUI preview shown | ~15 ticks (~3% of one core) | +~20 MB |
| Closed again | 0 ticks | returns to baseline |

No growth across repeated open/close cycles.

## Compatibility and testing

After installing new themes or backgrounds, run:

```bash
~/.config/omarchy/plugins/rownak.theme-cards/test-compat.sh
```

It validates every card generated from your installed themes (safe names, existing files, no duplicates, well-formed colours), then runs the same helpers against an isolated temporary HOME containing theme names with spaces, spaced and video filenames, duplicate preview formats, and a deliberately broken `colors.toml`. It exits non-zero if any structural problem appears. It does not modify your real theme configuration.

## Removal

```bash
omarchy plugin remove rownak.theme-cards
```

Then remove the `SUPER + T` lines you added from `~/.config/hypr/bindings.lua` and reload Hyprland. If you installed manually, also remove the `{ "id": "rownak.theme-cards" }` entry from `~/.config/omarchy/shell.json`.

## License

[MIT](LICENSE) © 2026 Mohammad Muntasir Kabir.
