#!/bin/bash

case "$(uname -s)" in
	Darwin) detected_sys="macos" ;;
	Linux)  detected_sys="linux" ;;
	*)      detected_sys="" ;;
esac

if [ "$#" -gt 2 ]; then
	echo "Usage: $0 [macos|linux] <home|work>. Exiting"
	exit 1
fi

sys=""
env_profile=""
for arg in "$@"; do
	case "$arg" in
		macos|linux)
			if [ -n "$sys" ]; then
				echo "System type specified more than once. Exiting"
				exit 1
			fi
			sys="$arg"
			;;
		home|work)
			if [ -n "$env_profile" ]; then
				echo "Home/work profile specified more than once. Exiting"
				exit 1
			fi
			env_profile="$arg"
			;;
		*)
			echo "Usage: $0 [macos|linux] <home|work>. Exiting"
			exit 1
			;;
	esac
done

if [ -z "$env_profile" ]; then
	echo "Must specify either 'home' or 'work'. Usage: $0 [macos|linux] <home|work>. Exiting"
	exit 1
fi

if [ -n "$sys" ]; then
	if [ -n "$detected_sys" ] && [ "$sys" != "$detected_sys" ]; then
		echo "Warning: you specified '${sys}' but this machine looks like '${detected_sys}' (uname -s: $(uname -s)). Continuing with '${sys}'."
	fi
else
	if [ -z "$detected_sys" ]; then
		echo "Could not auto-detect OS from 'uname -s' ($(uname -s)). Must specify either 'macos' or 'linux'. Exiting"
		exit 1
	fi
	sys=$detected_sys
	echo "Auto-detected system type: ${sys}"
fi
echo "Environment profile: ${env_profile}"

# Linux distro id, used for distro-specific install steps below. Populated from
# /etc/os-release; ID_LIKE is the fallback for derivatives that don't set ID
# to something we recognize (e.g. some Debian derivatives, CachyOS, EndeavourOS).
distro_id=""
distro_id_like=""
if [ "$sys" = "linux" ] && [ -f /etc/os-release ]; then
	. /etc/os-release
	distro_id="${ID:-}"
	distro_id_like="${ID_LIKE:-}"
fi

# Arch-family detection (Arch, CachyOS, EndeavourOS, Manjaro, ...). ID_LIKE can
# list several parents, so match it as a whitespace-delimited word.
is_arch=false
if [ "$sys" = "linux" ]; then
	case " ${distro_id} ${distro_id_like} " in
		*" arch "*) is_arch=true ;;
	esac
fi

# Package helpers: pacman for official repos, paru/yay for the AUR.
# On Arch a 404 ("failed retrieving file") almost always means the local sync
# databases are older than the mirrors: -S never refreshes them, so the
# requested package versions are already gone. Stop with the fix instead of
# skipping the step and still printing "Done!" at the end.
arch_install_failed() {
	local refresh_cmd=$1
	shift
	echo >&2
	echo "error: failed to install: $*" >&2
	echo "       If the error above is a 404 or 'failed retrieving file', the package" >&2
	echo "       databases are stale. Refresh and upgrade, then re-run this script:" >&2
	echo "         ${refresh_cmd}" >&2
	exit 1
}

arch_pacman() {
	sudo pacman -S --needed --noconfirm "$@" || arch_install_failed "sudo pacman -Syu" "$@"
}

aur_helper=""
if [ "$is_arch" = true ]; then
	if command -v paru >/dev/null 2>&1; then
		aur_helper="paru"
	elif command -v yay >/dev/null 2>&1; then
		aur_helper="yay"
	fi
fi

arch_aur() {
	"$aur_helper" -S --needed --noconfirm "$@" || arch_install_failed "sudo pacman -Syu && ${aur_helper} -Syu" "$@"
}

