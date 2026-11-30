#!/usr/bin/env bash
# Base 仓库自检：VERSION / CHANGELOG / 04 头 / 引用制品 / 锚点 / 模板版本占位 / CHANGELOG 降序。
# 用法: check-base-self.sh
set -euo pipefail

BASE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$BASE_ROOT"
errs=0

fail() { echo "ERROR: $*" >&2; errs=$((errs + 1)); }
ok() { echo "OK: $*"; }

VER="$(tr -d '[:space:]' < VERSION)"
[[ -n "$VER" ]] || fail "empty VERSION"
ok "VERSION=$VER"

if [[ ! -d .git ]]; then
  fail "Base 不是 git 仓库（04 §9 / maintainer-checklist：须 git init + 每 bundle tag + CI 跑本脚本）"
else
  ok "git repository present"
fi

# CHANGELOG top section
if ! grep -qE "^## ${VER//./\\.} " CHANGELOG.md; then
  fail "CHANGELOG.md missing top section ## $VER"
else
  ok "CHANGELOG has ## $VER"
fi

# CHANGELOG versions descending (bash 3.2 compatible)
cl_vers="$(grep -E '^## [0-9]+\.[0-9]+\.[0-9]+ ' CHANGELOG.md | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
prev=""
cl_count=0
while IFS= read -r a; do
  [[ -z "$a" ]] && continue
  cl_count=$((cl_count + 1))
  if [[ -n "$prev" ]]; then
    newest="$(printf '%s\n%s\n' "$prev" "$a" | sort -V | tail -1)"
    if [[ "$newest" != "$prev" ]]; then
      fail "CHANGELOG not descending near $prev then $a"
      break
    fi
  fi
  prev="$a"
done <<EOF
$cl_vers
EOF
[[ "$cl_count" -gt 0 ]] && ok "CHANGELOG version order descending ($cl_count entries)"

DOC04="04.Test Constraints.md"
H04="$(grep -E '^> Base `' "$DOC04" | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
[[ -n "$H04" ]] || fail "04 header version missing"
ok "04 header=$H04"

if ! grep -E "^\| ${H04//./\\.} " "$DOC04" | head -1 | grep -q .; then
  fail "04 §9 missing version row for $H04"
else
  ok "04 §9 has $H04 row"
fi

if ! grep -A5 "^## $VER " CHANGELOG.md | grep -qE "04.*$H04|\\*\\*04\\*\\*.*$H04"; then
  if grep -A8 "^## $VER " CHANGELOG.md | grep -q '04'; then
    if ! grep -A8 "^## $VER " CHANGELOG.md | grep -q "$H04"; then
      fail "CHANGELOG $VER mentions 04 but not $H04"
    fi
  fi
fi

refs=(
  templates/exemptions.md
  templates/release-checklist.md
  templates/example-pr.md
  templates/quality-review.md
  templates/maintainer-checklist.md
  templates/ci-workflow.yml
  templates/warn-baseline.example.txt
  templates/forbidden-patterns.md
  templates/AGENTS.md
  templates/project-base-governance.mdc
  scripts/check-base-sync.sh
  scripts/check-test-artifacts.sh
  scripts/check-base-self.sh
  scripts/link-to-project.sh
  scripts/fixtures/run.sh
  scripts/fixtures/exemptions-expired.md
)
for r in "${refs[@]}"; do
  if [[ ! -f "$r" ]]; then
    fail "missing referenced artifact: $r"
  fi
done
ok "all listed templates/scripts exist"

for needle in maintainer-checklist quality-review check-base-sync check-test-artifacts release-checklist forbidden-patterns; do
  if ! grep -q "$needle" "$DOC04"; then
    fail "04 body missing mention of $needle"
  fi
done
ok "04 mentions key artifacts"

if ! grep -n '### 2.9' -A40 "$DOC04" | grep -q '§10'; then
  fail "§2.9 block missing §10 reference"
else
  ok "§2.9 references §10"
fi

# TOC explicit anchors referenced in 目录 must exist as id="..."
while IFS= read -r id; do
  [[ -z "$id" ]] && continue
  if ! grep -qE "id=\"${id}\"" "$DOC04"; then
    fail "TOC links to #$id but no <a id=\"$id\"> in 04"
  fi
done < <(grep -Eo '\(#sec-[^)]+\)' "$DOC04" | tr -d '()#' | sort -u)
ok "explicit sec-* TOC anchors resolve"

# templates must not hardcode bundle/04 versions (use placeholders)
if grep -E 'bundle `[0-9]+\.[0-9]+\.[0-9]+`|04=`[0-9]+\.[0-9]+\.[0-9]+`' templates/example-pr.md templates/AGENTS.md 2>/dev/null | grep -q .; then
  fail "templates hardcode version numbers (use <bundle>/<04> placeholders)"
else
  ok "templates avoid hardcoded bundle/04 versions"
fi

# fixture runner
if ! bash scripts/fixtures/run.sh >/dev/null; then
  fail "scripts/fixtures/run.sh failed"
else
  ok "fixtures runner passed"
fi

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: $errs Base self-check error(s)" >&2
  exit 1
fi
echo "OK: Base self-check passed ($VER / 04=$H04)"
