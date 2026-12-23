#!/usr/bin/env bash
# Point modules/home-manager/t3code/source.json at T3 Code's latest stable release.
# Reads upstream's latest-linux.yml (stable only, no API token needed) and checks
# the downloaded AppImage against its sha512 before writing the new hash.
set -euo pipefail

cd "$(dirname "$0")"
json=modules/home-manager/t3code/source.json
base=https://github.com/pingdotgg/t3code/releases

manifest=$(curl -fsSL "$base/latest/download/latest-linux.yml")
version=$(sed -n 's/^version: *//p' <<<"$manifest")
sha512=$(sed -n 's/^sha512: *//p' <<<"$manifest")
current=$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$json")

if [[ "$version" == "$current" ]]; then
  echo "t3code is up to date ($current)"
  exit 0
fi

url="$base/download/v$version/T3-Code-x86_64.AppImage"
echo "t3code: $current -> $version"
path=$(nix store prefetch-file --json "$url" | sed -n 's/.*"storePath":"\([^"]*\)".*/\1/p')

if [[ "$(nix hash file --type sha512 --base64 "$path")" != "$sha512" ]]; then
  echo "error: AppImage sha512 does not match latest-linux.yml" >&2
  exit 1
fi

hash=$(nix hash file --type sha256 --sri "$path")
printf '{\n  "version": "%s",\n  "hash": "%s"\n}\n' "$version" "$hash" >"$json"
echo "updated $json"
