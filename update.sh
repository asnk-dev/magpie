#!/usr/bin/env bash
# Pins package.nix to the newest upstream release tag and prints the tag; prints nothing when current.
set -euo pipefail
cd "$(dirname "$0")"

upstream=https://github.com/yetone/magpie
fake_hash=sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=

tag="$(git ls-remote --tags --refs "$upstream" | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n1)"
rev="$(git ls-remote "$upstream" "refs/tags/$tag" "refs/tags/$tag^{}" | tail -n1 | cut -f1)"
current="$(sed -n 's/^ *rev = "\([0-9a-f]*\)";$/\1/p' package.nix)"
[ "$rev" != "$current" ] || exit 0

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" fetch -q --depth=1 "$upstream" "$rev"
date="$(git -C "$tmp" log -1 --format=%cs FETCH_HEAD)"
hash="$(nix hash convert --hash-algo sha256 --to sri "$(nix-prefetch-url --unpack "$upstream/archive/$rev.tar.gz" 2>/dev/null)")"

sed -i \
  -e "s|^\( *version = \)\"[^\"]*\";|\1\"unstable-$date\";|" \
  -e "s|^\( *rev = \)\"[0-9a-f]*\";|\1\"$rev\";|" \
  -e "s|^\( *hash = \)\"[^\"]*\";|\1\"$hash\";|" \
  -e "s|^\( *vendorHash = \)\"[^\"]*\";|\1\"$fake_hash\";|" \
  -e "s|\"-X main.version=[0-9a-f]*\"|\"-X main.version=${rev:0:7}\"|" \
  package.nix

vendor_hash="$(nix build --no-link .#magpie-cli.goModules 2>&1 | sed -n 's/^ *got: *//p' || true)"
[ -n "$vendor_hash" ] || { echo "could not determine vendorHash for $tag" >&2; exit 1; }
sed -i "s|$fake_hash|$vendor_hash|" package.nix

echo "$tag"
