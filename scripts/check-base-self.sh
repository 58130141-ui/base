#!/usr/bin/env bash
# Base 仓库自检：VERSION / CHANGELOG / 04 / 制品 / 锚点 / tag / bash -n / fixtures。
# 用法: check-base-self.sh
set -euo pipefail

BASE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib-base-meta.sh
source "$BASE_ROOT/scripts/lib-base-meta.sh"
cd "$BASE_ROOT"
errs=0

fail() { echo "ERROR: $*" >&2; errs=$((errs + 1)); }
ok() { echo "OK: $*"; }

VER="$(tr -d '[:space:]' < VERSION)"
[[ -n "$VER" ]] || fail "empty VERSION"
ok "VERSION=$VER"

if [[ ! -d .git ]]; then
  fail "Base 不是 git 仓库（04 §9：须 git + tag + CI）"
else
  ok "git repository present"
fi

# 自 1.38.0 起：当前 VERSION 必须有同名 tag（不追溯补打历史）
ver_ge_138() {
  printf '%s\n%s\n' "1.38.0" "$VER" | sort -V | head -1 | grep -qx '1.38.0'
}
if ver_ge_138; then
  if git rev-parse -q --verify "refs/tags/$VER" >/dev/null; then
    ok "tag $VER exists"
  else
    fail "missing git tag ${VER} (04 §9: 自 1.38.0 起每个 bundle 打同名 tag；发版后 git tag -a ${VER} && git push origin ${VER})"
  fi
fi

if ! grep -qE "^## ${VER//./\\.} " CHANGELOG.md; then
  fail "CHANGELOG.md missing top section ## $VER"
else
  ok "CHANGELOG has ## $VER"
fi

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
H04="$(extract_base_doc04 "$DOC04")"
[[ -n "$H04" ]] || fail "04 header version missing (need <!-- base-doc: 04=x.y.z -->)"
ok "04 header=$H04"
if ! grep -qE "<!--[[:space:]]*base-doc:[[:space:]]*04=${H04}" "$DOC04"; then
  fail "04 missing machine-readable <!-- base-doc: 04=$H04 -->"
else
  ok "04 machine header present"
fi
# lib 须被 self / sync 引用
if ! grep -q 'lib-base-meta.sh' scripts/check-base-sync.sh scripts/check-base-self.sh; then
  fail "check-base-sync/self must source lib-base-meta.sh"
else
  ok "lib-base-meta wired"
fi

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
  templates/gitleaks.toml
  templates/warn-baseline.example.txt
  templates/forbidden-patterns.md
  templates/p0-write-recipes.md
  templates/module-testcase-stub.md
  templates/AGENTS.md
  templates/project-base-governance.mdc
  templates/project-base-test-gates.mdc
  templates/project-pull-request-template.md
  templates/base-branch-protection.md
  .github/pull_request_template.md
  .github/CODEOWNERS
  .github/workflows/base-self.yml
  scripts/check-base-sync.sh
  scripts/check-test-artifacts.sh
  scripts/check-diff-coverage.sh
  scripts/install-osv-scanner.sh
  scripts/check-base-self.sh
  scripts/lib-base-meta.sh
  scripts/link-to-project.sh
  scripts/report-metrics.sh
  scripts/fixtures/run.sh
  scripts/fixtures/link-seed.sh
  scripts/fixtures/exemptions-expired.md
  templates/ci-release-sca.yml
)
for r in "${refs[@]}"; do
  if [[ ! -f "$r" ]]; then
    fail "missing referenced artifact: $r"
  fi
done
ok "all listed templates/scripts exist"

for needle in maintainer-checklist quality-review check-base-sync check-test-artifacts check-diff-coverage install-osv-scanner release-checklist forbidden-patterns link-to-project p0-write-recipes report-metrics module-testcase-stub smoke-api allow-grow gitleaks.toml gitleaks ci-release-sca; do
  if ! grep -q "$needle" "$DOC04"; then
    fail "04 body missing mention of $needle"
  fi
