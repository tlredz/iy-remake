#!/usr/bin/env bash
# build.bash (dexPlusPlus): updates the Roblox data that Dex++ uses. build-scripts.bash runs it before it builds
# backups/scripts, so each build has the current version. It can also be run by hand:
#   ./build.bash           updates the files only when the Roblox version changed
#   ./build.bash --force   downloads everything again, even when the version did not change
#
# the three files are the ones main.luau requires, and build-scripts.bash bundles them into dexPlusPlus.luau:
#   RobloxVersion.luau   return "version-..."
#   RobloxAPI.luau       return [[<API dump, JSON>]]
#   RobloxRMD.luau       return [[<ReflectionMetadata, XML>]]
#
# where the data comes from. the first source that gives valid data is used:
#   version    clientsettings.roblox.com (WindowsStudio64, LIVE), then setup.roblox.com/versionQTStudio
#   API dump   setup.roblox.com/<version>-API-Dump.json, then the Roblox-Client-Tracker repo (roblox branch)
#   RMD        the Roblox-Client-Tracker repo (roblox branch), then its CloneTrooper1019 copy
#
# a file is only replaced after all of the new data passed the checks. when something fails, the old files stay as
# they are and the exit code is 1, so build-scripts.bash reports it as failed and still builds the other scripts.
#
# needs curl (or wget)

set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION_FILE="$DIR/RobloxVersion.luau"
API_FILE="$DIR/RobloxAPI.luau"
RMD_FILE="$DIR/RobloxRMD.luau"

CLIENT_TRACKER="https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox"
CLIENT_TRACKER_COPY="https://raw.githubusercontent.com/CloneTrooper1019/Roblox-Client-Tracker/roblox"

# a download smaller than this (bytes) is never used: an error page is far smaller than the real files
MIN_BYTES=10000

FORCE=0
case "${1:-}" in
	"") ;;
	--force) FORCE=1 ;;
	*) echo "usage: build.bash [--force]" >&2; exit 2 ;;
esac

if command -v curl >/dev/null 2>&1; then
	download() { curl -fsSL --retry 2 --connect-timeout 30 --max-time 600 -o "$2" "$1"; }
elif command -v wget >/dev/null 2>&1; then
	download() { wget -q -T 30 -O "$2" "$1"; }
else
	echo "curl or wget is needed to download the Roblox data" >&2
	exit 1
fi

TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

is_big_enough() {
	[ "$(wc -c < "$1")" -ge "$MIN_BYTES" ]
}

is_api_dump() {
	is_big_enough "$1" && head -n 1 "$1" | grep -q '^[[:space:]]*{' && grep -q '"Classes"' "$1"
}

is_rmd() {
	is_big_enough "$1" && grep -q '<roblox' "$1" && grep -q 'ReflectionMetadataClasses' "$1"
}

# prints the LIVE Studio version, e.g. version-8d7a1009c17e4ff8. prints nothing when no source gives one
get_version() {
	local found=""

	if download "https://clientsettings.roblox.com/v2/client-version/WindowsStudio64/channel/LIVE" "$TMP/client-version.json"; then
		found="$(grep -oE '"clientVersionUpload"[[:space:]]*:[[:space:]]*"version-[A-Za-z0-9]+"' "$TMP/client-version.json" | grep -oE 'version-[A-Za-z0-9]+' | head -n 1)"
	fi

	if [[ ! "$found" =~ ^version-[A-Za-z0-9]+$ ]] && download "https://setup.roblox.com/versionQTStudio" "$TMP/version.txt"; then
		found="$(tr -d '[:space:]' < "$TMP/version.txt")"
	fi

	if [[ "$found" =~ ^version-[A-Za-z0-9]+$ ]]; then
		echo "$found"
	fi
}

# prints the version in RobloxVersion.luau
current_version() {
	[ -f "$VERSION_FILE" ] && sed -n 's/^return "\(.*\)"[[:space:]]*$/\1/p' "$VERSION_FILE" | head -n 1
}

# downloads the first url that gives data passing <check> into <out>
fetch_first() {
	local out="$1" check="$2" url
	shift 2

	for url in "$@"; do
		if download "$url" "$out" && "$check" "$out"; then
			echo "  from $url"
			return 0
		fi
		echo "  not usable: $url"
	done

	return 1
}

# writes <out> as a Lua module that returns the text of <in> in a long string: return [[...]]
# when the text has ]] in it, the brackets get = signs, so the text never closes the string early
write_module() {
	local in="$1" out="$2" eq=""

	while grep -Fq "]$eq]" "$in"; do
		eq="$eq="
	done

	{
		printf 'return [%s[' "$eq"
		cat "$in"
		printf ']%s]\n' "$eq"
	} > "$out"
}

VERSION="$(get_version)"
if [ -z "$VERSION" ]; then
	echo "FAILED: could not read the Roblox version (clientsettings.roblox.com and setup.roblox.com gave none). nothing was changed" >&2
	exit 1
fi

CURRENT="$(current_version)"
if [ "$FORCE" -eq 0 ] && [ "$VERSION" = "$CURRENT" ] && [ -f "$API_FILE" ] && [ -f "$RMD_FILE" ]; then
	echo "Roblox $VERSION: already up to date"
	exit 0
fi

echo "Roblox version: ${CURRENT:-none} -> $VERSION"

echo "API dump:"
if ! fetch_first "$TMP/API-Dump.json" is_api_dump \
	"https://setup.roblox.com/$VERSION-API-Dump.json" \
	"$CLIENT_TRACKER/API-Dump.json"; then
	echo "FAILED: could not download the API dump. nothing was changed" >&2
	exit 1
fi

echo "reflection metadata (RMD):"
if ! fetch_first "$TMP/ReflectionMetadata.xml" is_rmd \
	"$CLIENT_TRACKER/ReflectionMetadata.xml" \
	"$CLIENT_TRACKER_COPY/ReflectionMetadata.xml"; then
	echo "FAILED: could not download the RMD. nothing was changed" >&2
	exit 1
fi

write_module "$TMP/API-Dump.json" "$TMP/RobloxAPI.luau"
write_module "$TMP/ReflectionMetadata.xml" "$TMP/RobloxRMD.luau"
printf 'return "%s"\n' "$VERSION" > "$TMP/RobloxVersion.luau"

if ! { mv -f "$TMP/RobloxAPI.luau" "$API_FILE" && mv -f "$TMP/RobloxRMD.luau" "$RMD_FILE" && mv -f "$TMP/RobloxVersion.luau" "$VERSION_FILE"; }; then
	echo "FAILED: could not write the files" >&2
	exit 1
fi

echo "updated RobloxVersion.luau, RobloxAPI.luau ($(wc -c < "$API_FILE") bytes), RobloxRMD.luau ($(wc -c < "$RMD_FILE") bytes)"
