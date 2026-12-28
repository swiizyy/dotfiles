# Williams's "Dotfiles"

**Hey, there!**

**I’m Williams, and I'm passionate about IT and coding and Homelab nerds.**

This Repository **Dotfiles** contain my personal config files. Here you'll find configs, customizations, themes, and whatever I need to personalize my mac OS experience.

> :warning: Be aware, products can change over time. I do my best to keep up with the latest changes and releases, but please understand that this won’t always be the case.

## Installation

Run these commands from the repository root. Bash and Make are required for installation; Zsh is required to use the shell configuration.

```sh
make dry-run  # Preview links without changing files
make install  # Link all configuration files
```

The installer links individual files, creates missing directories, and leaves unrelated settings alone. Re-running it skips files already linked to this checkout. If an existing file, directory, or conflicting symlink blocks installation, the entire request stops before any changes are made. Review and move or back up the reported conflicts yourself, then retry; nothing is overwritten automatically. Keep this checkout in place because the links point to it.

To install only one component, use `make zsh`, `make starship`, `make ssh`, `make warp`, `make git`, or `make hushlogin`. Review personal settings, especially Git identity and SSH configuration, before installing.

Linking files does **not** install or update software. To explicitly install Zsh and Starship with your detected package manager, run `make deps`. Flatpak alone cannot supply these shell tools; install them using your operating system's native package manager instead.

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