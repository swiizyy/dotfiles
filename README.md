# Dotfiles

Personal Zsh, Starship, Git, SSH and Warp configuration for macOS, with Linux shell support.

## Installation

Run these commands from the repository root. Bash and Make are required for installation; Zsh is required to use the shell configuration.

```sh
make dry-run  # Preview links without changing files
make install  # Link all configuration files
```

The installer links individual files, creates missing directories, and leaves unrelated settings alone. Re-running it skips files already linked to this checkout. If an existing file, directory, or conflicting symlink blocks installation, the entire request stops before any changes are made. Review and move or back up the reported conflicts yourself, then retry; nothing is overwritten automatically. Keep this checkout in place because the links point to it.

To install only one component, use `make zsh`, `make starship`, `make ssh`, `make warp`, `make git`, or `make hushlogin`. Review personal settings, especially Git identity and SSH configuration, before installing.

Linking files does **not** install or update software. To explicitly install Zsh and Starship with your detected package manager, run `make deps`. Flatpak alone cannot supply these shell tools; install them using your operating system's native package manager instead.

### Setting up a new machine

Run `make bootstrap` from the checkout to preview conflicts, install dependencies, link files and run diagnostics. On macOS, install Homebrew first and review the Brewfile. It includes Warp, VS Code, Secretive, Hack Nerd Font, Homebrew OpenSSH and pipx. Bootstrap also installs YubiKey Manager via pipx. On Linux this runs `make deps`, so optional tools must be installed separately. Package availability varies by distribution. Use `make install` alone to skip software installation.

### Personal settings

Keep these files outside the checkout. Copy the examples only when needed and edit their values before using Git or SSH.

```sh
cp -n .gitconfig.local.example ~/.gitconfig.local
cp -n .ssh/config.local.example ~/.ssh/config.local
cp -n .zshrc.local.example ~/.zshrc.local
```

If migrating from an older checkout, save your Git identity, signing key setting and SSH rules before pulling. Git LFS is required for repositories using LFS filters.

### Maintenance