# Warn early when the sync databases are clearly stale; otherwise the installs
# below fail later with 404s from every mirror.
if [ "$is_arch" = true ] && [ -n "$(find /var/lib/pacman/sync -maxdepth 1 -name '*.db' -mtime +7 -print -quit 2>/dev/null)" ]; then
	echo "Warning: pacman sync databases are more than a week old. If package installs fail with 404s, run 'sudo pacman -Syu' first."
fi

if [ -e $HOME/.bash_profile ] && ! grep -qF 'esac # env_setup: source .bashrc for interactive shells' $HOME/.bash_profile; then
	echo 'case $- in *i*) . ~/.bashrc;; esac # env_setup: source .bashrc for interactive shells' >> $HOME/.bash_profile
fi

if [ ! -d ~/.vim/bundle/Vundle.vim ]; then
	echo "Cloning Vundle"
	git clone https://github.com/VundleVim/Vundle.vim.git ~/.vim/bundle/Vundle.vim
fi

echo "Checking for zsh"
if command -v zsh >/dev/null 2>&1; then
	case "$SHELL" in
		*/zsh)
			if [ -d ~/.oh-my-zsh ]; then
				echo "oh-my-zsh is already installed. Skipping"
			else
				echo "Found zsh. Installing oh-my-zsh"
				sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
				curl -fsSL https://raw.githubusercontent.com/mkgilbert/ohmyzsh/master/themes/mkgilbert.zsh-theme > ~/.oh-my-zsh/themes/mkgilbert.zsh-theme
				mkdir -p ~/.oh-my-zsh/custom/plugins
				git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting
			fi
			;;
		*)
			echo "zsh is installed but \$SHELL is '${SHELL:-unknown}', not zsh. Skipping oh-my-zsh setup."
			;;
	esac
fi

echo "Checking for tmux"
if ! command -v tmux >/dev/null 2>&1 && [ "$is_arch" = true ]; then
	echo "Installing tmux via pacman"
	arch_pacman tmux
fi
tmux="tmux.conf"
if command -v tmux >/dev/null 2>&1; then
	tmux_version=$(tmux -V | cut -c 6-)
	if [ "$(printf '%s\n' "$tmux_version" "2.1" | sort -V | head -n 1)" != "2.1" ]; then
		echo "Using old version of tmux ($tmux_version)"
		tmux="tmux.conf.old"
	else
		echo "Using newer tmux version ($tmux_version)"
	fi
else
	echo "tmux not found. Symlinking tmux.conf (newer syntax) anyway; install tmux to use it."
	echo "  https://github.com/tmux/tmux/wiki/Installing"
fi

echo "Checking for fish"
if ! command -v fish >/dev/null 2>&1; then
	if [[ "$sys" =~ "macos" ]] && command -v brew >/dev/null 2>&1; then
		echo "Installing fish via Homebrew"
		brew install fish
	elif [ "$is_arch" = true ]; then
		echo "Installing fish via pacman"
		arch_pacman fish
	elif [[ "$distro_id" =~ ^(ubuntu|debian)$ ]]; then
		echo "Installing fish via apt"
		sudo apt install -y fish
	else
		echo "fish not found. Install it manually: https://fishshell.com/"
	fi
fi

echo "Checking for starship"
if command -v starship >/dev/null 2>&1; then
	echo "starship already installed. Skipping."
elif [[ "$sys" =~ "macos" ]] && command -v brew >/dev/null 2>&1; then
	echo "Installing starship via Homebrew"
	brew install starship
elif [ "$is_arch" = true ]; then
	echo "Installing starship via pacman"
	arch_pacman starship
else
	echo "starship not found. Install it manually: https://starship.rs/#installation"
fi

echo "Checking for pyenv"
if command -v pyenv >/dev/null 2>&1; then
	echo "pyenv already installed. Skipping."
elif [[ "$sys" =~ "macos" ]] && command -v brew >/dev/null 2>&1; then
	echo "Installing pyenv via Homebrew"
	brew install pyenv
