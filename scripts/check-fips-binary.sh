#!/usr/bin/env bash
# Checks a FIPS-capable provider binary. Run by the fips build's post hook in .goreleaser.yml.
set -euo pipefail
bin=$(realpath "$1")
cd "$(dirname "$0")/.."
# Repeated from .goreleaser.yml on purpose: a change there must also change this check.
pin=v1.0.0-c2097c7c

info=$(go version -m "$bin")
grep -qxF $'\tbuild\tGOFIPS140='"$pin" <<< "$info" || { echo "$bin was not built with GOFIPS140=$pin" >&2; exit 1; }
grep -qxF $'\tbuild\tCGO_ENABLED=0' <<< "$info" || { echo "$bin was not built with CGO_ENABLED=0" >&2; exit 1; }

# Crypto outside the standard library bypasses the validated module. By path only; other names are left to review.
deps=$(GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go list -deps -f '{{if not .Standard}}{{.ImportPath}}{{end}}' .)
crypto=$(grep crypto <<< "$deps" || true)
[ -z "$crypto" ] || { echo "the FIPS build uses crypto outside the standard library: ${crypto//$'\n'/ }" >&2; exit 1; }

# Each module in the binary must be listed, so a new one is a reviewed decision. A dep line keeps the original path of a replaced module.
have=$(awk '$1 == "dep" {print $2}' <<< "$info" | sort)
listed=$(awk '{sub(/#.*/, "")} NF {print $1}' scripts/fips-modules.txt | sort -u)
added=$(comm -23 <(echo "$have") <(echo "$listed"))
dropped=$(comm -13 <(echo "$have") <(echo "$listed"))
rule='see "Dependencies and the FIPS-Capable Build" in CONTRIBUTING.md'
[ -z "$added" ] || echo "modules in the FIPS build but not in scripts/fips-modules.txt: ${added//$'\n'/ }. Check each one for crypto ($rule), then list it." >&2
[ -z "$dropped" ] || echo "modules in scripts/fips-modules.txt but no longer in the FIPS build: ${dropped//$'\n'/ }. Remove them from the list." >&2
[ -z "$added$dropped" ] || exit 1

# Fails on any known vulnerability in Go or a module the binary uses.
go run golang.org/x/vuln/cmd/govulncheck@v1.10.0 -mode=binary "$bin"