done
ok "04 mentions key artifacts"

# CI 模板不得退化：smoke-api + tag 占位 + secrets + coverage + diff-cover + sca + upload + allow-grow
if ! grep -q 'smoke-api' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing smoke-api job"
else
  ok "ci-workflow has smoke-api"
fi
if ! grep -qE 'refs/tags/__BUNDLE__' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing refs/tags/__BUNDLE__ pin"
else
  ok "ci-workflow pins refs/tags/__BUNDLE__"
fi
if ! grep -q 'gitleaks' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing gitleaks / secrets job"
else
  ok "ci-workflow has gitleaks"
fi
if ! grep -qE 'gitleaks/gitleaks-action@[0-9a-f]{40}' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml must pin gitleaks-action to a 40-char commit SHA"
else
  ok "ci-workflow pins gitleaks-action SHA"
fi
if ! grep -q 'check-diff-coverage' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing check-diff-coverage"
else
  ok "ci-workflow runs check-diff-coverage"
fi
if ! grep -q -- '--strict' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml coverage must pass --strict to check-diff-coverage"
else
  ok "ci-workflow diff-cover --strict"
fi
if ! grep -q 'osv-scanner' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml sca missing osv-scanner"
else
  ok "ci-workflow sca uses osv-scanner"
fi
if ! grep -q 'scan source' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml must use 'osv-scanner scan source' (v2 CLI)"
else
  ok "ci-workflow osv uses scan source"
fi
if ! grep -q 'SHA256SUMS\|install-osv-scanner' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml must install osv via install-osv-scanner / SHA256"
else
  ok "ci-workflow osv install verifies SHA256"
fi
if ! grep -q 'RUNNER_TEMP' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml osv must install under RUNNER_TEMP (not /usr/local)"
else
  ok "ci-workflow osv uses RUNNER_TEMP"
fi
if ! grep -qE '\$DEST/osv-scanner|\"\$\{DEST\}/osv-scanner\"' templates/ci-workflow.yml \
  && ! grep -q '"$DEST/osv-scanner"' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml must invoke osv via absolute path in install step (GITHUB_PATH lag)"
else
  ok "ci-workflow osv --version uses absolute path"
fi
if grep -qE 'allow-missing-java-data|allow-missing-web-lcov' templates/ci-workflow.yml templates/ci-release-sca.yml 2>/dev/null; then
  fail "CI templates must not pass --allow-missing-* (local debug only)"
else
  ok "CI templates ban allow-missing-*"
fi
if ! grep -q 'tags: \["v\*"\]' templates/ci-release-sca.yml; then
  fail "ci-release-sca.yml must trigger on v* tags only (GitHub glob)"
else
  ok "ci-release-sca uses v* tags"
fi
if ! grep -q 'sha256sum' scripts/install-osv-scanner.sh; then
  fail "install-osv-scanner.sh should prefer sha256sum"
fi
if ! grep -q 'scan source' templates/ci-release-sca.yml; then
  fail "templates/ci-release-sca.yml missing scan source"
fi
if grep -q 'continue-on-error: true' templates/ci-release-sca.yml; then
  fail "templates/ci-release-sca.yml must NOT use continue-on-error"
else
  ok "ci-release-sca is hard (no continue-on-error)"
fi
# coverage job must be runnable out of the box
cov_block="$(awk '/^  coverage:/{p=1} p&&/^  [a-z]/{if(!/^  coverage:/) exit} p' templates/ci-workflow.yml)"
echo "$cov_block" | grep -q 'setup-java' || fail "coverage job missing setup-java"
echo "$cov_block" | grep -q 'setup-node' || fail "coverage job missing setup-node"
echo "$cov_block" | grep -q 'npm ci' || fail "coverage job missing npm ci"
ok "coverage job has setup-java/node + npm ci"
if ! grep -qE '^[[:space:]]*sca:' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing sca job"
else
  ok "ci-workflow has sca"