elif [ "$is_arch" = true ]; then
	echo "Installing pyenv via pacman"
	arch_pacman pyenv
else
	echo "pyenv not found. Install it manually: https://github.com/pyenv/pyenv#installation"
fi

echo "Symlinking dotfiles"
for f in tmux.conf bashrc vimrc zshrc gitignore; do
	dest=${HOME}/.${f}
	if [ -L ${dest} ]; then
		echo "Found exisiting symlinked ${f}. Skipping"
		continue
	fi
	if [ -f ${dest} ]; then
		echo "Moving to ${dest}.original"
		mv $HOME/.${f} $HOME/.${f}.original
	fi
	if [[ "${f}" =~ "tmux.conf" ]]; then
		ln -s $(pwd)/${tmux} ${dest}
	else
		ln -s $(pwd)/${f} $HOME/.${f}
	fi
done

echo "Symlinking fish config"
mkdir -p "$HOME/.config/fish"
dest="$HOME/.config/fish/config.fish"
if [ -L "${dest}" ]; then
	echo "Found existing symlinked config.fish. Skipping"
elif [ -f "${dest}" ]; then
	echo "Moving to ${dest}.original"
	mv "${dest}" "${dest}.original"
	ln -s "$(pwd)/fish/config.fish" "${dest}"
else
	ln -s "$(pwd)/fish/config.fish" "${dest}"
fi

if [ "$sys" = "linux" ] && [ "$env_profile" = "home" ]; then
	echo "Symlinking opencode config"
	mkdir -p "$HOME/.config/opencode"
	for f in opencode.jsonc cli.json; do
		dest="$HOME/.config/opencode/${f}"
		if [ -L "${dest}" ]; then
			echo "Found existing symlinked ${f}. Skipping"
			continue
		fi
		if [ -f "${dest}" ]; then
			echo "Moving to ${dest}.original"
			mv "${dest}" "${dest}.original"
		fi
		ln -s "$(pwd)/linux/opencode/${f}" "${dest}"
	done
fi

if [[ "$sys" =~ "macos" ]]; then
    echo "Symlinking hammerspoon config"
    for f in $(ls $(pwd)/macos/hammerspoon/); do
        dest=${HOME}/.hammerspoon/${f}
        if [ -L ${dest} ]; then
            echo "Found existing symlinked ${f}. Skipping"
            continue
        fi
        if [ -f ${dest} ]; then
            echo "Moving to ${dest}.original"
            mv $HOME/.hammerspoon/${f} $HOME/.hammerspoon/${f}.original
        fi
        ln -s $(pwd)/macos/hammerspoon/${f} $HOME/.hammerspoon/${f}
    done
fi

if [ "$sys" = "linux" ] && [ "$env_profile" = "home" ]; then
	echo "Checking for home desktop apps"
	for app in ghostty obsidian spotify-launcher; do
		if command -v "$app" >/dev/null 2>&1; then
			echo "${app} already installed. Skipping."
		elif [ "$is_arch" = true ]; then
			echo "Installing ${app} via pacman"
			arch_pacman "$app"
		else
			echo "${app} not found. Install it manually for your distro."
		fi
	done
fi

echo "Checking for Herdr app"
if command -v herdr-app >/dev/null 2>&1 || [ -d "$HOME/Applications/Herdr.app" ]; then
	echo "Herdr app already installed. Skipping."
elif [[ "$sys" =~ "macos" ]]; then
	echo "Installing Herdr app via the official installer"
	curl -fsSL https://releases.herdr.dev/app/install.sh | sh
elif [ "$is_arch" = true ]; then
	if [ -n "$aur_helper" ]; then
		echo "Installing Herdr app + herdr-core from the AUR"
		arch_aur herdr-app-bin herdr-core-bin
	else
		echo "No AUR helper (paru/yay) found. Install the Herdr app manually:"
		echo "  https://herdr.dev/download/"
	fi
