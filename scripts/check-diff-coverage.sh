#!/usr/bin/env bash
# Diff 覆盖率闸门（Base 04 §2.2）：相对 merge-base 的变更可执行行，对照 JaCoCo XML（及可选 LCOV）。
# 用法（业务仓根）：
#   bash ../base/scripts/check-diff-coverage.sh .
#   bash ../base/scripts/check-diff-coverage.sh --base origin/main --min 70 --jacoco apps/api/target/site/jacoco/jacoco.xml .
# 退出码：0=通过或无产品源码变更；1=低于阈值 / Java 变更缺数据；2=用法错误
set -euo pipefail

ROOT="."
BASE_REF=""
MIN=70
JACOCO=""
LCOV=""
FAIL_NO_DATA_JAVA=1
ALLOW_EMPTY=1

usage() {
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) BASE_REF="${2:-}"; shift 2 ;;
    --min) MIN="${2:-}"; shift 2 ;;
    --jacoco) JACOCO="${2:-}"; shift 2 ;;
    --lcov) LCOV="${2:-}"; shift 2 ;;
    --allow-missing-java-data) FAIL_NO_DATA_JAVA=0; shift ;;
    --no-allow-empty) ALLOW_EMPTY=0; shift ;;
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
  echo "WARN: no merge-base against $BASE_REF (shallow clone or unrelated history); skip diff-cover"
  echo "HINT: CI checkout fetch-depth: 0 and pass --base to PR base SHA"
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

export ROOT MERGE_BASE MIN JACOCO LCOV FAIL_NO_DATA_JAVA ALLOW_EMPTY
python3 - <<'PY'
import os, re, subprocess, sys, xml.etree.ElementTree as ET
from pathlib import Path

root = Path(os.environ["ROOT"])
merge_base = os.environ["MERGE_BASE"]
min_pct = float(os.environ["MIN"])
jacoco = os.environ.get("JACOCO") or ""
lcov = os.environ.get("LCOV") or ""
fail_no_data_java = os.environ.get("FAIL_NO_DATA_JAVA", "1") == "1"
allow_empty = os.environ.get("ALLOW_EMPTY", "1") == "1"

