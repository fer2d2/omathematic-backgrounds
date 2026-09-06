# omathematic-backgrounds: ready for the Omarchy plugin marketplace

## 1. Goal

Anyone on Omarchy 4.x installs the animated mathematical wallpaper with

```
omarchy plugin add https://github.com/fer2d2/omathematic-backgrounds.git --enable
```

then presses **Set up omathematic-backgrounds** in the bar panel, and later
removes it with the panel's **Uninstall** button followed by
`omarchy plugin remove`. The repository passes `omarchy plugin validate .`
and meets every listing requirement of the omacom/omarchy-plugin-marketplace
submission checklist.

Until now the wallpaper was two private plugins in `~/.config/omarchy/plugins`
(`fernando.omathematic-backgrounds`, the service, and
`fernando.omathematic-control`, the bar widget), wired to this machine by
hand: two symlinks in `~/.local/bin`, a symlink in
`~/.config/omarchy/hooks/theme-set.d/`, `omarchy.background` disabled in
`shell.json`, and `cava` already installed.

## 2. One plugin, two kinds

The marketplace lists one plugin per repository, with `manifest.json` at the
root. So the two plugins become one:

```json
{
  "schemaVersion": 1,
  "id": "io.github.fer2d2.omathematic-backgrounds",
  "name": "omathematic-backgrounds",
  "version": "4.0.0",
  "author": "Fernando Moro",
  "license": "MIT",
  "homepage": "https://github.com/fer2d2/omathematic-backgrounds",
  "description": "An animated mathematical wallpaper that listens to what you play",
  "kinds": ["service", "bar-widget"],
  "entryPoints": { "service": "Background.qml", "barWidget": "Panel.qml" },
  "barWidget": {
    "displayName": "omathematic-backgrounds",
    "description": "Pick the wallpaper's figure and tune it: motif, formula, sound, colour",
    "category": "Appearance",
    "defaultSection": "right",
    "allowMultiple": false
  },
  "omarchy": { "clonedFrom": "omarchy.background" }
}
```

Both the shell and the marketplace validator accept a manifest with several
kinds, each with its own entry point. How the shell treats it, verified in
`PluginRegistry.qml` and `shell.qml`:

- `omarchy plugin add --enable` puts the widget in the bar layout. A
  third-party plugin counts as enabled when it has an entry anywhere in
  `shell.json`, so `_syncServices` loads `Background.qml` from the same
  manifest. No `plugins` entry is needed.
- `omarchy.clonedFrom` is the mechanism `omarchy plugin clone` uses. Because
  the plugin has a non-widget kind, enabling it adds `omarchy.background` to
  `disabledPlugins` and disabling it (or `omarchy plugin remove`, which
  disables first) restores it. IPC calls to the `background` target are
  routed to this plugin while it is enabled, which is what makes
  `omarchy-theme-bg-set` and the theme crossfade keep working.

Consequences inside the repository:

- `Panel.qml` sits at the root beside `Background.qml` and imports
  `settings.js` from its own directory; the cross-directory import is gone.
- The panel's wording file, formerly `Settings.js`, is `catalogue.js`, so it
  no longer differs from `settings.js` by one letter of case.
- `moduleName` and `ipcTarget` of the panel are the new id.
- The bar tooltip reads `omathematic-backgrounds`, or
  `omathematic-backgrounds — paused`.

## 3. What has to be set up on a machine, and by whom

`omarchy plugin add` gives the shell the service and the widget, and nothing
else. The rest is done by `install.sh`, which the panel launches in a floating
terminal, exactly as omacaster does, and which can also be run by hand:

| Piece | Why | Done by |
|---|---|---|
| `cava` package | the spectrum that drives the figure; not in Omarchy's base set | `omarchy-pkg-add cava`: one `sudo`, skipped when already present |
| `~/.local/bin/omathematic`, `~/.local/bin/omathematic-render` | the CLI and the still renderer on `PATH`; the theme hook calls the latter | symlinks into the checkout, so an update is live at once |
| `~/.config/omarchy/hooks/theme-set.d/10-omathematic-backgrounds` | re-render the still and keep the wallpaper selected when the theme changes | symlink into the checkout |
| `~/.config/omarchy/backgrounds/<theme>/omathematic.png` for every theme | the picker only offers files that exist; also the crossfade target | `omathematic-render --all` |
| the wallpaper selected | otherwise nothing changes on screen after installing | `omarchy-theme-bg-set` on the current theme's still |

Everything is written under `$HOME`, the package aside. The settings file
`~/.config/omarchy/omathematic-backgrounds.json` is written only when a
setting is changed from the panel or the CLI.

