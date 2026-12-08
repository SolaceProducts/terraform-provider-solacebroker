#!/usr/bin/env bash
# Writes the inventory of a FIPS-capable provider binary as Markdown: Go version, crypto module, and every module with
# its version and license. Run by the fips build's post hook in .goreleaser.yml, after check-fips-binary.sh.
# Usage: fips-inventory.sh <binary> <output.md> <is-snapshot>
set -euo pipefail
bin=$(realpath "$1")
out=$(realpath "$(dirname "$2")")/$(basename "$2")
snapshot=$3
cd "$(dirname "$0")/.."
# Repeated from .goreleaser.yml on purpose: a new pin needs its own CMVP certificate checked and named below.
pin=v1.0.0-c2097c7c

info=$(go version -m "$bin")
build() { awk -F'\t' -v k="$1" '$2 == "build" && index($3, k "=") == 1 {print substr($3, length(k) + 2)}' <<< "$info"; }
[ "$(build GOFIPS140)" = "$pin" ] || { echo "$bin was not built with GOFIPS140=$pin" >&2; exit 1; }
go_version=$(head -1 <<< "$info" | sed -E 's/.*: (go[^ ]+).*/\1/')

trap 'rm -f "$out.tmp"' EXIT
{
  echo "# Inventory of $(basename "$bin")"
  echo
  echo "The Go version, build settings, and module versions are from \`go version -m $(basename "$bin")\`; licenses are from \`third-party-licenses.txt\`."
  echo
  echo "## Build"
  echo
  echo "The following table lists the Go version, the cryptographic module, and the settings the binary was built with."
  echo
  echo "| Item | Value |"
  echo "|---|---|"
  echo "| Go | \`$go_version\` |"
  echo "| Cryptographic module | Go Cryptographic Module v1.0.0, a Federal Information Processing Standards (FIPS) 140-3 validated module |"
  echo "| Cryptographic Module Validation Program (CMVP) certificate | [#5247](https://csrc.nist.gov/projects/cryptographic-module-validation-program/certificate/5247) |"
  for k in GOFIPS140 DefaultGODEBUG CGO_ENABLED GOOS GOARCH vcs.revision vcs.modified; do
    value=$(build "$k")
    if [ -n "$value" ]; then
      value="\`$value\`"
    else
      echo "$bin has no $k build setting" >&2
      [ "$snapshot" = true ] || exit 1
      value="Not set"
    fi
    echo "| \`$k\` | $value |"
  done
  echo
  echo "## Third-Party Modules"
  echo
  echo "The following table lists each module in the binary with its version and license. The license texts are in \`third-party-licenses.txt\` in the zip."
  echo
  echo "| Module | Version | License |"
  echo "|---|---|---|"
  # A dep line keeps the original path and version of a replaced module, as third-party-licenses.txt does.
  awk -F'\t' '$2 == "dep" {print $3, $4}' <<< "$info" | while read -r path version; do
    license=$(grep -A2 -xF "$path-$version" third-party-licenses.txt | sed -n 's/^Licensed under //p' || true)
    # Fails only a release: PR builds see version bumps (Dependabot) before the license refresh, which the release requires.
    if [ -z "$license" ]; then
      echo "$path $version is not in third-party-licenses.txt: run make refresh-third-party-licenses" >&2
      [ "$snapshot" = true ] || exit 1
      license="Not in \`third-party-licenses.txt\`"
    fi
    echo "| \`$path\` | \`$version\` | $license |"
  done
} > "$out.tmp"
mv "$out.tmp" "$out"
echo "wrote $out"
