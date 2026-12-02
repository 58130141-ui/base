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

# --- 8) diff-cover 矩阵 ---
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
echo "$out" | grep -qE 'ERROR:.*JaCoCo|ERROR:.*diff branch cover' || failf "diff-cover no jacoco: expected ERROR (got: $out)"
# --strict + 假 base → ERROR（非 exit 0）
out="$(bash "$DIFF" --strict --base deadbeefdeadbeefdeadbeefdeadbeefdeadbeef --min 70 "$dc" 2>&1 || true)"
echo "$out" | grep -q 'no merge-base' || failf "strict: expected no merge-base ERROR (got: $out)"
okf "diff-cover empty + missing jacoco + strict"

# 8b) 达标通过（分支全覆盖）/ 低于阈值
mkdir -p "$dc/apps/api/target/site/jacoco"
cat > "$dc/apps/api/target/site/jacoco/jacoco.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">
<report name="t">
  <package name="com/ex">
    <sourcefile name="A.java">
      <line nr="1" mi="0" ci="5" mb="0" cb="2"/>
    </sourcefile>
  </package>
</report>
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --jacoco "$dc/apps/api/target/site/jacoco/jacoco.xml" "$dc" 2>&1 || true)"
echo "$out" | grep -q 'OK: diff cover meets threshold' || failf "diff-cover pass: expected OK (got: $out)"
# 半覆盖分支 → 低于 70%
cat > "$dc/apps/api/target/site/jacoco/jacoco.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">
<report name="t">
  <package name="com/ex">
    <sourcefile name="A.java">
      <line nr="1" mi="0" ci="5" mb="2" cb="0"/>
    </sourcefile>
  </package>
</report>
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --jacoco "$dc/apps/api/target/site/jacoco/jacoco.xml" "$dc" 2>&1 || true)"
echo "$out" | grep -q 'ERROR: diff branch cover' || failf "diff-cover below: expected ERROR (got: $out)"
okf "diff-cover pass + below threshold"

# 8c) 仅注释变更 → OK（JaCoCo 在但无可执行命中）
printf 'class A { int x() { return 2; } }\n// comment only\n' > "$dc/apps/api/src/main/java/com/ex/A.java"
git -C "$dc" add -A && git -C "$dc" commit -qm comment
# jacoco only knows line 1; new line 2 is comment → no_data only for line 2; line 1 unchanged in this commit's new lines...
# Actually whole file may show as changed. Use a commit that only adds comment line after line with coverage:
# reset: make jacoco cover line 1; diff only adds line 2 comment — line 2 not in jacoco → measured may be 0 if line1 not in diff hunk as new
out="$(bash "$DIFF" --base HEAD~1 --min 70 --jacoco "$dc/apps/api/target/site/jacoco/jacoco.xml" "$dc" 2>&1 || true)"
echo "$out" | grep -qE 'OK:|no measurable' || failf "diff-cover comment: expected OK (got: $out)"
okf "diff-cover comment-only"

# 8d) Web 无 LCOV → ERROR（硬闸）；有 LCOV → OK
mkdir -p "$dc/apps/web/src"
git -C "$dc" checkout -q --orphan webonly
git -C "$dc" rm -rfq . 2>/dev/null || true
mkdir -p "$dc/apps/web/src"
printf 'export const n = 1\n' > "$dc/apps/web/src/a.ts"
git -C "$dc" add -A && git -C "$dc" commit -qm w0
printf 'export const n = 2\n' > "$dc/apps/web/src/a.ts"
git -C "$dc" add -A && git -C "$dc" commit -qm w1
out="$(bash "$DIFF" --base HEAD~1 --min 70 "$dc" 2>&1 || true)"
echo "$out" | grep -qE 'ERROR:.*lcov|ERROR:.*LCOV|ERROR:.*web' || failf "web no-lcov: expected ERROR (got: $out)"
mkdir -p "$dc/apps/web/coverage"
# SF path as repo-relative
cat > "$dc/apps/web/coverage/lcov.info" <<EOF
SF:apps/web/src/a.ts
DA:1,1
end_of_record
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --lcov "$dc/apps/web/coverage/lcov.info" "$dc" 2>&1 || true)"
echo "$out" | grep -q 'OK: diff cover meets threshold' || failf "web lcov: expected OK (got: $out)"
okf "diff-cover web no-lcov ERROR + lcov OK"

# 8e) src/ 布局被认作产品路径
srcp="$tmpdir/srcproj"
mkdir -p "$srcp/src/main/java/com/ex"
git -C "$srcp" init -q
git -C "$srcp" config user.email "t@example.com"
git -C "$srcp" config user.name "t"
printf 'class B { int y(){return 1;} }\n' > "$srcp/src/main/java/com/ex/B.java"
git -C "$srcp" add -A && git -C "$srcp" commit -qm s0
printf 'class B { int y(){return 2;} }\n' > "$srcp/src/main/java/com/ex/B.java"
git -C "$srcp" add -A && git -C "$srcp" commit -qm s1
out="$(bash "$DIFF" --base HEAD~1 --min 70 "$srcp" 2>&1 || true)"
echo "$out" | grep -q 'product_changed_lines: [1-9]' || failf "src/ layout: expected product changes (got: $out)"
okf "diff-cover src/ layout"