else
	echo "Automatic Herdr app install is only wired up for macOS and Arch-family distros."
	echo "Install it manually: https://herdr.dev/download/"
fi

if [ "$(git config --global core.excludesfile 2>/dev/null)" = "$HOME/.gitignore" ]; then
	echo "git global excludesfile already set to $HOME/.gitignore. Skipping"
else
	echo "Setting git to use global gitignore file"
	git config --global core.excludesfile $HOME/.gitignore
fi

echo "Checking that Vim is version > 7.4"
vim_bin=$(command -v vim || command -v vi)
if [ -z "$vim_bin" ] && [ "$is_arch" = true ]; then
	echo "Vim not found. Installing vim via pacman"
	arch_pacman vim
	vim_bin=$(command -v vim || command -v vi)
fi
if [ -n "$vim_bin" ]; then
	vim_version=$("$vim_bin" --version | head -n 1 | awk '{print $5}')
	if [ "$(printf '%s\n' "$vim_version" "7.4" | sort -V | head -n 1)" = "$vim_version" ] && [ "$vim_version" != "7.4" ]; then
		echo "Error: Vim needs to be version 7.4 or greater. It is currently $vim_version" && exit 1
	fi
else
	echo "Vim not found. Skipping the version check; install vim to use the vimrc."
fi

echo "Checking for Eternal Terminal (et)"
if command -v et >/dev/null 2>&1; then
	echo "et already installed: $(et --version 2>/dev/null || echo present). Skipping."
elif [[ "$sys" =~ "macos" ]]; then
	if command -v brew >/dev/null 2>&1; then
		brew install et
	else
		echo "Homebrew not found. Install it, or install et manually: https://github.com/MisterTea/EternalTerminal#installing"
	fi
elif [[ "$sys" =~ "linux" ]]; then
	if [ "$is_arch" = true ]; then
		if [ -n "$aur_helper" ]; then
			echo "Detected Arch-family distro. Installing et client via AUR"
			arch_aur eternalterminal-client
		else
			echo "No AUR helper (paru/yay) found, so et can't be installed automatically."
			echo "Install it manually: https://github.com/MisterTea/EternalTerminal#installing"
		fi
	else
		case "$distro_id" in
			ubuntu)
				echo "Detected Ubuntu. Installing et via PPA"
				sudo apt install -y software-properties-common
				sudo add-apt-repository -y ppa:jgmath2000/et
				sudo apt update && sudo apt install -y et
				;;
			debian)
				echo "Detected Debian. Installing et via debian-et repo"
				sudo mkdir -p /etc/apt/keyrings
				echo "deb [signed-by=/etc/apt/keyrings/et.gpg] https://mistertea.github.io/debian-et/debian-source/ ${VERSION_CODENAME} main" | sudo tee -a /etc/apt/sources.list.d/et.list
				curl -sSL https://github.com/MisterTea/debian-et/raw/master/et.gpg | sudo tee /etc/apt/keyrings/et.gpg >/dev/null
				sudo apt update
				sudo apt install -y et
				;;
			*)
				echo "Unrecognized Linux distro ('${distro_id:-unknown}', like '${distro_id_like:-unknown}')."
				echo "Please install Eternal Terminal manually using the instructions at:"
				echo "https://github.com/MisterTea/EternalTerminal#installing"
				;;
		esac
	fi
fi

echo "Checking for Rust"
if command -v cargo >/dev/null 2>&1; then
	echo "cargo already installed: $(cargo --version 2>/dev/null || echo present). Skipping rustup install."
else
	if [[ "$sys" =~ "macos" ]]; then
		xcode-select --install 2>/dev/null || true
	fi
	echo "Installing Rust via rustup"
	curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh -s -- -y
fi

if [ -f "$HOME/.cargo/env" ]; then
	. "$HOME/.cargo/env"
fi

