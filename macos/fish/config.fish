# mac specific settings

# solarized colors for ls
set -gx LSCOLORS exfxfeaeBxxehehbadacea

# Homebrew CA bundle; only set on macOS, where that path actually exists.
# On Linux a bad NODE_EXTRA_CA_CERTS path makes node fail at startup.
set -gx NODE_EXTRA_CA_CERTS /opt/homebrew/etc/ca-certificates/cert.pem

alias ls "ls -G"
alias ll "ls -haltG"
