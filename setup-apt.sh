#!/bin/bash
set -euo pipefail
export LC_ALL=C

source /etc/os-release
if [[ ${ID:-} != debian || ${VERSION_ID:-} != 13 ]] ||
   [[ $(dpkg --print-architecture) != amd64 ]]; then
    echo "Omarchy stable requires Debian 13 on amd64." >&2
    exit 1
fi

base=https://stavytskyi.github.io/omarchy-debian-apt
key=/usr/share/keyrings/omarchy-debian.gpg
source_file=/etc/apt/sources.list.d/omarchy-debian.sources
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT

if command -v wget >/dev/null; then
    downloader=(wget --https-only --quiet -O)
elif command -v curl >/dev/null; then
    downloader=(curl --proto '=https' --proto-redir '=https' -fsSL -o)
else
    echo "Install wget or curl and run the setup again." >&2
    exit 1
fi

"${downloader[@]}" "$temp/omarchy-debian.gpg" "$base/omarchy-debian.gpg"
"${downloader[@]}" "$temp/omarchy.sources" "$base/omarchy.sources"
(
    cd "$temp"
    sha256sum --strict --check <<'SHA256SUMS'
f960b244a5ea4f891dcbe1d8b7fb5166d8ffd0fa1ca3d64f34d510e8865f62b8  omarchy-debian.gpg
93842f08de76acb5102c0e9f8272b0b9f3904aefba90211ed5596f180dab0802  omarchy.sources
SHA256SUMS
)

check_existing() {
    local downloaded=$1 destination=$2
    if [[ -L $destination ]] ||
       { [[ -e $destination ]] && { [[ ! -f $destination ]] || ! cmp -s "$downloaded" "$destination"; }; }; then
        printf 'Review the existing file before replacing it: %s\n' "$destination" >&2
        return 1
    fi
}

check_existing "$temp/omarchy-debian.gpg" "$key"
check_existing "$temp/omarchy.sources" "$source_file"

as_root=()
if (( EUID != 0 )); then
    as_root=(sudo)
fi
if [[ ! -f $key ]]; then
    "${as_root[@]}" install -D -m 0644 "$temp/omarchy-debian.gpg" "$key"
fi
if [[ ! -f $source_file ]]; then
    "${as_root[@]}" install -D -m 0644 "$temp/omarchy.sources" "$source_file"
fi

echo 'Omarchy APT source is configured. Run sudo apt update.'
