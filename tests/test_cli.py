"""The two commands in bin/, run the way the panel and the theme hook run them.

Everything here runs under a temporary HOME and a controlled PATH, so nothing
on the machine is read or written, and the checkout is found the way it has
to be found in the field: from the command's own real path, through the
symlinks install.sh puts in ~/.local/bin.
"""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
CHECKOUT = os.path.dirname(HERE)
CLI = os.path.join(CHECKOUT, "bin", "omathematic")
RENDER = os.path.join(CHECKOUT, "bin", "omathematic-render")


def load_script(path, name):
    """Import a script without a .py extension as a module, from `path`."""
    loader = importlib.machinery.SourceFileLoader(name, path)
    spec = importlib.util.spec_from_loader(name, loader)
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    loader.exec_module(module)
    return module


class Home:
    """A temporary HOME with the Omarchy directories the CLI looks in."""

    def __init__(self):
        self.dir = tempfile.TemporaryDirectory()
        self.home = self.dir.name
        os.makedirs(f"{self.home}/.local/bin")
        os.makedirs(f"{self.home}/.local/state/omarchy/current")
        os.makedirs(f"{self.home}/.config/omarchy")

    def cleanup(self):
        self.dir.cleanup()

    def env(self, path=""):
        return {"HOME": self.home, "PATH": path, "PYTHONDONTWRITEBYTECODE": "1"}

    def run(self, *args, path=""):
        # The interpreter is named outright: PATH is under the test's control
        # (it is how `cava` is made to appear and disappear), so the script's
        # `env python3` line cannot be relied on to find one.
        return subprocess.run([sys.executable, CLI, *args], capture_output=True,
                              text=True, env=self.env(path))

    def status(self, path=""):
        proc = self.run("status", "--json", path=path)
        assert proc.returncode == 0, proc.stderr
        return json.loads(proc.stdout)

    def set_theme(self, name):
        with open(f"{self.home}/.local/state/omarchy/current/theme.name", "w") as fh:
            fh.write(name + "\n")

    def select(self, target):
        os.symlink(target, f"{self.home}/.local/state/omarchy/current/background")


class Status(unittest.TestCase):
    def setUp(self):
        self.h = Home()
        self.addCleanup(self.h.cleanup)

    def test_nothing_set_up(self):
        s = self.h.status()
        self.assertEqual(s["plugin_dir"], CHECKOUT)
        for key in ("cava", "launcher", "renderer", "hook", "still", "selected", "ready"):
            self.assertIs(s[key], False, key)

    def test_every_piece_present_reads_ready(self):
        home = self.h.home
        fake_bin = tempfile.mkdtemp(dir=home)
        with open(f"{fake_bin}/cava", "w") as fh:
            fh.write("#!/bin/sh\n")
        os.chmod(f"{fake_bin}/cava", 0o755)
        os.symlink(CLI, f"{home}/.local/bin/omathematic")
        os.symlink(RENDER, f"{home}/.local/bin/omathematic-render")
        os.makedirs(f"{home}/.config/omarchy/hooks/theme-set.d")
        os.symlink(f"{CHECKOUT}/hooks/10-omathematic-backgrounds",
                   f"{home}/.config/omarchy/hooks/theme-set.d/10-omathematic-backgrounds")
        self.h.set_theme("nord")
        os.makedirs(f"{home}/.config/omarchy/backgrounds/nord")
        still = f"{home}/.config/omarchy/backgrounds/nord/omathematic.png"
        with open(still, "wb") as fh:
            fh.write(b"\x89PNG")
        self.h.select(still)

        s = self.h.status(path=fake_bin)
        self.assertEqual(s["theme"], "nord")
        for key in ("cava", "launcher", "renderer", "hook", "still", "selected", "ready"):
            self.assertIs(s[key], True, key)

    def test_a_launcher_pointing_elsewhere_does_not_count(self):
        home = self.h.home
        other = tempfile.mkdtemp(dir=home)
        with open(f"{other}/omathematic", "w") as fh:
            fh.write("#!/bin/sh\n")
        os.symlink(f"{other}/omathematic", f"{home}/.local/bin/omathematic")
        self.assertIs(self.h.status()["launcher"], False)

    def test_selected_means_the_current_background_is_the_figure(self):
        self.h.set_theme("nord")
        self.h.select("/somewhere/nord/1-forest.png")
        self.assertIs(self.h.status()["selected"], False)


class Settings(unittest.TestCase):
    def setUp(self):
        self.h = Home()
        self.addCleanup(self.h.cleanup)
        self.config = f"{self.h.home}/.config/omarchy/omathematic-backgrounds.json"

    def test_set_holds_a_value_to_the_renderer_limit_and_says_so(self):
        proc = self.h.run("set", "fps", "9999")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn("held to", proc.stderr)
        with open(self.config) as fh:
            self.assertLess(json.load(fh)["fps"], 9999)

    def test_set_refuses_a_value_of_the_wrong_type_and_writes_nothing(self):
        proc = self.h.run("set", "fps", "fast")
        self.assertEqual(proc.returncode, 1, proc.stdout)
        self.assertIn("fps", proc.stderr)
        self.assertFalse(os.path.exists(self.config))

    def test_set_writes_a_value_in_range(self):
        proc = self.h.run("set", "fps", "24")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        with open(self.config) as fh:
            self.assertEqual(json.load(fh)["fps"], 24)


class Checkout(unittest.TestCase):
    """Both commands find the checkout from their own real path, so a symlink
    in ~/.local/bin, a plugin-directory checkout and a development clone all
    run the code they sit in."""

    def test_cli_resolves_the_checkout_through_a_symlink(self):
        with tempfile.TemporaryDirectory() as tmp:
            link = f"{tmp}/omathematic"
            os.symlink(CLI, link)
            mod = load_script(link, "omathematic_via_link")
        self.assertEqual(mod.PLUGIN, CHECKOUT)

    def test_renderer_resolves_the_checkout_through_a_symlink(self):
        with tempfile.TemporaryDirectory() as tmp:
            link = f"{tmp}/omathematic-render"
            os.symlink(RENDER, link)
            mod = load_script(link, "omathematic_render_via_link")
        self.assertEqual(mod.PLUGIN, CHECKOUT)
        self.assertEqual(mod.TEMPLATE, f"{CHECKOUT}/render/Still.qml.in")

    def test_renderer_writes_its_scratch_qml_outside_the_checkout(self):
        """The shell reloads the plugin for every file that appears in its
        directory, so the frame is drawn from a file elsewhere, with the
        checkout reached through absolute imports."""
        mod = load_script(RENDER, "omathematic_render")
        text = mod.scratch_qml(f"{CHECKOUT}/render/Still.qml.in", (16, 9), "/tmp/x.png", "{}", "")
        self.assertIn(f'import "file://{CHECKOUT}/" as Fig', text)
        self.assertIn(f'import "file://{CHECKOUT}/settings.js" as Config', text)
        self.assertNotIn('import "../', text)
        self.assertFalse(mod.scratch_dir().startswith(CHECKOUT))


if __name__ == "__main__":
    unittest.main()
