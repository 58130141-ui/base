#!/usr/bin/env bash
# 抽查业务工程测试制品（启发式）。
# 用法:
#   check-test-artifacts.sh [/path/to/project]
#   check-test-artifacts.sh --strict [/path/to/project]          # PR：禁止新增指纹
#   check-test-artifacts.sh --exact [/path/to/project]           # 主干：集合必须与基线相等
#   check-test-artifacts.sh --update-baseline [/path/to/project] # 写入指纹基线（含缺头 WARN）
#   check-test-artifacts.sh --require-headers [/path/to/project] # 与默认相同：缺头始终 WARN；保留兼容
#
# 推荐组合:
#   冻结：--update-baseline --require-headers
#   PR：  --strict --require-headers
#   主干：--exact --require-headers
#
# 基线文件 docs/base-warn-baseline.txt：每行一条 WARN 指纹（相对路径规范化后排序去重）。
# --strict：不得有基线之外的新增指纹（修掉的旧指纹仍留在基线时不报警——主干请用 --exact 或发版重算）。
# --exact：当前集合必须与基线完全一致（修掉后须 --update-baseline 缩小）。
# --update-baseline：用当前指纹集合覆写基线（抬高/换集须在 PR 写明理由；发版宜重算且只允许缩小）。
set -euo pipefail

STRICT=0
EXACT=0
UPDATE_BASELINE=0
REQUIRE_HEADERS=0
PROJECT=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --strict) STRICT=1; shift ;;
    --exact) EXACT=1; shift ;;
    --update-baseline) UPDATE_BASELINE=1; shift ;;
    --require-headers) REQUIRE_HEADERS=1; shift ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) PROJECT="$1"; shift ;;
  esac
done
PROJECT="$(cd "${PROJECT:-.}" && pwd)"

errs=0
warns=0
WARN_FPS=()

relpath() {
  local f="$1"
  echo "${f#"$PROJECT"/}"
}

warn() {
  local msg="$1"
  echo "WARN: $msg" >&2
  WARN_FPS+=("$msg")
  warns=$((warns + 1))
}
fail() { echo "ERROR: $*" >&2; errs=$((errs + 1)); }

