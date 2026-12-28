#!/usr/bin/env bash
set -euo pipefail

semver='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
die() {
	echo "$*" >&2
	exit 1
}

check() {
	local version
	version=$(awk -F'"' '/^    version:/ {print $2}' "$1")
	[[ $version =~ $semver ]] || die "Expected X.Y.Z in package.blood"
	[[ $(awk -F'"' '/^priv const VERSION:/ {print $2}' "$2") == "$version" ]] ||
		die "src/main.blood VERSION disagrees with package.blood ($version)"
	echo "$version"
}

version=$(check package.blood src/main.blood)
if (($# == 0)); then
	echo "$version"
	exit
fi

[[ $# == 1 && $1 =~ $semver ]] || die "Usage: bash scripts/version.sh [X.Y.Z]"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed "/^    version:/s/\"[0-9.]*\"/\"$1\"/" package.blood >"$tmp/package"
sed "/^priv const VERSION:/s/\"[0-9.]*\"/\"$1\"/" src/main.blood >"$tmp/main"
[[ $(check "$tmp/package" "$tmp/main") == "$1" ]] || die "Could not update both version fields"
[[ -w package.blood && -w src/main.blood ]] || die "Both version files must be writable"
cp "$tmp/package" package.blood
cp "$tmp/main" src/main.blood
