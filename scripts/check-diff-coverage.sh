#!/usr/bin/env bash
# Diff 覆盖率闸门（Base 04 §2.2）：相对 merge-base 的变更可执行行。
# Java/Kotlin：JaCoCo — 有分支点用 cb/(cb+mb)，无分支点退回行覆盖（ci>0）。
# TS/JS：LCOV — 有 BRDA 用分支，否则用 DA 行覆盖。
# 用法：
#   bash ../base/scripts/check-diff-coverage.sh --base <sha> --min 70 --strict .
# 退出码：0=通过或无产品源码变更；1=低于阈值/缺数据/无 merge-base(--strict)；2=用法错误
set -euo pipefail

ROOT="."
BASE_REF=""
MIN=70
JACOCO=""
LCOV=""
FAIL_NO_DATA_JAVA=1
FAIL_NO_DATA_WEB=1
ALLOW_EMPTY=1
STRICT=0

usage() {
  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) BASE_REF="${2:-}"; shift 2 ;;
    --min) MIN="${2:-}"; shift 2 ;;
    --jacoco) JACOCO="${2:-}"; shift 2 ;;
    --lcov) LCOV="${2:-}"; shift 2 ;;
    --allow-missing-java-data) FAIL_NO_DATA_JAVA=0; shift ;;
    --allow-missing-web-lcov) FAIL_NO_DATA_WEB=0; shift ;;
    --no-allow-empty) ALLOW_EMPTY=0; shift ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage ;;
    --) shift; break ;;
    -*)
      echo "unknown option: $1" >&2
      usage
      ;;
    *)
      ROOT="$1"
      shift
      ;;
  esac
done

ROOT="$(cd "$ROOT" && pwd)"
cd "$ROOT"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "ERROR: $ROOT is not a git repo" >&2
  exit 2
fi

if [[ -z "$BASE_REF" ]]; then
  if git rev-parse --verify origin/main >/dev/null 2>&1; then
    BASE_REF="origin/main"
  elif git rev-parse --verify main >/dev/null 2>&1; then
    BASE_REF="main"
  elif git rev-parse --verify origin/master >/dev/null 2>&1; then
    BASE_REF="origin/master"
  else
    BASE_REF="HEAD~1"
  fi
fi

MERGE_BASE="$(git merge-base HEAD "$BASE_REF" 2>/dev/null || true)"
if [[ -z "$MERGE_BASE" ]]; then
  echo "ERROR: no merge-base against $BASE_REF (shallow clone or unrelated history)" >&2
  echo "HINT: CI checkout fetch-depth: 0 and pass --base to PR base SHA" >&2
  if [[ "$STRICT" -eq 1 ]]; then
    exit 1
  fi
  echo "WARN: non-strict mode skips diff-cover"
  exit 0
fi

if [[ -z "$JACOCO" ]]; then
  for cand in \
    apps/api/target/site/jacoco/jacoco.xml \
    target/site/jacoco/jacoco.xml; do
    if [[ -f "$cand" ]]; then
      JACOCO="$cand"
      break
    fi
  done
fi

if [[ -z "$LCOV" ]]; then
  for cand in apps/web/coverage/lcov.info coverage/lcov.info; do
    if [[ -f "$cand" ]]; then
      LCOV="$cand"
      break
    fi
  done
fi

export ROOT MERGE_BASE MIN JACOCO LCOV FAIL_NO_DATA_JAVA FAIL_NO_DATA_WEB ALLOW_EMPTY STRICT
python3 - <<'PY'
import os, re, subprocess, sys, xml.etree.ElementTree as ET
from pathlib import Path

root = Path(os.environ["ROOT"])
merge_base = os.environ["MERGE_BASE"]
min_pct = float(os.environ["MIN"])
jacoco = os.environ.get("JACOCO") or ""
lcov = os.environ.get("LCOV") or ""
fail_no_data_java = os.environ.get("FAIL_NO_DATA_JAVA", "1") == "1"
fail_no_data_web = os.environ.get("FAIL_NO_DATA_WEB", "1") == "1"
allow_empty = os.environ.get("ALLOW_EMPTY", "1") == "1"

# Align with check-test-artifacts: apps|packages|modules|src
PRODUCT_RE = re.compile(
    r"^((apps|packages|modules)/.+|src/.+)\.(java|kt|ts|tsx|js|jsx)$"
)
SKIP_RE = re.compile(
    r"(^|/)(test|tests|__tests__|fixtures?)/"
    r"|Test\.(java|kt)$"
    r"|\.(test|spec)\.(ts|tsx|js|jsx)$"
    r"|/src/test/"
)

def is_product(path: str) -> bool:
    p = path.replace("\\", "/")
    if not PRODUCT_RE.match(p):
        return False
    if SKIP_RE.search(p):
        return False
    return True

