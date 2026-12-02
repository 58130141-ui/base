#!/usr/bin/env bash
# Fixture：临时目录跑 link-to-project → 引导文件齐全 + sync 绿
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
tmpdir="$(mktemp -d)"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT

bash "$ROOT/scripts/link-to-project.sh" "$tmpdir" >/dev/null

required=(
  AGENTS.md
  .cursor/rules/base-governance.mdc
  .cursor/rules/base-test-gates.mdc
  .github/pull_request_template.md
  docs/forbidden-patterns.md
  docs/base-warn-baseline.txt
  .github/workflows/base-gates.yml
  docs/exemptions.md
  .gitleaks.toml
)
for r in "${required[@]}"; do
  [[ -f "$tmpdir/$r" ]] || { echo "FAIL: missing $r after link-to-project"; exit 1; }
done

echo "OK: link-seed fixture (9 guide files + sync)"