`install.sh` refuses to run as root, is idempotent, and works from any
checkout: the symlinks point at the directory it runs from. When that is not
the plugin directory it says so and prints the `omarchy plugin add file://…`
command, as omacaster's does.

`uninstall.sh` is the reverse, in an order that never leaves the desktop
without a wallpaper: first `omarchy-theme-bg-set` on the first
non-`omathematic` image of the current theme (falling back to the theme's
default background directory), then the stills, the hook and the symlinks.
It leaves the settings file, and ends by printing
`omarchy plugin remove io.github.fer2d2.omathematic-backgrounds`, which is
what restores `omarchy.background`.

## 4. The panel's set-up state

`omathematic status --json` is a new CLI command reporting each piece of
section 3: `cava`, `launcher`, `renderer`, `hook`, `still` (for the current
theme) and `selected`, plus `ready` (all present) and `plugin_dir`. The panel
runs it when opened and every ten seconds while open, the way omacaster's
polls, and:

- **Not set up** (`ready` false): the usual controls are hidden. The panel
  says what is missing in one sentence per piece, that setting up opens a
  terminal and asks for sudo once if `cava` is missing, and shows
  **Set up omathematic-backgrounds**. The bar tooltip says
  `omathematic-backgrounds — not set up`.
- **Set up**: the controls as today, and an **Uninstall** button at the
  bottom that launches `uninstall.sh` the same way.

The button is disabled from the click until the panel is closed and reopened
or `ready` changes, because the launcher detaches before the script finishes.

## 5. CLI path resolution

Both commands in `bin/` locate the checkout from their own real path
(`os.path.realpath(__file__)`), never from a hard-coded plugin id, so they
work from the plugin directory, from a development clone, and through the
symlinks in `~/.local/bin`.

The still renderer no longer writes its temporary QML into the checkout's
`render/` directory: the shell watches the plugin directory and reloads the
plugin for every file that appears there. The template's relative imports
become absolute `file://` URLs substituted at render time, and the temporary
file goes to `$XDG_RUNTIME_DIR` (or the system temp dir).

## 6. Repository layout

```
manifest.json  Background.qml  Panel.qml  catalogue.js
settings.js  palette.js  modal.js
Field.qml  LineField.qml  Tunnel.qml  FigureDriver.qml
SpectrumSource.qml  CavaReader.qml  ThemePalette.qml  WaveSettings.qml
*.frag  *.frag.qsb
render/Still.qml.in
bin/omathematic  bin/omathematic-render
hooks/10-omathematic-backgrounds
install.sh  uninstall.sh
tests/test_cli.py
README.md  LICENSE  preview.png
docs/screenshots/{bar,panel,not-set-up}.png
docs/next.md  docs/superpowers/{specs,plans}/
```

`tests/test_cli.py` runs the CLI under a temporary `HOME` and checks the
`status --json` shape, that `set` holds a number to the renderer's limit and
refuses a wrong type, and that the
renderer resolves the checkout from a symlinked path. `install.sh` runs the
tests first, as omacaster's does.

## 7. README

One document, in English, with: what it is and what it looks like
(screenshots); the three motifs and their formulas; requirements and what
comes from where (`cava` from the official repositories; Python, `jq`, the Qt
`qml` runtime are already there); install, what the installer touches,
update, developing on it; the panel; settings and the CLI; sound; cost;
themes; uninstall; license and dependencies. The mathematics and the cost
notes from the previous README are kept, shortened where they repeat.

## 8. Marketplace requirements, and how each is met

| Requirement | How |
|---|---|
| `manifest.json` at the root, one plugin | the root is the plugin |
| unique lowercase id outside `omarchy.*` | `io.github.fer2d2.omathematic-backgrounds`, not in the registry nor retired |
| root README with install and removal | sections Install and Uninstall |
| root license, dependencies documented | `LICENSE` (MIT), section License and dependencies |
| no user config overwritten without consent | only its own settings file; the wallpaper selection and `omarchy.background` swap happen through the install button and `omarchy plugin` commands |
| optional `preview.png` | a rendered frame of the wallpaper |
| security baseline | expected `review-required`: `privilege` (sudo through `omarchy-pkg-add`), `package-manager`, `installer`. No finding: no download-to-shell, no sudoers, no `/tmp` PID |

Listing metadata: category Appearance, tags quickshell, bar, media.

## 9. This machine

After the repository is pushed: `omarchy plugin add file://~/Work/omathematic-backgrounds --enable`,
then `install.sh` from the panel; remove the two `fernando.*` plugins and
their lines in the plugins repo's `.gitignore`; delete the old symlinks and
hook link (the installer replaces them); switch the installed checkout's
origin to GitHub so `omarchy plugin update` works.
