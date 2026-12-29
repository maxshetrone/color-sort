# Color Sort

A water-sort puzzle game built with Godot 4.8. Pour colored liquids between bottles until every bottle holds a single color. Includes a handcrafted campaign, a random level generator, a level editor with shareable `CS1:` level codes, daily challenges and stats, themes, accessibility options (color-blind shapes, hidden colors) and keyboard/gamepad navigation.

## Run locally (editor)

Open `project.godot` in Godot 4.8 and press F5, or from a terminal:

```
godot --path .
```

## Export for the Web

The **Web** export preset is already configured in `export_presets.cfg` (single-threaded build, so it runs on plain GitHub Pages with no special headers).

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

A workflow is included at `.github/workflows/deploy-web.yml`. It downloads Godot 4.8 + export templates, exports the Web preset, and publishes `build/web` to GitHub Pages on every push to `main`.

1. Push this folder as a GitHub repository (root = the folder containing `project.godot`).
2. In the repo: **Settings → Pages → Source: GitHub Actions**.
3. Push to `main` (or run the workflow manually). The game will be at `https://<username>.github.io/<repo>/`.

Alternative without CI: copy `build/web` to `docs/` and set **Settings → Pages → Deploy from a branch → main /docs**.

## Play on iPad

Open the deployed URL in Safari, tap **Share → Add to Home Screen**, and launch from the home screen for a fullscreen experience. Audio starts after the first tap (browser autoplay rules).

## Tests

```
godot --headless --path . --script res://tests/test_core.gd
godot --headless --path . res://tests/ui_test.tscn
godot --headless --path . res://tests/nav_test.tscn
```