# NUL-safe file list, then per-file unified diff (handles spaces / non-ASCII)
raw = subprocess.check_output(
    ["git", "-c", "core.quotepath=false", "diff", "-z", "--name-only", f"{merge_base}..HEAD"],
)
names = [p.decode("utf-8", "surrogateescape") for p in raw.split(b"\0") if p]
changed: dict[str, set[int]] = {}
hunk = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")
for name in names:
    if not is_product(name):
        continue
    diff = subprocess.check_output(
        ["git", "-c", "core.quotepath=false", "diff", "-U0", "--no-color", f"{merge_base}..HEAD", "--", name],
        text=True,
        errors="surrogateescape",
    )
    for line in diff.splitlines():
        m = hunk.match(line)
        if not m:
            continue
        start = int(m.group(1))
        count = int(m.group(2) or "1")
        if count == 0:
            continue
        changed.setdefault(name, set()).update(range(start, start + count))

total_changed = sum(len(v) for v in changed.values())
print(f"merge_base: {merge_base}")
print(f"product_changed_lines: {total_changed}")
print(f"product_changed_files: {len(changed)}")
if total_changed == 0:
    print("OK: no product source line changes; diff-cover N/A")
    sys.exit(0 if allow_empty else 1)

# JaCoCo line → {covered_line: bool, cb: int, mb: int}
jacoco_map: dict[str, dict[int, tuple]] = {}
if jacoco and Path(jacoco).is_file():
    tree = ET.parse(jacoco)
    for pkg in tree.getroot().findall("package"):
        pkg_name = (pkg.get("name") or "").replace(".", "/")
        for sf in pkg.findall("sourcefile"):
            name = sf.get("name") or ""
            key = f"{pkg_name}/{name}" if pkg_name else name
            lines = {}
            for ln in sf.findall("line"):
                nr = int(ln.get("nr"))
                ci = int(ln.get("ci") or 0)
                mi = int(ln.get("mi") or 0)
                cb = int(ln.get("cb") or 0)
                mb = int(ln.get("mb") or 0)
                if ci + mi == 0 and cb + mb == 0:
                    continue
                lines[nr] = (ci > 0, cb, mb)
            if lines:
                jacoco_map[key] = lines
                jacoco_map[name] = lines
    print(f"jacoco_sourcefiles: {len(jacoco_map)} keys from {jacoco}")
else:
    print(f"jacoco: (missing) {jacoco or '(not set)'}")

