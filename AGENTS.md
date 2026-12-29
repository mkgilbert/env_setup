# AGENTS.md

Personal dotfiles for zsh/bash/fish, vim, tmux, and the Herdr desktop app, shared across macOS and
Linux. There is no build system, test suite, package manifest, or CI — changes are verified by
reading/sourcing the shell configs or opening vim/tmux.

`CLAUDE.md` documents the full `setup.sh` install flow step by step; update it alongside
`setup.sh` changes.

## Don't run `setup.sh` to "test" a change

`setup.sh` mutates the real home directory: it appends to `~/.bash_profile`, symlinks dotfiles into
`$HOME`, and installs packages (some via `sudo`). Editing files in this repo is enough — the
existing symlinks make changes live immediately. Only run it when the user explicitly asks.

Cheap verification instead:

```sh
bash -n setup.sh
bash -n bashrc
zsh -n zshrc
fish --no-execute fish/config.fish
```

## Shell config layout

- Root `zshrc`/`bashrc` are symlinked to `~/.zshrc`/`~/.bashrc` and are the **shared** entry points.
  They resolve their own symlink chain to find `REPODIR`, detect OS with `uname`, then source
  `linux/` or `macos/` versions.
- Put shared settings in the root files; OS-specific bits (`ls` colors/aliases) go in
  `linux/{zshrc,bashrc}` or `macos/{zshrc,bashrc}`.
- In `zshrc`, `eval "$(starship init zsh)"` must stay the **last line** (startup performance).
- `bashrc` no longer execs zsh when `$SHELL` differs; an interactive bash session stays bash. Don't
  assume zsh-only behavior applies there.
- Root files have no leading dot in this repo; `setup.sh` adds it during symlink creation.

## fish

`fish/config.fish` is symlinked to `~/.config/fish/config.fish` and is the fish entry point. It
sources the distro default (`/usr/share/cachyos-fish-config/cachyos-config.fish`, only when it
exists), resolves its own symlink to find `REPODIR`, then sources `linux/fish/config.fish` or
`macos/fish/config.fish` — same shared/OS split as zsh and bash.

- The prompt is starship (`starship init fish | source`, guarded by `command -q starship` and kept
  last for startup performance).
- `fish-pure-prompt` stays installed because it is a hard dependency of `cachyos-fish-config`.
  Starship's `fish_prompt` overrides pure's autoloaded one, so they coexist; don't try to remove
  pure.
- CachyOS's config aliases `ls` to `eza`, and `linux/fish/config.fish` deliberately does not
  re-alias it. It only exports `LS_COLORS` (shared with `linux/zshrc`/`linux/bashrc`).
- `fish_variables` (universal vars, `fish_add_path` entries) lives outside the repo and is not
  managed here.

## tmux

`setup.sh` picks `tmux.conf` for tmux >= 2.1 and `tmux.conf.old` for older versions. If a change
should apply everywhere, edit both files.

## vim

Plugins are managed by Vundle (`Plugin '...'` between `vundle#begin`/`vundle#end`). After editing
the plugin list the user must run `:PluginInstall` inside vim; `setup.sh` does not do it.
`linux/vim_install.sh` (and root `vim_install.sh`) are standalone scripts for building vim from
source on RHEL/CentOS-family systems, unrelated to Vundle.

## herdr

Only the desktop app is installed — not Herdr TUI. `setup.sh` installs the app on macOS via the
official installer (`https://releases.herdr.dev/app/install.sh`, into `~/Applications`) and on
Arch-family distros via the AUR (`herdr-app-bin` + `herdr-core-bin`, which also provides the `hc`
CLI). Other Linux distros only get manual instructions. The old repo-managed TUI config
(`config/herdr/config.toml`, the `cloudmanic.herdr-plus` plugin tree, and the
`herdr plugin install` loop) was removed; do not reintroduce it expecting the app to read it.

The app writes its own configuration to `~/.config/herdr-app/` (`AGENTS.md`, `settings.json`,
`keys.json`, `layouts/`, `mods/`, `themes/`) and expects an agent to edit those files. They are not
symlinked into this repo. `herdr-core` keeps terminals alive across app restarts; on Arch it comes
from `herdr-core-bin`, on macOS the app installer adds it to `~/.local/bin`.

## Adding a new dotfile

Add it to the `for f in ...` loop in `setup.sh`; files are not auto-discovered. Nested configs
(e.g. `macos/hammerspoon/`, `fish/config.fish`, `linux/opencode/`) need their own symlink block
using the same skip-if-symlinked / move-existing-to-`.original` pattern. OpenCode config lives in
`linux/opencode/` and is only symlinked into `~/.config/opencode/` when `setup.sh` runs for
`linux` with the `home` profile (`setup.sh [macos|linux] <home|work>`).

## Arch-family package installs

`setup.sh` detects Arch derivatives by checking whether `arch` appears as a word in `ID`/`ID_LIKE`
from `/etc/os-release` (CachyOS reports `ID=cachyos`, `ID_LIKE=arch`). Official-repo packages go
through `arch_pacman` (`sudo pacman -S --needed --noconfirm`); AUR-only packages (`et`, the herdr
app) go through `arch_aur` with `paru`, falling back to `yay`, and print manual instructions if
neither helper exists. Don't add a new distro branch without also keeping the Ubuntu/Debian and
macOS/Homebrew paths working.
