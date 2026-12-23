#!/usr/bin/env bash
set -euo pipefail

./update-t3code.sh
nix flake update && nixos-rebuild switch --flake .#home-desktop --sudo