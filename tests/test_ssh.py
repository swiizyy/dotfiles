import base64
import os
import unittest

from test_dotfiles import IsolatedTest, ROOT, ZSH


@unittest.skipUnless(ZSH, "Zsh required")
class SSHTests(IsolatedTest):
    def setUp(self):
        super().setUp()
        self.env["PATH"] += os.pathsep + "/usr/bin:/bin"
        self.ssh = self.home / ".ssh"
        self.ssh.mkdir()
        self.key = self.ssh / "id_ed25519_sk"

    def run_zsh(self, code):
        return self.run_command([ZSH, "-fc", 'source "$1"; ' + code, "test",
                                 ROOT / ".zsh/ssh.zsh"])

    def test_select_alias(self):
        (self.ssh / "config.local").write_text(
            "Host *\nHost *.test\nHost lab lab.test\nHost lab\nHost !other\n")
        self.executable("fzf", "cat")
        self.recorder("ssh")
        result = self.run_zsh("ss")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.arguments(), ["lab"])

    def test_setup_protects_existing_files(self):
        self.key.symlink_to("missing")
        self.recorder("ssh-keygen")
        self.assertNotEqual(self.run_zsh("yk-setup").returncode, 0)
        self.assertFalse(self.log.exists())

    def public_key(self, application=b"ssh:homelab"):
        kind = b"sk-ssh-ed25519@openssh.com"
        fields = (kind, bytes(range(32)), application)
        blob = b"".join(len(v).to_bytes(4, "big") + v for v in fields)
        return kind.decode() + " " + base64.b64encode(blob).decode()

    def test_import_only_homelab(self):
        self.executable("ssh-keygen",
            'test "$1" = -K || exit 1\necho handle > id_ed25519_sk_rk\n'
            f'echo "{self.public_key()}" > id_ed25519_sk_rk.pub\n'
            'echo other > another\necho "ssh-ed25519 YWJj" > another.pub')
        result = self.run_zsh("yk-import")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.key.read_text().strip(), "handle")
        self.assertEqual(len(list(self.ssh.iterdir())), 2)

    def test_deploy_requires_explicit_target(self):
        self.key.touch()
        self.key.with_suffix(".pub").write_text(self.public_key())
        self.recorder("ssh-copy-id")
        for args in ("", "-f", "lab other"):
            self.assertNotEqual(self.run_zsh("yk-deploy " + args).returncode, 0)
        self.assertFalse(self.log.exists())
        self.assertEqual(self.run_zsh("yk-deploy lab").returncode, 0)
        self.assertEqual(self.arguments(), ["-i", str(self.key)+".pub", "lab"])

    def test_yubikey_only_skips_dual_identity_block(self):
        self.key.touch()
        self.executable("ssh", """
for arg in "$@"; do
    if [ "$arg" = -G ]; then
        echo 'identityfile ~/.ssh/id_ed25519_sk'
        exit 0
    fi
done
printf '%s\\0' "$@" > "$CALL_LOG"
""")
        for dual in (False, True):
            if dual:
                (self.ssh / "homelab-touch.pub").touch()
            result = self.run_zsh("yk-test lab")
            self.assertEqual(result.returncode, 0, result.stderr)
            args = self.arguments()
            self.assertEqual(args[:2] == ["-P", "yubikey"], dual)
            self.assertIn("IdentityAgent=none", args)
            self.assertIn("IdentitiesOnly=yes", args)
            self.assertEqual(args[-3:], [str(self.key), "lab", "true"])

    def test_deploy_rejects_other_applications_and_multiple_keys(self):
        self.key.touch()
        self.recorder("ssh-copy-id")
        for value in (self.public_key(b"ssh:work"), "ssh-ed25519 YWJj",
                      self.public_key() + "\n" + self.public_key()):
            self.key.with_suffix(".pub").write_text(value)
            self.assertNotEqual(self.run_zsh("yk-deploy lab").returncode, 0)
        self.assertFalse(self.log.exists())

    def test_force_yubikey_session(self):
        self.key.touch()
        self.executable("ssh", """
case "$1" in
    -G) echo 'identityfile ~/.ssh/id_ed25519_sk'; exit 0 ;;
esac
printf '%s\\0' "$@" > "$CALL_LOG"
""")
        result = self.run_zsh("yk-ssh lab")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.arguments()[-3:], ["-i", str(self.key), "lab"])
        self.assertIn("IdentityAgent=none", self.arguments())
        self.assertIn("PreferredAuthentications=publickey", self.arguments())
