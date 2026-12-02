#!/usr/bin/env bash
# Fixture 回归：豁免过期、缺头、未自动化表结构、allow-grow、未钉 tag。
# 用法: bash scripts/fixtures/run.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ART="$ROOT/scripts/check-test-artifacts.sh"
SYNC="$ROOT/scripts/check-base-sync.sh"
errs=0

failf() { echo "FAIL: $*" >&2; errs=$((errs + 1)); }
okf() { echo "OK: $*"; }

tmpdir="$(mktemp -d)"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT

# --- 1) 豁免过期 + 缺版本头 ---
mkdir -p "$tmpdir/docs/Demo"
cp "$ROOT/scripts/fixtures/exemptions-expired.md" "$tmpdir/docs/exemptions.md"
printf '# Demo TestCase\n\n## 1\n' > "$tmpdir/docs/Demo/TestCase.md"
out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out" | grep -q 'EX-001 expired' || failf "expected expired exemption WARN"
echo "$out" | grep -q 'missing Base version header' || failf "expected missing header WARN"
okf "expired + missing header"

# --- 2) 未自动化：NO_HDR（节内无表，正文另有原因/留证表 → 不得吞表） ---
cat > "$tmpdir/docs/Demo/TestCase.md" <<'EOF'
# Demo
<!-- base-sync: bundle=9.9.9 04=9.9.9 -->
> 已同步 Base `9.9.9`（04=`9.9.9`）。用例设计按 Base `04` §2.6。
## 1.1 主链路
| 链路 ID | 步骤 | TC | 层 |
| ML-X-01 | a | TC-1 | 核心 |
## 1.2 未自动化
只有一句话，没有表。
## 2. 用例正文
| TC | 原因 | 留证 | 计划 |
|----|------|------|------|
| TC-1 | 假原因 | 假留证 | 无 |
EOF
out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out" | grep -q '缺表头' || failf "NO_HDR: expected 缺表头 WARN (got: $out)"
okf "NO_HDR"

# --- 3) NO_ROWS ---
cat > "$tmpdir/docs/Demo/TestCase.md" <<'EOF'
# Demo
<!-- base-sync: bundle=9.9.9 04=9.9.9 -->
> 已同步 Base `9.9.9`（04=`9.9.9`）。用例设计按 Base `04` §2.6。
## 1.1 主链路
| 链路 ID | 步骤 | TC | 层 |
| ML-X-01 | a | TC-1 | 核心 |
## 1.2 未自动化
| TC | 原因 | 留证 | 计划补齐 |
|----|------|------|----------|
## 2. 正文
EOF
out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out" | grep -q '无数据行' || failf "NO_ROWS: expected 无数据行 WARN"
okf "NO_ROWS"

# --- 4) BAD_CELLS ---
cat > "$tmpdir/docs/Demo/TestCase.md" <<'EOF'
# Demo
<!-- base-sync: bundle=9.9.9 04=9.9.9 -->
> 已同步 Base `9.9.9`（04=`9.9.9`）。用例设计按 Base `04` §2.6。
## 1.1 主链路
| 链路 ID | 步骤 | TC | 层 |
| ML-X-01 | a | TC-1 | 核心 |
## 1.2 未自动化
| TC | 原因 | 留证 | 计划补齐 |
|----|------|------|----------|
| TC-1 |  |  | 无 |
## 2. 正文
EOF
out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out" | grep -q '原因/留证不得空' || failf "BAD_CELLS: expected 非空 WARN"
okf "BAD_CELLS"

# --- 5) OK_EMPTY（写「无」不得告结构） ---
cat > "$tmpdir/docs/Demo/TestCase.md" <<'EOF'
# Demo
<!-- base-sync: bundle=9.9.9 04=9.9.9 -->
> 已同步 Base `9.9.9`（04=`9.9.9`）。用例设计按 Base `04` §2.6。
## 1.1 主链路
| 链路 ID | 步骤 | TC | 层 |
| ML-X-01 | a | TC-1 | 核心 |
## 1.2 未自动化
| TC | 原因 | 留证 | 计划补齐 |
|----|------|------|----------|
| 无 | — | — | — |
## 2. 正文
EOF
out="$(bash "$ART" "$tmpdir" 2>&1 || true)"
echo "$out" | grep -qE '缺表头|无数据行|原因/留证不得空' && failf "OK_EMPTY: unexpected structure WARN: $out"
okf "OK_EMPTY"