- `make doctor` checks links and required tools. Optional tools, Git identity, duplicate PATH entries and agent availability are advisory. The agent check uses SSH_AUTH_SOCK, which can differ from a host's IdentityAgent.
- `make backup` copies managed regular files and local overrides into a private directory under HOME, following file symlinks. It also copies regular ~/.ssh/config.d/*.conf files, skipping symlinked fragments. SSH identities are outside the backup list. To restore, unlink managed files first and copy the desired files back.
- `make uninstall` removes direct absolute symlinks to this checkout, including the legacy ~/.zsh directory link. Local settings and unrelated files remain.
- `make lint` runs ShellCheck. GitHub Actions runs lint and tests on macOS and Ubuntu.

Interactive shells share up to 50,000 history entries. A leading space excludes a command from saved history. Zsh initializes completion, zoxide and recent fzf versions with --zsh support, plus autosuggestions and syntax highlighting when available.

Optional tools:
- [Starship](https://starship.rs/) provides the configured prompt.
- [direnv](https://direnv.net/) enables per-directory environments.
- [eza](https://github.com/eza-community/eza) enhances `ls` and `ll`; otherwise the system `ls` remains available.
- [NVM](https://github.com/nvm-sh/nvm) loads on the first `nvm`, `node`, `npm`, or `npx` invocation, honoring a custom `NVM_DIR`.

Missing optional tools do not produce shell startup errors. Existing `EDITOR` and `NVM_DIR` values are preserved, and repeated startup does not duplicate PATH entries.

## Cross-Platform Package Manager Support

This dotfiles repository now includes unified package manager commands that work across different operating systems and distributions. The system automatically detects your package manager and provides consistent commands:

**Supported Package Managers:**
- **xbps** (Void Linux)
- **pacman** (Arch Linux)
- **apt** (Debian/Ubuntu)
- **dnf** (Fedora)
- **yum** (RHEL/CentOS)
- **zypper** (openSUSE)
- **brew** (macOS - Homebrew)
- **port** (macOS - MacPorts)
- **flatpak** (Universal - Cross-distribution)

**Unified Commands:**
- `pkg-install <package>` - Install packages
- `pkg-update` - Update system packages
- `pkg-search <package>` - Search for packages
- `pkg-remove <package>` - Remove packages
- `pkg-list` - List installed packages
- `pkg-info <package>` - Show package information
- `pkg-run <application>` - Launch applications (works with Flatpak apps and system binaries)

`make deps` and `make update` automatically use the detected package manager. `make update` upgrades system packages; it does not pull changes to this repository.

Arguments containing spaces must be quoted. Commands preserve argument boundaries and return the underlying command's exit status. Package operations fail with a clear message if no supported manager is available, but `pkg-run` can still launch commands.

### Application Launching

The `pkg-run` command provides a unified way to launch applications regardless of how they were installed:

- **Flatpak Apps**: Matches exact installed application IDs and launches them using `flatpak run`
- **System Binaries**: Launches applications installed via package managers or available in PATH
- **Smart Detection**: Prioritizes Flatpak apps first, then falls back to system binaries

Examples:
```bash
# Launch a Flatpak application
pkg-run org.mozilla.firefox

# Launch a system application
pkg-run firefox

# Launch a command available in PATH
pkg-run code
```

## Validation

Run `make check` for Bash/Zsh syntax checks and the regression suite. Tests require Python 3, Bash, and Zsh; they use temporary home directories and mocked package managers, without installing software or changing your active configuration.

Use `make test` to run only the tests, or `make` to display available targets.

## Terminal and Application Icons with Nerd-Fonts

To display icons in terminal or applications Fonts, I'm using [Nerd-Fonts](https://www.nerdfonts.com). I'm currently using the **Hack Nerd Font Mono** in terminal applications, and **Hack Nerd Font** in applications.

## Contribution

If you’d like to contribute to this project, reach out to me on social media or [Discord](https://discord.com/channels/@me/1084262885955469342), or create a pull request for the necessary changes.
## SSH and YubiKey

Use one literal alias first on each Host line in ~/.ssh/config.local or ~/.ssh/config.d/*.conf. The selector ignores wildcard entries. Run `ss-list` to list aliases, `ss` to select and connect, or `ss lab` to connect directly. With fzf installed, Ctrl-G inserts the selected SSH command for review. On Linux, use `command ss` for the system socket utility.

On macOS, run `make yubikey` with Homebrew on PATH, then open a new shell. Homebrew OpenSSH needs to precede /usr/bin on PATH. This target installs the tools and links Zsh files. It does not enroll credentials.

1. Run `yk-info` to check the authenticator. Keep the PIN private.
2. Run `yk-setup` once for a new resident Ed25519-SK credential with application `ssh:homelab` and user verification. Decline any unexpected replacement prompt. The local key handle and public key use ~/.ssh/id_ed25519_sk and its .pub file.
3. On another Mac use `yk-import` instead. OpenSSH downloads resident SSH handles to a temporary private directory. Only the matching homelab handle and public key are retained. Both commands refuse existing destination files.
4. Keep a working session and recovery key. Python 3 is required for import and deployment. Run `yk-deploy lab` to add the public key to a chosen account through ssh-copy-id. Verify the server fingerprint before accepting a new host.
5. Run `yk-test lab` to test only that file with the agent and connection sharing disabled. A successful test exits silently. Ordinary SSH can still use existing identities.

Keep the local handle, PIN and recovery credentials outside this repository. A second authenticator requires independent enrollment and deployment.

### Touch ID first on macOS

Create a Secretive key with authentication required for each use. Authorize its public key on the intended accounts and save the public key locally as ~/.ssh/homelab-touch.pub. The Secure Enclave key stays on this Mac. A replacement Mac needs its own enrollment.

Adapt the optional Match block in .ssh/config.local.example to your aliases. It requires OpenSSH with the -P tag option. Normal SSH tries Secretive first, then the YubiKey. macOS can offer other local authentication methods in the Secretive prompt. Use `yk-test lab` to test the YubiKey independently. To open a session using only the YubiKey, run `yk-ssh lab`. This disables agent access, connection sharing and password fallback.
