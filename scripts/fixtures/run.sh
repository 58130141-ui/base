#!/usr/bin/env bash
# Fixture 回归：豁免过期必 WARN；无版本头 TestCase 必 WARN。
# 用法: bash scripts/fixtures/run.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ART="$ROOT/scripts/check-test-artifacts.sh"
errs=0

tmpdir="$(mktemp -d)"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT

mkdir -p "$tmpdir/docs/Demo"
cp "$ROOT/scripts/fixtures/exemptions-expired.md" "$tmpdir/docs/exemptions.md"
# no version header
printf '# Demo TestCase\n\n## 1\n' > "$tmpdir/docs/Demo/TestCase.md"

out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out"

echo "$out" | grep -q 'EX-001 expired' || { echo "FAIL: expected expired exemption WARN"; errs=$((errs+1)); }
echo "$out" | grep -q 'missing Base version header' || { echo "FAIL: expected missing header WARN"; errs=$((errs+1)); }

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: fixtures ($errs)" >&2
  exit 1
fi
echo "OK: fixtures passed"
