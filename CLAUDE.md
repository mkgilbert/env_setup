# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Personal dotfiles repo for `zsh`/`bash`/`fish`, `vim`, `tmux`, and the Herdr desktop app, shared across macOS and
Linux machines. There is no build/test/lint tooling — changes are verified by sourcing the shell config or opening
vim/tmux.

## Installation flow

`setup.sh [macos|linux] <home|work>` is the entry point. The `home`/`work` profile is required; the
OS can be passed explicitly or auto-detected from `uname -s`. Linux distro detection reads
`/etc/os-release` and treats anything whose `ID`/`ID_LIKE` contains `arch` (Arch, CachyOS,
EndeavourOS, ...) as Arch-family: official packages go through `pacman`, AUR-only packages through
`paru`/`yay`. macOS uses Homebrew for the same tools.

On Arch-family systems, `pacman` never refreshes the sync databases for a plain `-S`, so stale
databases make every mirror return 404s for package versions that have already been superseded.
`setup.sh` warns when the sync databases are over a week old, and `arch_pacman`/`arch_aur` stop the
script with a `sudo pacman -Syu` hint instead of continuing and reporting success.

1. Appends a `.bashrc` sourcing line to `~/.bash_profile` (only if that file already exists) and
   clones Vundle (`~/.vim/bundle/Vundle.vim`).
2. If zsh exists **and `$SHELL` is zsh**, installs oh-my-zsh plus the `mkgilbert` theme and
   `zsh-syntax-highlighting` plugin. On fish-first machines oh-my-zsh is skipped; `zshrc` falls
   back to `/usr/share/oh-my-zsh` (the distro package) when `~/.oh-my-zsh` is absent.
3. Installs missing CLI prerequisites: `tmux`, `fish`, `starship`, `pyenv` (pacman on Arch,
   Homebrew on macOS, otherwise a manual-install hint).
4. Picks `tmux.conf` or `tmux.conf.old` depending on the installed tmux version (`< 2.1` uses the
   old config). With no tmux at all it symlinks the new config and warns.
5. Symlinks `tmux.conf`, `bashrc`, `vimrc`, `zshrc`, `gitignore` from the repo root to `~/.<name>`
   (skips a target that's already a symlink; moves an existing real file aside to `.original`
   first).
6. Symlinks `fish/config.fish` to `~/.config/fish/config.fish` with the same skip/move behavior.
7. On Linux with the `home` profile, symlinks `linux/opencode/opencode.jsonc` and
   `linux/opencode/cli.json` to `~/.config/opencode/` with the same skip/move behavior. Other OS
   or profile combinations leave opencode config alone.
8. On macOS, also symlinks everything under `macos/hammerspoon/` to `~/.hammerspoon/`.
9. On Linux with the `home` profile, installs `ghostty`, `obsidian`, and `spotify-launcher` via
   pacman on Arch-family systems; other distros get a manual-install hint.
10. Installs the **Herdr desktop app** if it isn't on `PATH` and `~/Applications/Herdr.app` is
    absent: the official installer on macOS, `herdr-app-bin` + `herdr-core-bin` from the AUR on
    Arch. Other distros get a manual-install hint. There is no repo-managed Herdr config anymore
    (the TUI `config/herdr/` tree and its plugins were removed; see `AGENTS.md`).
11. Sets `git config --global core.excludesfile` to the symlinked `~/.gitignore`.
12. Checks Vim is >= 7.4 (tries `vim`, then `vi`; installs `vim` on Arch if neither exists).
13. Installs Eternal Terminal (`et`) via the OS-appropriate package manager: PPA on Ubuntu,
    debian-et repo on Debian, `eternalterminal-client` (client only) from the AUR on Arch.
14. Installs Rust via `rustup` (skipped if `cargo` is already present), then `cargo-binstall`,
    `fd-find`, and `ripgrep` (pacman on Arch when available, `cargo`/`cargo binstall` otherwise;
    each skipped if already installed).
15. Installs Node.js >= 24 if not already present (NodeSource on Ubuntu/Debian, `nodejs`+`npm` via
    pacman on Arch, Homebrew on macOS), then installs the `claude` CLI and `@opengsd/gsd-core`
    (Claude Code's "Git. Ship. Done." skill/command set) globally. Skipped if `~/.claude/gsd-core`
    already exists.

Re-running `setup.sh` is safe/idempotent for the symlink and install steps; it will not clobber
unrelated existing files.

## Machine-specific config split

`zshrc` and `bashrc` at the repo root are the shared entry points that get symlinked to
`~/.zshrc` / `~/.bashrc`. Each one resolves its own symlink target at runtime (walks `readlink`
until it's not a symlink) to find the real `REPODIR`, detects OS via `uname` (`Darwin` → `macos`,
else `linux`), and sources the matching `linux/{zshrc,bashrc}` or `macos/{zshrc,bashrc}` file from
that same repo checkout.

`fish/config.fish` follows the same pattern for fish: it sources the CachyOS distro defaults when
present, resolves its symlink with `status filename` + `path resolve`, then sources
`linux/fish/config.fish` or `macos/fish/config.fish`. The fish prompt is starship; `fish-pure-prompt`
stays installed because `cachyos-fish-config` depends on it, and starship's `fish_prompt` simply
overrides pure's autoloaded one.

This means: shared settings (history options, `PATH`, pyenv, ansible vars, the `clush` noglob
alias, `vi`→`vim`) live in the top-level `zshrc`/`bashrc`/`fish/config.fish`. macOS-only settings
(`NODE_EXTRA_CA_CERTS`, `LSCOLORS`) live in `macos/` — a Homebrew CA path set on Linux makes node
fail at startup, so never put it in the shared files. OS-specific `ls` colors/aliases live in
`linux/` or `macos/`. When adding a new setting, put it in the top-level file unless it's genuinely
OS-dependent, and note the ordering constraint below.

**Ordering constraint:** in `zshrc` and `fish/config.fish`, the starship init line must remain the
very last line for shell startup performance — don't add lines after it.

## vim

`vimrc` uses Vundle (`vundle#begin`/`vundle#end`) for plugin management — plugins are declared as `Plugin '...'`
lines between those calls, not installed via a package manager. After editing the plugin list, the user must run
`:PluginInstall` from inside vim (setup.sh does not do this automatically). `linux/vim_install.sh` is a standalone
root/sudo script for building vim from source with extra interpreters on RHEL/CentOS-family systems (`yum`); it's
unrelated to the Vundle plugin list and only needed if the system vim is too old.

## Adding a new dotfile to be symlinked

If you add a new file that should be installed to `$HOME`, add it to the `for f in ...` loop in `setup.sh` — files
aren't auto-discovered. Nested-directory configs (e.g. `macos/hammerspoon/`, `fish/config.fish`) instead get their own
dedicated symlink block in `setup.sh`, following the same skip-if-symlinked / move-existing-to-`.original` pattern.
The Herdr app's `~/.config/herdr-app/` is intentionally not managed here — the app and its agent write it at runtime.