# --- 6) --allow-grow：基线抬高无 flag 须 ERROR ---
grow="$tmpdir/grow"
mkdir -p "$grow/docs"
printf '%s\n' 'old-fp-only' > "$grow/docs/base-warn-baseline.txt"
# 制造 ≥2 WARN：无 TestCase 头等
mkdir -p "$grow/docs/X"
printf '# X\n\n## 1\n' > "$grow/docs/X/TestCase.md"
out="$(bash "$ART" --update-baseline --require-headers "$grow" 2>&1 || true)"
echo "$out" | grep -q 'baseline would grow' || failf "allow-grow: expected grow ERROR without --allow-grow"
out2="$(bash "$ART" --update-baseline --allow-grow --require-headers "$grow" 2>&1 || true)"
echo "$out2" | grep -q 'Wrote fingerprint baseline' || failf "allow-grow: expected write with --allow-grow"
okf "allow-grow"

# --- 7) 检出 Base 未钉 tag → sync ERROR ---
wfdir="$tmpdir/wfproj"
mkdir -p "$wfdir/.github/workflows" "$wfdir/.cursor/rules"
printf '%s\n' '<!-- base-sync: bundle=1.42.0 04=1.39.0 -->' '# A' 'bundle `'"$(tr -d '[:space:]' < "$ROOT/VERSION")"'`' "04=\`$(grep -Eo '04=[0-9.]+' "$ROOT/04.Test Constraints.md" | head -1 | cut -d= -f2)\`" > "$wfdir/AGENTS.md"
# minimal version-bearing files for sync
VER="$(tr -d '[:space:]' < "$ROOT/VERSION")"
DOC04="$(bash -c "source '$ROOT/scripts/lib-base-meta.sh'; extract_base_doc04 '$ROOT/04.Test Constraints.md'")"
cat > "$wfdir/AGENTS.md" <<EOF
<!-- base-sync: bundle=${VER} 04=${DOC04} -->
# AGENTS
当前同步的 Base 版本（bundle）：\`${VER}\`。04=\`${DOC04}\`
EOF
cat > "$wfdir/.cursor/rules/base-governance.mdc" <<EOF
<!-- base-sync: bundle=${VER} 04=${DOC04} -->
依赖 Base \`${VER}\`
EOF
cat > "$wfdir/.github/workflows/base-gates.yml" <<'EOF'
name: base-gates
jobs:
  base-sync:
    steps:
      - uses: actions/checkout@v4
        with:
          repository: owner/base
          path: base
          ref: main
EOF
out="$(bash "$SYNC" --require-headers "$wfdir" 2>&1 || true)"
echo "$out" | grep -qE 'no refs/tags|未钉|must.*tag|ERROR:.*refs/tags' || failf "untagged Base checkout: expected ERROR (got: $out)"
okf "untagged Base checkout ERROR"

# --- 8) diff-cover：无产品变更 → OK；有 Java 变更无 JaCoCo → ERROR ---
DIFF="$ROOT/scripts/check-diff-coverage.sh"
dc="$tmpdir/diffcover"
mkdir -p "$dc/apps/api/src/main/java/com/ex"
git -C "$dc" init -q
git -C "$dc" config user.email "t@example.com"
git -C "$dc" config user.name "t"
printf 'class A { int x() { return 1; } }\n' > "$dc/apps/api/src/main/java/com/ex/A.java"
git -C "$dc" add -A && git -C "$dc" commit -qm init
out="$(bash "$DIFF" --base HEAD --min 70 "$dc" 2>&1 || true)"
echo "$out" | grep -q 'no product source line changes' || failf "diff-cover empty: expected N/A OK (got: $out)"
printf 'class A { int x() { return 2; } }\n' > "$dc/apps/api/src/main/java/com/ex/A.java"
git -C "$dc" add -A && git -C "$dc" commit -qm change
out="$(bash "$DIFF" --base HEAD~1 --min 70 "$dc" 2>&1 || true)"
echo "$out" | grep -qE 'ERROR:.*JaCoCo|ERROR:.*diff line cover' || failf "diff-cover no jacoco: expected ERROR (got: $out)"
okf "diff-cover empty + missing jacoco"

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: fixtures ($errs)" >&2
  exit 1
fi
echo "OK: fixtures passed"