if command -v cargo >/dev/null 2>&1; then
	echo "Checking for cargo-binstall"
	if command -v cargo-binstall >/dev/null 2>&1; then
		echo "cargo-binstall already installed. Skipping"
	elif [ "$is_arch" = true ]; then
		echo "Installing cargo-binstall via pacman"
		arch_pacman cargo-binstall
	else
		echo "Installing cargo-binstall"
		cargo install cargo-binstall
	fi

	echo "Checking for fd-find"
	if command -v fd >/dev/null 2>&1; then
		echo "fd-find already installed. Skipping"
	elif [ "$is_arch" = true ]; then
		echo "Installing fd via pacman"
		arch_pacman fd
	else
		echo "Installing fd-find via cargo-binstall"
		cargo binstall --disable-telemetry --no-confirm fd-find
	fi

	echo "Checking for ripgrep"
	if command -v rg >/dev/null 2>&1; then
		echo "ripgrep already installed. Skipping"
	elif [ "$is_arch" = true ]; then
		echo "Installing ripgrep via pacman"
		arch_pacman ripgrep
	else
		echo "Installing ripgrep via cargo-binstall"
		cargo binstall --disable-telemetry --no-confirm ripgrep
	fi
else
	echo "cargo not available. Skipping cargo-binstall / fd-find installation."
fi

echo "Installing gsd-core (Git. Ship. Done.) for Claude Code"
gsd_required_node_major=24
gsd_node_major_version() {
	node -v 2>/dev/null | sed -E 's/^v([0-9]+).*/\1/'
}

if command -v node >/dev/null 2>&1 && [ "$(gsd_node_major_version)" -ge "${gsd_required_node_major}" ] 2>/dev/null; then
	echo "Found $(node -v). Skipping Node install."
else
	echo "Installing Node.js ${gsd_required_node_major}.x"
	if [[ "$sys" =~ "macos" ]]; then
		if command -v brew >/dev/null 2>&1; then
			brew install node
		else
			echo "Homebrew not found. Install it, or install Node.js >= ${gsd_required_node_major} manually: https://nodejs.org/"
		fi
	elif [ "$is_arch" = true ]; then
		echo "Installing Node.js + npm via pacman"
		arch_pacman nodejs npm
	elif [[ "$sys" =~ "linux" ]]; then
		case "$distro_id" in
			ubuntu|debian)
				curl -fsSL "https://deb.nodesource.com/setup_${gsd_required_node_major}.x" | sudo -E bash -
				sudo apt-get install -y nodejs
				;;
			*)
				echo "Unrecognized Linux distro ('${distro_id:-unknown}', like '${distro_id_like:-unknown}')."
				echo "Please install Node.js >= ${gsd_required_node_major} manually: https://nodejs.org/"
				;;
		esac
	fi
fi

if command -v node >/dev/null 2>&1; then
	echo "Node: $(node -v)"
	echo "npm:  $(npm -v)"

	npm_prefix=$(npm config get prefix 2>/dev/null)
	gsd_npm_sudo=""
	if [ -n "$npm_prefix" ] && [ ! -w "$npm_prefix" ]; then
		gsd_npm_sudo="sudo"
	fi

	echo "Installing Claude Code CLI (if not already present)"
	if ! command -v claude >/dev/null 2>&1; then
		$gsd_npm_sudo npm install -g @anthropic-ai/claude-code
	else
		echo "claude CLI already installed: $(claude --version 2>/dev/null || echo present)"
	fi

	echo "Installing gsd-core for Claude Code (global)"
	if [ -d "$HOME/.claude/gsd-core" ]; then
		echo "gsd-core already installed at ~/.claude/gsd-core. Skipping."
	else
		$gsd_npm_sudo npx -y @opengsd/gsd-core@latest --claude --global
	fi
else
	echo "Node.js not available. Skipping Claude Code CLI / gsd-core installation."
fi

echo "Done!"
echo "Make sure to run :PluginInstall from inside vim!"
exit 0
