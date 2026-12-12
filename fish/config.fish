##### added by mkgilbert env_setup repo #####

# Distro defaults first. CachyOS ships its greeting (fastfetch), eza aliases,
# the `done` plugin and a ~/.fish_profile hook in here; other distros don't
# have this file, so it's optional.
if test -f /usr/share/cachyos-fish-config/cachyos-config.fish
    source /usr/share/cachyos-fish-config/cachyos-config.fish
end

# If you come from bash you might have to change your $PATH.
fish_add_path $HOME/.local/bin /usr/local/bin

# Custom fish config based on machine type
# -------------------------------------
# Resolve this file's real location (it is symlinked into ~/.config/fish), so
# that the OS-specific file can be sourced straight out of the repo checkout.
# `path resolve` only normalizes paths, it does not follow symlinks, hence the
# readlink walk (same approach as zshrc).
set -l source_file (status filename)
while test -L $source_file
    set -l target (readlink $source_file)
    if string match -q -- '/*' $target
        set source_file $target
    else
        set source_file (path dirname $source_file)/$target
    end
end
set -l repodir (path dirname (path dirname (path resolve $source_file)))
set -l machine_type linux
if test (uname) = Darwin
    set machine_type macos
end
source $repodir/$machine_type/fish/config.fish

# pyenv setup
set -gx PYENV_ROOT $HOME/.pyenv
test -d $PYENV_ROOT/bin; and fish_add_path $PYENV_ROOT/bin
# pyenv init emits fish syntax when PYENV_SHELL=fish, so pipe it straight in.
if command -q pyenv
    pyenv init - | source
end

set -gx ANSIBLE_VAULT_PASSWORD_FILE $HOME/.vault_pass
set -gx ANSIBLE_NOCOWS 1

set -gx EDITOR vim

# Starship settings
# NOTE: FOR SHELL STARTUP PERFORMANCE, MAKE SURE THIS LINE IS ALWAYS LAST
if command -q starship
    starship init fish | source
end