fi
if ! grep -q 'upload-artifact' templates/ci-workflow.yml; then
  fail "templates/ci-workflow.yml missing upload-artifact (smoke/coverage)"
else
  ok "ci-workflow has upload-artifact"
fi
if [[ ! -f templates/gitleaks.toml ]]; then
  fail "missing templates/gitleaks.toml"
else
  ok "gitleaks.toml template present"
fi
if ! grep -q -- '--allow-grow' scripts/check-test-artifacts.sh; then
  fail "check-test-artifacts.sh missing --allow-grow"
else
  ok "artifacts supports --allow-grow"
fi
if [[ ! -f scripts/check-diff-coverage.sh ]]; then
  fail "missing scripts/check-diff-coverage.sh"
else
  ok "check-diff-coverage.sh present"
fi
if ! grep -q '代表主列表\|smoke-api' "$DOC04"; then
  fail "04 missing smoke 代表主列表 / smoke-api wording"
fi
if ! grep -q '观测窗口\|kill switch\|NFR 预算' "$DOC04"; then
  fail "04 §2.9 missing 观测/NFR/kill switch wording"
fi
if ! grep -q '浏览器矩阵\|a11y' "$DOC04"; then
  fail "04 missing 浏览器矩阵 / a11y wording"
fi
if ! grep -q '连续.*2' templates/release-checklist.md; then
  fail "release-checklist missing NFR 不考核连续≤2"
fi
if ! grep -q '第二期默认目标\|门禁真实性抽查' "$DOC04"; then
  fail "04 §10 missing 第二期目标 / 抽查 wording"
fi
if ! grep -q 'SCA' "$DOC04"; then
  fail "04 missing SCA wording"
fi

if ! grep -n '### 2.9' -A40 "$DOC04" | grep -q '§10'; then
  fail "§2.9 block missing §10 reference"
else
  ok "§2.9 references §10"
fi

while IFS= read -r id; do
  [[ -z "$id" ]] && continue
  if ! grep -qE "id=\"${id}\"" "$DOC04"; then
    fail "TOC links to #$id but no <a id=\"$id\"> in 04"
  fi
done < <(grep -Eo '\(#sec-[^)]+\)' "$DOC04" | tr -d '()#' | sort -u)
ok "explicit sec-* TOC anchors resolve"

if grep -E 'bundle `[0-9]+\.[0-9]+\.[0-9]+`|04=`[0-9]+\.[0-9]+\.[0-9]+`' templates/example-pr.md templates/AGENTS.md templates/project-pull-request-template.md 2>/dev/null | grep -q .; then
  fail "templates hardcode version numbers (use __BUNDLE__/__DOC04__ or <bundle>/<04>)"
else
  ok "templates avoid hardcoded bundle/04 versions"
fi

# bash -n 静检（防脚本真 bug）
sh_scripts="$(find scripts -name '*.sh' -type f)"
while IFS= read -r s; do
  [[ -z "$s" ]] && continue
  if ! bash -n "$s"; then
    fail "bash -n failed: $s"
  fi
done <<EOF
$sh_scripts
EOF
ok "bash -n on all scripts/*.sh"

if command -v shellcheck >/dev/null 2>&1; then
  # 非强制：有则跑，失败计 err
  if ! shellcheck -x scripts/*.sh scripts/fixtures/*.sh 2>/dev/null; then
    fail "shellcheck reported issues"
  else
    ok "shellcheck passed"
  fi
else
  ok "shellcheck not installed (bash -n only)"
fi

if ! bash scripts/fixtures/run.sh >/dev/null; then
  fail "scripts/fixtures/run.sh failed"
else
  ok "fixtures runner passed"
fi

if ! bash scripts/fixtures/link-seed.sh; then
  fail "scripts/fixtures/link-seed.sh failed"
else
  ok "link-seed fixture passed"
fi

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: $errs Base self-check error(s)" >&2
  exit 1
fi
echo "OK: Base self-check passed ($VER / 04=$H04)"
