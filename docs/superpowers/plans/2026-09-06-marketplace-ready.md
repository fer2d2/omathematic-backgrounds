# Plan: omathematic-backgrounds, marketplace-ready

Spec: `docs/superpowers/specs/2026-09-06-marketplace-ready.md`. Each step
ends in a commit; the import of the two private plugins is the first one.

1. **Import.** The two plugins' files at their last commit, control's
   `Panel.qml` and wording file moved to the root, `NEXT.md` to
   `docs/next.md`. New `manifest.json` (spec §2), `LICENSE`, `.gitignore`.
2. **CLI finds its checkout.** `bin/omathematic` and `bin/omathematic-render`
   derive `PLUGIN` from `realpath(__file__)`. The still template takes
   `@PLUGIN@` for its imports and the temp file leaves the checkout (spec §5).
   The theme hook finds the renderer through its own real path.
   Test: `tests/test_cli.py::test_render_resolves_checkout_through_symlink`.
3. **`omathematic status --json`** (spec §4). Test first: shape of the
   report under a temp `HOME` with nothing set up, then with the pieces
   faked. Also a test that `set` refuses an out-of-range value.
4. **install.sh / uninstall.sh** (spec §3). Run the tests, install `cava`
   with `omarchy-pkg-add` only when missing, symlinks, hook, stills,
   selection; the reverse, wallpaper first. Idempotent both ways.
5. **Panel.qml.** Local `settings.js` import, `catalogue.js`, new ids and
   tooltip, the not-set-up state with the set-up button, the uninstall row,
   status polling through the CLI.
6. **README, docs.** Full README (spec §7); `docs/next.md` paths updated;
   the control README folded in and deleted.
7. **Validate and install here.** `omarchy plugin validate .`,
   `omarchy plugin add file://… --enable`, `install.sh` from the panel,
   remove the two `fernando.*` plugins, `omarchy restart shell`, check the
   wallpaper animates and the panel works. Screenshots and `preview.png`.
8. **Publish the repository.** `gh repo create fer2d2/omathematic-backgrounds --public`,
   push, switch the installed checkout's origin, `omarchy plugin update`
   sanity check. The listing issue is a separate, later step.
