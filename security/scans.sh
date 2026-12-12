#!/usr/bin/env bash
set -u
mkdir -p .security-scan
record() {
  local name="$1"; shift
  timeout 180 "$@" > ".security-scan/$name.json" 2> ".security-scan/$name.log"
  printf '%s\n' "$?" > ".security-scan/$name.exit"
}
record semgrep docker run --rm -v "$PWD:/src:ro" semgrep/semgrep:1.146.0 semgrep scan --config "p/security-audit" --metrics off --json --exclude public --exclude node_modules --exclude .security-scan /src &
record trivy docker run --rm -v "$PWD:/src:ro" aquasec/trivy:0.69.3 fs --scanners vuln --format json --skip-dirs /src/qa-tools/node_modules --skip-dirs /src/public /src &
record gitleaks docker run --rm -v "$PWD:/src:ro" ghcr.io/gitleaks/gitleaks:v8.30.0 git /src --redact=100 --report-format json --report-path /dev/stdout &
record npm npm audit --prefix qa-tools --json &
wait