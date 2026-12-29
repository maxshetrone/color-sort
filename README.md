# Color Sort

A water-sort puzzle game built with Godot 4.8. Pour colored liquids between bottles until every bottle holds a single color.

**Play in the browser:** <https://maxshetrone.github.io/color-sort/>

Features: endless campaign, random puzzle generator with optional challenge modifiers (no undo / no hints / no power-up), daily challenge plus a Daily Archive of past dailies, Time Attack with saved best times per difficulty, level editor with shareable `CS1:` level codes, stats, unlockable themes, undo/redo history scrubber, accessibility options (color-blind shapes, hidden colors), and keyboard/gamepad navigation. Installs as a home-screen app (PWA) and runs offline after the first visit.

## Project layout

- `scripts/core/` — puzzle rules, solver, generator, level codec, campaign
- `scripts/game/` — gameplay (bottles, pouring, board layout, effects)
- `scripts/editor/` — level editor
- `scripts/ui/` — menus and screens
- `scripts/autoload/` — `App` (state, save data) and `Sfx` (sound + music)
- `scenes/`, `shaders/`, `tests/` — scenes, background shader, headless test suites

## Run locally

Open `project.godot` in Godot 4.8 and press F5, or from a terminal:

```
godot --path .
```

## Export for the Web

The **Web** export preset is already configured in `export_presets.cfg` (single-threaded build, so it runs on plain GitHub Pages with no special headers). It also enables the PWA export (web manifest, service worker for offline play, and the icons under `icons/` — regenerate those with `godot --headless --path . --script res://tests/make_pwa_icons.gd` if `icon.svg` changes).

1. In the Godot editor: **Project → Export…**
2. Select the **Web** preset and click **Export Project**, targeting `build/web/index.html`.
3. Test the result locally:

```
python -m http.server 8000 --directory build/web
```

then open <http://localhost:8000>.

Export templates: the Steam build of Godot ships them already; on other installs use **Editor → Manage Export Templates → Download** once.

You can also export headless:

```
godot --headless --path . --export-release "Web" build/web/index.html
```

## Deploy to GitHub Pages

The workflow at `.github/workflows/deploy-web.yml` exports the Web build and publishes it to GitHub Pages on every push to `main`.

**One-time setup:** in the repo, open **Settings → Pages → Source** and select **GitHub Actions**. You can then trigger a deploy from the **Actions** tab (or just push to `main`).

The game is served at <https://maxshetrone.github.io/color-sort/>.

## Play on iPad

Open <https://maxshetrone.github.io/color-sort/> in Safari and tap **Share → Add to Home Screen**. The game is an installable PWA: launched from the home screen it runs fullscreen in standalone mode with the Color Sort icon, starts instantly after the first run (the whole build is cached by a service worker), and keeps working offline. Audio starts after the first tap (browser autoplay rules).

If you added the home-screen shortcut before the PWA update, remove it and add it again to pick up the new app icon and standalone launch.

## Tests

```
godot --headless --path . --script res://tests/test_core.gd
godot --headless --path . res://tests/ui_test.tscn
godot --headless --path . res://tests/nav_test.tscn
```