# LCOV: DA lines + BRDA branches per line
lcov_lines: dict[str, dict[int, bool]] = {}
lcov_br: dict[str, dict[int, list]] = {}  # line -> list of taken(-1/0/N)
if lcov and Path(lcov).is_file():
    cur_f = None
    with open(lcov, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("SF:"):
                cur_f = line[3:]
                try:
                    cur_f = str(Path(cur_f).resolve().relative_to(root.resolve()))
                except Exception:
                    cur_f = cur_f.replace("\\", "/")
                lcov_lines.setdefault(cur_f, {})
                lcov_br.setdefault(cur_f, {})
            elif line.startswith("DA:") and cur_f:
                nr_s, hits_s = line[3:].split(",")[:2]
                lcov_lines[cur_f][int(nr_s)] = int(hits_s) > 0
            elif line.startswith("BRDA:") and cur_f:
                # BRDA:<line>,<block>,<branch>,<taken>
                parts = line[5:].split(",")
                if len(parts) >= 4:
                    ln = int(parts[0])
                    taken = parts[3]
                    lcov_br[cur_f].setdefault(ln, []).append(taken)
    print(f"lcov_files: {len(lcov_lines)} from {lcov}")
else:
    print(f"lcov: (missing) {lcov or '(not set)'}")

def resolve_jacoco(path: str):
    p = path.replace("\\", "/")
    base = Path(p).name
    candidates = []
    for key in jacoco_map:
        if key.endswith("/" + base) or key == base:
            score = 0
            pkg = key.rsplit("/", 1)[0] if "/" in key else ""
            if pkg and pkg.replace("/", ".") in p.replace("/", "."):
                score = 2
            elif pkg and pkg in p:
                score = 1
            candidates.append((score, key))
    if not candidates:
        return None
    candidates.sort(reverse=True)
    return jacoco_map[candidates[0][1]]

def resolve_lcov_file(path: str):
    p = path.replace("\\", "/")
    if p in lcov_lines:
        return p
    base = Path(p).name
    for key in lcov_lines:
        k = key.replace("\\", "/")
        if k.endswith("/" + base) or k == base or p.endswith("/" + k) or p.endswith(k) or k.endswith(p):
            return key
    return None

# Accumulators: branch units preferred; line units when no branch data.
# file_missing = 源文件不在报告（真缺测）；nonexec = 文件在报告但改动行无 DA/BRDA（类型/注释）
unit_hit = 0.0
unit_total = 0.0
java_file_missing = java_nonexec = 0
web_file_missing = web_nonexec = 0
details = []
mode_branch = 0
mode_line = 0

for path, lines in sorted(changed.items()):
    ext = Path(path).suffix.lower()
    for ln in sorted(lines):
        if ext in {".java", ".kt"}:
            jm = resolve_jacoco(path)
            if jm is None:
                java_file_missing += 1
                if len(details) < 40:
                    details.append(f"  MISS-FILE {path}:{ln} (not in JaCoCo)")
                continue
            if ln not in jm:
                java_nonexec += 1
                continue
            covered_line, cb, mb = jm[ln]
            if cb + mb > 0:
                unit_total += cb + mb
                unit_hit += cb
                mode_branch += 1
                if cb < cb + mb and len(details) < 40:
                    details.append(f"  MISS-BR {path}:{ln} cb={cb} mb={mb}")
            else:
                unit_total += 1
                unit_hit += 1 if covered_line else 0
                mode_line += 1
                if not covered_line and len(details) < 40:
                    details.append(f"  MISS-LINE {path}:{ln}")
        elif ext in {".ts", ".tsx", ".js", ".jsx"}:
            key = resolve_lcov_file(path)
            if key is None:
                web_file_missing += 1
                if len(details) < 40:
                    details.append(f"  MISS-FILE {path}:{ln} (not in LCOV)")
                continue
            brs = lcov_br.get(key, {}).get(ln)
            if brs:
                total_b = len(brs)
                hit_b = sum(1 for t in brs if t not in ("-", "0"))
                unit_total += total_b
                unit_hit += hit_b
                mode_branch += 1
                if hit_b < total_b and len(details) < 40:
                    details.append(f"  MISS-BR {path}:{ln} {hit_b}/{total_b}")
            elif ln in lcov_lines.get(key, {}):
                hit = lcov_lines[key][ln]
                unit_total += 1
                unit_hit += 1 if hit else 0
                mode_line += 1
                if not hit and len(details) < 40:
                    details.append(f"  MISS-LINE {path}:{ln}")
            else:
                # 文件在 LCOV，改动行无 DA/BRDA → 类型-only / 非可执行，跳过
                web_nonexec += 1
        else:
            continue

pct = (100.0 * unit_hit / unit_total) if unit_total else 0.0
java_no_data = java_file_missing + java_nonexec
web_no_data = web_file_missing + web_nonexec
print(f"measured_units: {unit_total:g}  hit: {unit_hit:g}  (branch_lines={mode_branch} line_fallback={mode_line})")
print(f"diff_branch_cover: {pct:.1f}%  (min {min_pct:g}%; line-only fallback when no branch points)")
print(
    f"java_file_missing: {java_file_missing}  java_nonexec: {java_nonexec}  "
    f"web_file_missing: {web_file_missing}  web_nonexec: {web_nonexec}"
)
print(f"java_no_data: {java_no_data}  web_no_data: {web_no_data}")
for d in details:
    print(d)

rc = 0
errors = []
java_changed = any(Path(p).suffix.lower() in {".java", ".kt"} for p in changed)
web_changed = any(Path(p).suffix.lower() in {".ts", ".tsx", ".js", ".jsx"} for p in changed)
jacoco_ok = bool(jacoco and Path(jacoco).is_file() and jacoco_map)
lcov_ok = bool(lcov and Path(lcov).is_file() and lcov_lines)

# 语言面独立 fail-closed（与 unit_total 无关；禁止一侧覆盖掩盖另一侧缺报告）
if java_changed and fail_no_data_java and not jacoco_ok:
    errors.append("Java/Kotlin product lines changed but JaCoCo report missing/unusable")
if web_changed and fail_no_data_web and not lcov_ok:
    errors.append("web/TS product lines changed but lcov.info missing — run web:coverage (c8)")
if java_changed and fail_no_data_java and jacoco_ok and java_file_missing > 0:
    errors.append(f"Java/Kotlin changed lines in files not present in JaCoCo ({java_file_missing})")
if web_changed and fail_no_data_web and lcov_ok and web_file_missing > 0:
    errors.append(f"web/TS changed lines in files not present in LCOV ({web_file_missing})")

if unit_total > 0 and pct + 1e-9 < min_pct:
    errors.append(f"diff branch cover {pct:.1f}% < {min_pct:g}%")

if errors:
    for e in errors:
        print(f"ERROR: {e}", file=sys.stderr)
    rc = 1
elif unit_total > 0:
    print("OK: diff cover meets threshold")
elif java_nonexec or web_nonexec:
    print("OK: no measurable executable units (type-only / comments / non-exec)")
else:
    print("OK: no measurable executable units in diff")

if java_nonexec > 0:
    print(f"NOTE: {java_nonexec} java/kt changed lines non-executable in JaCoCo (skipped)")
if web_nonexec > 0:
    print(f"NOTE: {web_nonexec} web changed lines non-executable in LCOV (type-only/skipped)")

sys.exit(rc)
PY
