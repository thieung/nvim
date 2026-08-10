#!/usr/bin/env bash
set -euo pipefail

printf '%s\n' "This nested installer is disabled." >&2
printf '%s\n' "Use the parent dotfiles repository to stow Neovim and manage global tools." >&2
exit 1