fingerprint_stream() {
  if [[ ${#WARN_FPS[@]} -eq 0 ]]; then
    return 0
  fi
  printf '%s\n' "${WARN_FPS[@]}" | sed "s|$PROJECT/||g" | sed 's|^/||' | sort -u
}

has_version_header() {
  local tc="$1"
  grep -qE '已同步 Base[[:space:]`]*[0-9]+\.[0-9]+\.[0-9]+' "$tc" \
    || grep -qE '<!--[[:space:]]*base-sync:.*bundle=[0-9]+\.[0-9]+\.[0-9]+' "$tc"
}

# 「未自动化」节：须出现该词（表可写「无」；禁止整节删除，见 stub）
has_unautomated_section() {
  local tc="$1"
  grep -qE '未自动化' "$tc"
}

# 缺版本头：始终 WARN（与「头强制」口径一致）；--require-headers/--strict/--exact/--update-baseline 均采集进指纹
if [[ -d "$PROJECT/docs" ]]; then
  while IFS= read -r tc; do
    [[ -z "$tc" ]] && continue
    rel="$(relpath "$tc")"
    if ! has_version_header "$tc"; then
      warn "$rel: missing Base version header (须含「已同步 Base x.y.z（04=…）」或 <!-- base-sync: bundle=… 04=… -->；04 §4 / §2.6.4)"
    fi
    if ! grep -qE '主链路|链路 ID|ML-' "$tc"; then
      warn "$rel: missing 主链路 / 链路 ID table hint (04 §4.1)"
    fi
    if ! has_unautomated_section "$tc"; then
      warn "$rel: missing 「未自动化」登记表（无事项亦须保留表并写「无」；禁止删节；04 §2.6.4）"
    fi
    if ! grep -qE '判定表|等价类|状态 × 动作|不变量|§2\.6|用例设计' "$tc"; then
      warn "$rel: missing 设计产物 / §2.6 section hint"
    fi
  done < <(find "$PROJECT/docs" -name 'TestCase.md' 2>/dev/null)
else
  warn "no docs/ directory (skip TestCase structure checks)"
fi

# 扫根：apps/ 与 modules/（若存在）；排除 node_modules / target / dist / build；不做 head 截断
collect_scan_roots() {
  local roots=()
  [[ -d "$PROJECT/apps" ]] && roots+=("$PROJECT/apps")
  [[ -d "$PROJECT/modules" ]] && roots+=("$PROJECT/modules")
  # 兼容无 apps 的扁平仓
  if [[ ${#roots[@]} -eq 0 && -d "$PROJECT/src" ]]; then
    roots+=("$PROJECT/src")
  fi
  # set -u 下空数组 "${roots[@]}" 会炸
  if [[ ${#roots[@]} -gt 0 ]]; then
    printf '%s\n' "${roots[@]}"
  fi
}

SCAN_ROOTS=()
while IFS= read -r r; do
  [[ -n "$r" ]] && SCAN_ROOTS+=("$r")
done < <(collect_scan_roots)

if [[ ${#SCAN_ROOTS[@]} -gt 0 ]]; then
  PRUNE=(-path '*/node_modules/*' -o -path '*/target/*' -o -path '*/dist/*' -o -path '*/build/*' -o -path '*/.git/*')
  # 校验「覆盖：」行格式（全量，不截断）
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    file="${line%%:*}"
    text="${line#*:}"
    if [[ "$text" =~ ^[0-9]+:(.*)$ ]]; then
      text="${BASH_REMATCH[1]}"
    fi
    if ! echo "$text" | grep -qE '覆盖：[[:space:]]*(TC-|无对应业务用例|Base[[:space:]])'; then
      fail "$(relpath "$file"): bad 覆盖： line → $text"
    fi
  done < <(
    for root in "${SCAN_ROOTS[@]}"; do
      grep -RIn --include='*.ts' --include='*.tsx' --include='*.java' --include='*.kt' \
        --exclude-dir=node_modules --exclude-dir=target --exclude-dir=dist --exclude-dir=build \
        '覆盖：' "$root" 2>/dev/null || true
    done
  )

  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if ! grep -q '覆盖：' "$f"; then
      warn "$(relpath "$f"): test file has no 覆盖： marker (04 §2.6.4)"
    fi
  done < <(
    for root in "${SCAN_ROOTS[@]}"; do
      find "$root" \( "${PRUNE[@]}" \) -prune -o \
        \( -name '*.test.ts' -o -name '*.test.tsx' -o -name '*Test.java' -o -name '*Tests.java' \) -type f -print 2>/dev/null || true
    done
  )
else
  warn "no apps/|modules/|src scan roots; skip 覆盖： checks"
fi

# Exemptions: markdown table with leading '|' → awk $1 empty; template 编号=$2 … 有效期=$9
EXEMPT="$PROJECT/docs/exemptions.md"
if [[ -f "$EXEMPT" ]]; then
  today="$(date +%Y-%m-%d)"
  cols="$(awk -F'|' '
    /有效期/ && /编号/ {
      for (i = 1; i <= NF; i++) {
        g = $i; gsub(/[[:space:]]/, "", g);
        if (g ~ /编号/) idc = i;
        if (g ~ /有效期/) edc = i;
      }
      if (idc && edc) print idc, edc;
      exit
    }' "$EXEMPT")"
  id_col="$(echo "$cols" | awk '{print $1}')"
  exp_col="$(echo "$cols" | awk '{print $2}')"
  [[ -n "$id_col" ]] || id_col=2
  [[ -n "$exp_col" ]] || exp_col=9

  while IFS= read -r line; do
    [[ "$line" == *"|"* ]] || continue
    echo "$line" | grep -qE 'EX-[0-9]+' || continue
    echo "$line" | grep -qE '^\|[[:space:]]*-+' && continue
    echo "$line" | grep -qE '[[:space:]]编号[[:space:]]' && continue
    edate="$(echo "$line" | awk -F'|' -v c="$exp_col" '{gsub(/[[:space:]]/,"",$c); print $c}')"
    [[ "$edate" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || continue
    if [[ "$edate" < "$today" ]]; then
      eid="$(echo "$line" | awk -F'|' -v c="$id_col" '{gsub(/[[:space:]]/,"",$c); print $c}')"
      warn "docs/exemptions.md: ${eid:-EX?} expired on $edate (04 §1)"
    fi
  done < "$EXEMPT"
fi

BASELINE_FILE="$PROJECT/docs/base-warn-baseline.txt"
CUR_FPS="$(mktemp)"
fingerprint_stream > "$CUR_FPS" || true

if [[ "$UPDATE_BASELINE" -eq 1 ]]; then
  mkdir -p "$(dirname "$BASELINE_FILE")"
  cp "$CUR_FPS" "$BASELINE_FILE"
  echo "Wrote fingerprint baseline ($(wc -l < "$BASELINE_FILE" | tr -d ' ') lines) → $BASELINE_FILE"
  echo "NOTE: raising/changing baseline requires PR justification (04 §8；基线只降不升除非说明)"
fi

compare_baseline() {
  local mode="$1"
  if [[ ! -f "$BASELINE_FILE" ]]; then
    echo "ERROR: --$mode requires $BASELINE_FILE (run: check-test-artifacts.sh --update-baseline --require-headers)" >&2
    errs=$((errs + 1))
    return 0
  fi
  if [[ "$(wc -l < "$BASELINE_FILE" | tr -d ' ')" -eq 1 ]] && grep -Eq '^[0-9]+$' "$BASELINE_FILE"; then
    echo "ERROR: legacy numeric baseline detected; re-run --update-baseline to fingerprint format" >&2
    errs=$((errs + 1))
    return 0
  fi
  FP_CUR="$(mktemp)"
  FP_BASE="$(mktemp)"
  sort -u "$CUR_FPS" > "$FP_CUR"
  # ignore comment/empty lines in baseline
  grep -vE '^[[:space:]]*(#|$)' "$BASELINE_FILE" | sort -u > "$FP_BASE" || true
  added="$(comm -13 "$FP_BASE" "$FP_CUR" || true)"
  removed="$(comm -23 "$FP_BASE" "$FP_CUR" || true)"
  if [[ -n "$added" ]]; then
    echo "ERROR: new WARN fingerprints not in baseline:" >&2
    echo "$added" >&2
    errs=$((errs + 1))
  fi
  if [[ "$mode" == "exact" && -n "$removed" ]]; then
    echo "ERROR: --exact: baseline fingerprints missing from current set (re-run --update-baseline to shrink, or restore checks):" >&2
    echo "$removed" >&2
    errs=$((errs + 1))
  fi
  if [[ -z "$added" && ( "$mode" != "exact" || -z "$removed" ) ]]; then
    echo "OK: fingerprint check --$mode ($(wc -l < "$FP_BASE" | tr -d ' ') baseline lines)"
  fi
  rm -f "$FP_CUR" "$FP_BASE"
}

if [[ "$EXACT" -eq 1 ]]; then
  compare_baseline exact
elif [[ "$STRICT" -eq 1 ]]; then
  compare_baseline strict
fi

rm -f "$CUR_FPS"

# silence unused when only --require-headers for compat
: "${REQUIRE_HEADERS}"

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: $errs error(s), $warns warn(s) in $PROJECT" >&2
  exit 1
fi
echo "OK: test artifacts heuristics passed for $PROJECT ($warns warn(s); PR用 --strict，主干用 --exact)"
