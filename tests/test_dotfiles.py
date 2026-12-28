"""Regression tests using temporary homes and fake package managers only."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
PACKAGE_SCRIPT = ROOT / ".zsh/package-manager.zsh"
BASH = "/bin/bash"
ZSH = shutil.which("zsh")
SHELLS = [BASH] + ([ZSH] if ZSH else [])


class IsolatedTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dotfiles tests ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / "home with spaces"
        self.home.mkdir()
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.log = self.root / "calls"
        self.env = {
            "HOME": str(self.home),
            "PATH": str(self.bin),
            "CALL_LOG": str(self.log),
            "LANG": "C",
            "TERM": "dumb",
        }

    def run_command(self, args, **kwargs):
        return subprocess.run(
            [str(arg) for arg in args],
            env=self.env,
            cwd=self.home,
            text=True,
            capture_output=True,
            timeout=15,
            **kwargs,
        )

    def executable(self, name, body):
        file = self.bin / name
        file.write_text("#!/bin/sh\n" + body + "\n")
        file.chmod(0o755)
        return file

    def recorder(self, name, exit_code=0):
        return self.executable(
            name,
            'printf "%s\\0" "$@" > "$CALL_LOG"\n'
            f"exit {exit_code}",
        )

    def arguments(self):
        return self.log.read_bytes().decode().split("\0")[:-1]


class InstallerTests(IsolatedTest):
    def setUp(self):
        super().setUp()
        self.env["PATH"] = "/usr/bin:/bin"

    def install(self, *args, script=None):
        return self.run_command(
            [BASH, script or ROOT / "scripts/install.sh", *args]
        )

    def test_backup_includes_ssh_fragments_without_keys(self):
        folder = self.home / ".ssh/config.d"
        folder.mkdir(parents=True)
        (folder / "my lab.conf").write_text("Host lab")
        key = folder.parent / "id_ed25519_sk"
        key.write_text("handle")
        (folder / "linked.conf").symlink_to(key)
        result = self.install("--backup")
        self.assertEqual(result.returncode, 0, result.stderr)
        backup, = self.home.glob("dotfiles-backup.*")
        saved = backup / ".ssh/config.d/my lab.conf"
        self.assertEqual(saved.read_text(), "Host lab")
        self.assertFalse((backup / ".ssh/id_ed25519_sk").exists())
        self.assertFalse((saved.parent / "linked.conf").exists())

    def test_backup_copies_values_and_local_settings(self):
        self.assertEqual(self.install().returncode, 0)
        (self.home / ".gitconfig.local").write_text("private")
        result = self.install("--backup")
        self.assertEqual(result.returncode, 0, result.stderr)
        backup, = self.home.glob("dotfiles-backup.*")
        self.assertEqual(backup.stat().st_mode & 0o077, 0)
        self.assertFalse((backup / ".zshrc").is_symlink())
        self.assertEqual((backup / ".zshrc").read_bytes(), (ROOT / ".zshrc").read_bytes())
        self.assertEqual((backup / ".gitconfig.local").read_text(), "private")

    def test_uninstall_preserves_unmanaged_files_and_links(self):
        (self.home / ".zsh").symlink_to(ROOT / ".zsh")
        self.assertEqual(self.install().returncode, 0)
        rc = self.home / ".zshrc"
        rc.unlink()
        rc.write_text("keep")
        git = self.home / ".gitconfig"
        git.unlink()
        git.symlink_to(rc)
        for _ in range(2):
            self.assertEqual(self.install("--uninstall").returncode, 0)
        self.assertTrue(git.is_symlink())
        self.assertEqual(rc.read_text(), "keep")
        self.assertFalse((self.home / ".ssh/config").is_symlink())
        self.assertFalse((self.home / ".zsh").is_symlink())
        self.assertTrue((ROOT / ".zsh/aliases.zsh").is_file())

    def test_doctor_detects_missing_links(self):
        self.assertNotEqual(self.install("--doctor").returncode, 0)
        self.assertEqual(self.install().returncode, 0)
        result = self.install("--doctor")
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_preview_does_not_write(self):
        result = self.install("--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Link:", result.stdout)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_install_is_repeatable_and_preserves_unrelated_files(self):
        extra = self.home / ".warp/user-settings"
        extra.parent.mkdir()
        extra.write_text("keep")
        for _ in range(2):
            result = self.install()
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(extra.read_text(), "keep")
        self.assertFalse((self.home / ".warp").is_symlink())
        self.assertFalse((self.home / ".zsh").is_symlink())
        for relative in (
            ".zshrc", ".zshenv", ".zsh/nvm.zsh", ".zsh/package-manager.zsh",
            ".config/starship.toml", ".ssh/config", ".gitconfig", ".hushlogin",
            ".warp/themes/xcad2k_dark.yml",
        ):
            with self.subTest(file=relative):
                self.assertEqual((self.home / relative).resolve(), ROOT / relative)
                self.assertTrue((self.home / relative).is_symlink())
        self.assertEqual((self.home / ".ssh").stat().st_mode & 0o777, 0o700)

    def test_conflicts_abort_the_entire_install(self):
        conflict = self.home / ".gitconfig"
        conflict.write_text("keep")
        result = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Conflict:", result.stderr)
        self.assertEqual(conflict.read_text(), "keep")
        self.assertEqual(list(self.home.iterdir()), [conflict])

    def test_dangling_link_is_a_conflict(self):
        conflict = self.home / ".zshrc"
        conflict.symlink_to(self.home / "missing")
        result = self.install("zsh")
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(conflict.is_symlink())
        self.assertFalse((self.home / ".zshenv").exists())

    def test_non_directory_ancestor_is_a_conflict(self):
        conflict = self.home / ".config"
        conflict.write_text("keep")
        result = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Not a directory:", result.stderr)
        self.assertEqual(list(self.home.iterdir()), [conflict])

    def test_existing_directory_links_are_supported(self):
        (self.home / ".zsh").symlink_to(ROOT / ".zsh", target_is_directory=True)
        result = self.install("zsh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.home / ".zsh").is_symlink())

    def test_invalid_component_does_not_write(self):
        result = self.install("zsh", "invalid")
        self.assertEqual(result.returncode, 2)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_repository_path_with_spaces(self):
        repo = self.root / "repo with spaces"
        (repo / "scripts").mkdir(parents=True)
        shutil.copy2(ROOT / "scripts/install.sh", repo / "scripts/install.sh")
        shutil.copy2(ROOT / ".hushlogin", repo / ".hushlogin")
        result = self.install("hushlogin", script=repo / "scripts/install.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / ".hushlogin").resolve(), repo.resolve() / ".hushlogin")


class PackageTests(IsolatedTest):
    def invoke(self, shell, *args, body=None):
        flags = ["-f"] if shell == ZSH else ["--noprofile", "--norc"]
        body = body or 'source "$1"; shift; pkg_exec "$@"'
        return self.run_command(
            [shell, *flags, "-c", body, "test", PACKAGE_SCRIPT, *args]
        )

    def test_all_managers_preserve_arguments(self):
        managers = {
            "xbps-install": [],
            "pacman": ["-S"],
            "apt": ["install"],
            "dnf": ["install"],
            "yum": ["install"],
            "zypper": ["install"],
            "brew": ["install"],
            "port": ["install"],
            "flatpak": ["install"],
        }
        self.executable("sudo", 'exec "$@"')
        for manager, prefix in managers.items():
            executable = self.recorder(manager)
            for shell in SHELLS:
                with self.subTest(manager=manager, shell=shell):
                    result = self.invoke(shell, "install", "one", "two words", "*", "")
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(
                        self.arguments(), prefix + ["one", "two words", "*", ""]
                    )
            executable.unlink()

    def test_direct_execution_and_alias_use_the_same_dispatch(self):
        self.recorder("brew")
        for shell in SHELLS:
            with self.subTest(shell=shell):
                result = self.run_command(
                    [shell, PACKAGE_SCRIPT, "install", "one", "two words"]
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.arguments(), ["install", "one", "two words"])
                result = self.invoke(
                    shell,
                    body='source "$1"; shopt -s expand_aliases 2>/dev/null; '
                    "eval 'pkg-install one \"two words\"'",
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.arguments(), ["install", "one", "two words"])

    def test_invalid_actions_and_missing_arguments(self):
        self.recorder("brew")
        for shell in SHELLS:
            for args in ((), ("invalid",), ("install",), ("run",),
                         ("update", "unexpected"), ("list", "unexpected")):
                with self.subTest(shell=shell, args=args):
                    result = self.invoke(shell, *args)
                    self.assertEqual(result.returncode, 2, result.stderr)
                    self.assertTrue(result.stderr)
                    self.assertFalse(self.log.exists())

    def test_no_manager_does_not_exit_the_sourcing_shell(self):
        for shell in SHELLS:
            result = self.invoke(
                shell,
                body='source "$1"; pkg_exec install example; '
                'result=$?; printf "alive:%s\\n" "$result"',
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout, "alive:1\n")

    def test_launch_without_a_manager_preserves_args_and_exit_status(self):
        self.recorder("dotfiles-test-app", exit_code=7)
        for shell in SHELLS:
            result = self.invoke(shell, "run", "dotfiles-test-app", "two words", "*", "")
            self.assertEqual(result.returncode, 7, result.stderr)
            self.assertEqual(self.arguments(), ["two words", "*", ""])

    def test_flatpak_requires_an_exact_id_and_propagates_failure(self):
        self.executable(
            "flatpak",
            'if [ "$1" = list ]; then\n'
            '  printf "org.example.App\\norg.example.Another\\n"\n'
            'else\n'
            '  printf "%s\\0" "$@" > "$CALL_LOG"\n'
            '  exit 9\n'
            'fi',
        )
        self.recorder("App")
        for shell in SHELLS:
            result = self.invoke(shell, "run", "App", "system argument")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(self.arguments(), ["system argument"])
            result = self.invoke(shell, "run", "org.example.App", "two words", "")
            self.assertEqual(result.returncode, 9, result.stderr)
            self.assertEqual(self.arguments(), ["run", "org.example.App", "two words", ""])
            result = self.invoke(shell, "run", "org.example.")
            self.assertEqual(result.returncode, 127)

    def test_missing_application_fails(self):
        for shell in SHELLS:
            result = self.invoke(shell, "run", "dotfiles-test-app-does-not-exist")
            self.assertEqual(result.returncode, 127, result.stderr)

    def test_failed_update_does_not_upgrade(self):
        self.recorder("brew", exit_code=6)
        for shell in SHELLS:
            result = self.invoke(shell, "update")
            self.assertEqual(result.returncode, 6, result.stderr)
            self.assertEqual(self.arguments(), ["update"])


@unittest.skipUnless(ZSH, "Zsh is required for startup tests")
class StartupTests(IsolatedTest):
    def zsh(self, body, *args):
        return self.run_command([ZSH, "-f", "-c", body, "test", *args])

    def test_interactive_history_and_local_overrides(self):
        (self.home / ".zsh").symlink_to(ROOT / ".zsh")
        (self.home / ".zshrc.local").write_text("export EDITOR=custom")
        self.env["PATH"] = "/usr/bin:/bin"
        result = self.run_command([
            ZSH, "-fic", 'source "$1"; [[ $EDITOR == custom && -o sharehistory '
            '&& $HISTSIZE == 50000 ]] && (( $+functions[compdef] ))',
            "test", ROOT / ".zshrc",
        ])
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_startup_without_optional_tools_is_quiet(self):
        (self.home / ".zsh").symlink_to(ROOT / ".zsh", target_is_directory=True)
        result = self.zsh('source "$1"; source "$2"', ROOT / ".zshenv", ROOT / ".zshrc")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr, "")

    def test_path_deduplicates_and_respects_environment(self):
        self.env.update({"EDITOR": "vim", "NVM_DIR": str(self.root / "custom nvm")})
        result = self.zsh(
            'source "$1"; source "$1"; printf "%s\\n" "$EDITOR" "$NVM_DIR" "${path[@]}"',
            ROOT / ".zshenv",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        lines = result.stdout.splitlines()
        self.assertEqual(lines[:2], ["vim", self.env["NVM_DIR"]])
        self.assertEqual(len(lines[2:]), len(set(lines[2:])))
        self.assertIn(str(self.home / ".local/bin"), lines)
        self.assertIn(str(self.home / ".cargo/bin"), lines)

    def test_nvm_is_lazy_and_supports_custom_directory_and_npx(self):
        nvm_dir = self.root / "custom nvm"
        nvm_dir.mkdir()
        self.env["NVM_DIR"] = str(nvm_dir)
        (nvm_dir / "nvm.sh").write_text(
            'printf "loaded\\n" >> "$HOME/nvm-loaded"\n'
            'nvm() { printf "<%s>\\n" "$@"; }\n'
        )
        self.recorder("npx")
        result = self.zsh(
            'source "$1"; [[ ! -e "$HOME/nvm-loaded" ]] || exit 5; '
            'npx "two words" "" || exit; nvm --version',
            ROOT / ".zsh/nvm.zsh",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.arguments(), ["two words", ""])
        self.assertEqual((self.home / "nvm-loaded").read_text(), "loaded\n")
        self.assertEqual(result.stdout, "<--version>\n")

    def test_missing_eza_keeps_ls_available_and_existing_code_is_preserved(self):
        self.recorder("code")
        result = self.zsh(
            'source "$1"; (( ! ${+aliases[ls]} && ! ${+aliases[code]} ))',
            ROOT / ".zsh/aliases.zsh",
        )
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