# 8f) 混合变更 fail-closed：有 Web LCOV 但无 JaCoCo → 必须失败
mix="$tmpdir/mixed"
mkdir -p "$mix/apps/api/src/main/java/com/ex" "$mix/apps/web/src" "$mix/apps/web/coverage"
git -C "$mix" init -q
git -C "$mix" config user.email "t@example.com"
git -C "$mix" config user.name "t"
printf 'class A { int x(){return 1;} }\n' > "$mix/apps/api/src/main/java/com/ex/A.java"
printf 'export const n = 1\n' > "$mix/apps/web/src/a.ts"
git -C "$mix" add -A && git -C "$mix" commit -qm m0
printf 'class A { int x(){return 2;} }\n' > "$mix/apps/api/src/main/java/com/ex/A.java"
printf 'export const n = 2\n' > "$mix/apps/web/src/a.ts"
git -C "$mix" add -A && git -C "$mix" commit -qm m1
cat > "$mix/apps/web/coverage/lcov.info" <<'EOF'
SF:apps/web/src/a.ts
DA:1,1
end_of_record
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --lcov "$mix/apps/web/coverage/lcov.info" "$mix" 2>&1 || true)"
echo "$out" | grep -qE 'ERROR:.*JaCoCo' || failf "mixed java-missing: expected JaCoCo ERROR (got: $out)"
# 对称：有 JaCoCo 无 LCOV（删 lcov，给 jacoco）
mkdir -p "$mix/apps/api/target/site/jacoco"
cat > "$mix/apps/api/target/site/jacoco/jacoco.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">
<report name="t"><package name="com/ex"><sourcefile name="A.java"><line nr="1" mi="0" ci="5" mb="0" cb="2"/></sourcefile></package></report>
EOF
rm -f "$mix/apps/web/coverage/lcov.info"
out="$(bash "$DIFF" --base HEAD~1 --min 70 --jacoco "$mix/apps/api/target/site/jacoco/jacoco.xml" "$mix" 2>&1 || true)"
echo "$out" | grep -qE 'ERROR:.*lcov|ERROR:.*LCOV|ERROR:.*web' || failf "mixed web-missing: expected LCOV ERROR (got: $out)"
okf "diff-cover mixed-facet fail-closed"

# 8g) 类型-only TS：文件在 LCOV 但改动行无 DA → OK
ty="$tmpdir/typeonly"
mkdir -p "$ty/apps/web/src" "$ty/apps/web/coverage"
git -C "$ty" init -q
git -C "$ty" config user.email "t@example.com"
git -C "$ty" config user.name "t"
printf 'export type T = { a: number }\nexport const n = 1\n' > "$ty/apps/web/src/a.ts"
git -C "$ty" add -A && git -C "$ty" commit -qm t0
printf 'export type T = { a: number; b: string }\nexport const n = 1\n' > "$ty/apps/web/src/a.ts"
git -C "$ty" add -A && git -C "$ty" commit -qm t1
cat > "$ty/apps/web/coverage/lcov.info" <<'EOF'
SF:apps/web/src/a.ts
DA:2,1
end_of_record
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --lcov "$ty/apps/web/coverage/lcov.info" "$ty" 2>&1 || true)"
echo "$out" | grep -qE 'OK:|type-only|non-exec' || failf "type-only TS: expected OK (got: $out)"
echo "$out" | grep -qE 'ERROR:' && failf "type-only TS: unexpected ERROR (got: $out)" || true
okf "diff-cover type-only TS"

# 8h) 新文件不在 LCOV，即使另有覆盖行 → ERROR
nu="$tmpdir/newfile"
mkdir -p "$nu/apps/web/src" "$nu/apps/web/coverage"
git -C "$nu" init -q
git -C "$nu" config user.email "t@example.com"
git -C "$nu" config user.name "t"
printf 'export const n = 1\n' > "$nu/apps/web/src/a.ts"
git -C "$nu" add -A && git -C "$nu" commit -qm n0
printf 'export const n = 2\n' > "$nu/apps/web/src/a.ts"
printf 'export const m = 1\n' > "$nu/apps/web/src/b.ts"
git -C "$nu" add -A && git -C "$nu" commit -qm n1
cat > "$nu/apps/web/coverage/lcov.info" <<'EOF'
SF:apps/web/src/a.ts
DA:1,1
end_of_record
EOF
out="$(bash "$DIFF" --base HEAD~1 --min 70 --lcov "$nu/apps/web/coverage/lcov.info" "$nu" 2>&1 || true)"
echo "$out" | grep -qE 'ERROR:.*not present in LCOV|ERROR:.*MISS-FILE|ERROR:.*web' || failf "new file missing: expected ERROR (got: $out)"
okf "diff-cover new-file missing fails"

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: fixtures ($errs)" >&2
  exit 1
fi
echo "OK: fixtures passed"