PRODUCT_RE = re.compile(
    r"^(apps|packages|modules)/.+\.(java|kt|ts|tsx|js|jsx)$"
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

# git diff -U0 → changed line numbers (added/modified in new file)
diff = subprocess.check_output(
    ["git", "diff", "-U0", "--no-color", f"{merge_base}..HEAD"],
    text=True,
    errors="replace",
)
changed: dict[str, set[int]] = {}
cur = None
hunk = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")
for line in diff.splitlines():
    if line.startswith("+++ b/"):
        cur = line[6:]
        if cur == "/dev/null":
            cur = None
        continue
    if cur is None:
        continue
    m = hunk.match(line)
    if m:
        start = int(m.group(1))
        count = int(m.group(2) or "1")
        if count == 0:
            continue
        if not is_product(cur):
            continue
        changed.setdefault(cur, set()).update(range(start, start + count))

total_changed = sum(len(v) for v in changed.values())
print(f"merge_base: {merge_base}")
print(f"product_changed_lines: {total_changed}")
print(f"product_changed_files: {len(changed)}")
if total_changed == 0:
    print("OK: no product source line changes; diff-cover N/A")
    sys.exit(0 if allow_empty else 1)

# --- JaCoCo: package/name → {(lineno): covered_bool} ---
jacoco_map: dict[str, dict[int, bool]] = {}
jacoco_by_base: dict[str, list[str]] = {}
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
                if ci + mi == 0:
                    continue  # non-executable
                lines[nr] = ci > 0
            if lines:
                jacoco_map[key] = lines
                jacoco_map[name] = lines  # basename fallback
                jacoco_by_base.setdefault(name, []).append(key)
    print(f"jacoco_sourcefiles: {len(jacoco_map)} keys from {jacoco}")
else:
    print(f"jacoco: (missing) {jacoco or '(not set)'}")

# --- LCOV optional ---
lcov_map: dict[str, dict[int, bool]] = {}
if lcov and Path(lcov).is_file():
    cur_f = None
    with open(lcov, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("SF:"):
                cur_f = line[3:]
                # normalize to repo-relative if possible
                try:
                    cur_f = str(Path(cur_f).resolve().relative_to(root.resolve()))
                except Exception:
                    cur_f = cur_f.replace("\\", "/")
                lcov_map.setdefault(cur_f, {})
            elif line.startswith("DA:") and cur_f:
                nr_s, hits_s = line[3:].split(",")[:2]
                lcov_map[cur_f][int(nr_s)] = int(hits_s) > 0
    print(f"lcov_files: {len(lcov_map)} from {lcov}")
else:
    print(f"lcov: (missing) {lcov or '(not set)'}")

def lookup_java(path: str, lineno: int):
    p = path.replace("\\", "/")
    base = Path(p).name
    # try suffix match on package path
    candidates = []
    for key in jacoco_map:
        if key.endswith("/" + base) or key == base:
            # prefer keys whose package appears in path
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
    lines = jacoco_map[candidates[0][1]]
    if lineno not in lines:
        return None  # non-executable / not in report
    return lines[lineno]

def lookup_js(path: str, lineno: int):
    p = path.replace("\\", "/")
    if p in lcov_map and lineno in lcov_map[p]:
        return lcov_map[p][lineno]
    # basename / suffix soft match
    base = Path(p).name
    for key, lines in lcov_map.items():
        if key.endswith("/" + base) or key.endswith(p):
            if lineno in lines:
                return lines[lineno]
    return None

covered = missed = no_data = 0
java_no_data = 0
web_no_data = 0
details = []

for path, lines in sorted(changed.items()):
    for ln in sorted(lines):
        ext = Path(path).suffix.lower()
        hit = None
        if ext in {".java", ".kt"}:
            hit = lookup_java(path, ln)
            if hit is None:
                java_no_data += 1
                no_data += 1
                continue
        elif ext in {".ts", ".tsx", ".js", ".jsx"}:
            hit = lookup_js(path, ln)
            if hit is None:
                web_no_data += 1
                no_data += 1
                continue
        else:
            no_data += 1
            continue
        if hit:
            covered += 1
        else:
            missed += 1
            if len(details) < 30:
                details.append(f"  MISS {path}:{ln}")

measured = covered + missed
pct = (100.0 * covered / measured) if measured else 0.0
print(f"measured_lines: {measured}  covered: {covered}  missed: {missed}  no_data: {no_data}")
print(f"diff_line_cover: {pct:.1f}%  (min {min_pct:g}%)")
print(f"java_no_data: {java_no_data}  web_no_data: {web_no_data}")
for d in details:
    print(d)

# Web without LCOV: warn only (interim).
# Java: fail only when Jacoco XML missing/unusable while .java/.kt product lines changed.
# Non-executable-only edits (comments) → measured=0 with Jacoco present → OK.
rc = 0
java_changed = any(Path(p).suffix.lower() in {".java", ".kt"} for p in changed)
jacoco_ok = bool(jacoco and Path(jacoco).is_file() and jacoco_map)

if measured == 0:
    if java_changed and fail_no_data_java and not jacoco_ok:
        print(
            "ERROR: Java/Kotlin product lines changed but JaCoCo report missing/unusable — run api:coverage first",
            file=sys.stderr,
        )
        rc = 1
    elif web_no_data > 0 and not java_changed:
        print("WARN: only web/TS changes and no LCOV — report artifact still required; line gate soft until lcov.info present")
        rc = 0
    else:
        print("OK: no measurable executable lines in diff (comments/non-exec or web soft)")
        rc = 0
elif pct + 1e-9 < min_pct:
    print(f"ERROR: diff line cover {pct:.1f}% < {min_pct:g}%", file=sys.stderr)
    rc = 1
else:
    print("OK: diff cover meets threshold")

if java_no_data > 0:
    print(f"NOTE: {java_no_data} java/kt changed lines not in JaCoCo (non-executable or unmatched)")

sys.exit(rc)
PY
