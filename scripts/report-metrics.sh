#!/usr/bin/env bash
# 业务仓 §10 最小取数（半自动）。用法: report-metrics.sh [业务仓根]
# 输出可粘贴 templates/quality-review.md；不代替人工逃逸/豁免统计。
set -euo pipefail

ROOT="${1:-.}"
ROOT="$(cd "$ROOT" && pwd)"

echo "## report-metrics ($(date -u +%Y-%m-%dT%H:%MZ))"
echo "root: $ROOT"
echo

baseline="$ROOT/docs/base-warn-baseline.txt"
if [[ -f "$baseline" ]]; then
  # 忽略空行与注释
  warn_n="$(grep -cEv '^\s*(#|$)' "$baseline" || true)"
  echo "WARN_fingerprint_lines: $warn_n  ($baseline)"
else
  echo "WARN_fingerprint_lines: (missing $baseline)"
fi

# 覆盖： 粗计（测试树内）
cover_n=0
if command -v rg >/dev/null 2>&1; then
  cover_n="$(rg -l --glob '*.{ts,tsx,js,jsx,java}' '覆盖：' "$ROOT" 2>/dev/null | wc -l | tr -d ' ')"
else
  cover_n="$(grep -rl '覆盖：' "$ROOT" --include='*.ts' --include='*.tsx' --include='*.java' 2>/dev/null | wc -l | tr -d ' ' || true)"
fi
echo "files_with_覆盖_marker: ${cover_n:-0}"

# 未自动化表：含该标题的 TestCase
una_n=0
if command -v rg >/dev/null 2>&1; then
  una_n="$(rg -l '未自动化' "$ROOT"/docs --glob '**/TestCase.md' 2>/dev/null | wc -l | tr -d ' ' || true)"
else
  una_n="$(grep -rl '未自动化' "$ROOT"/docs --include='TestCase.md' 2>/dev/null | wc -l | tr -d ' ' || true)"
fi
echo "TestCase_files_mentioning_未自动化: ${una_n:-0}"

# 主链路 ID 粗计
ml_n=0
if command -v rg >/dev/null 2>&1; then
  ml_n="$(rg -o --glob '**/TestCase.md' 'ML-[A-Z0-9]+-[0-9]+' "$ROOT"/docs 2>/dev/null | sort -u | wc -l | tr -d ' ' || true)"
else
  ml_n="$(grep -rhoE 'ML-[A-Z0-9]+-[0-9]+' "$ROOT"/docs --include='TestCase.md' 2>/dev/null | sort -u | wc -l | tr -d ' ' || true)"
fi
echo "unique_ML_ids_in_docs: ${ml_n:-0}"

ex="$ROOT/docs/exemptions.md"
if [[ -f "$ex" ]]; then
  # 粗计表格数据行（以 | 开头且非表头分隔）
  ex_n="$(grep -E '^\|.*\|' "$ex" | grep -cvE '^\|\s*-+' || true)"
  echo "exemptions_table_rows_approx: $ex_n  ($ex)"
else
  echo "exemptions_table_rows_approx: (missing $ex)"
fi

echo
echo "NOTE: P0/P1 escape rates, flaky isolation, first-pass gate rate still need manual / CI labels."
