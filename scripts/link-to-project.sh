#!/usr/bin/env bash
# 将 Base 约束播种到业务工程（以 templates/ 为唯一源）。
# 用法: link-to-project.sh /path/to/your-project
set -euo pipefail

BASE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib-base-meta.sh
source "$BASE_ROOT/scripts/lib-base-meta.sh"
TARGET="${1:-}"
TPL="$BASE_ROOT/templates"

if [[ -z "$TARGET" ]]; then
  echo "用法: $0 /path/to/your-project" >&2
  exit 1
fi

mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"
REL_BASE="$(python3 - <<'PY' "$BASE_ROOT" "$TARGET"
import os, sys
print(os.path.relpath(sys.argv[1], sys.argv[2]))
PY
)"
BUNDLE="$(tr -d '[:space:]' < "$BASE_ROOT/VERSION")"
DOC04="$(extract_base_doc04 "$BASE_ROOT/04.Test Constraints.md")"
[[ -n "$DOC04" ]] || { echo "ERROR: cannot read 04 header version (need <!-- base-doc: 04=x.y.z -->)" >&2; exit 2; }

subst() {
  # stdin → stdout; replace placeholders
  sed -e "s|__BASE_REL__|${REL_BASE}|g" \
      -e "s|__BUNDLE__|${BUNDLE}|g" \
      -e "s|__DOC04__|${DOC04}|g"
}

write_from() {
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  subst < "$src" > "$dest"
  echo "  + $dest"
}

echo "播种 Base ${BUNDLE} (04=${DOC04}) -> ${TARGET} (rel ${REL_BASE})"

write_from "$TPL/AGENTS.md" "$TARGET/AGENTS.md"
write_from "$TPL/project-base-governance.mdc" "$TARGET/.cursor/rules/base-governance.mdc"
write_from "$TPL/project-base-test-gates.mdc" "$TARGET/.cursor/rules/base-test-gates.mdc"
write_from "$TPL/project-pull-request-template.md" "$TARGET/.github/pull_request_template.md"
write_from "$TPL/forbidden-patterns.md" "$TARGET/docs/forbidden-patterns.md"
write_from "$TPL/exemptions.md" "$TARGET/docs/exemptions.md"
if [[ ! -f "$TARGET/.gitleaks.toml" ]]; then
  cp "$TPL/gitleaks.toml" "$TARGET/.gitleaks.toml"
  echo "  + $TARGET/.gitleaks.toml"
fi
# fingerprint seed（空基线=0 指纹；首次 --update-baseline 再冻结真实 WARN）
mkdir -p "$TARGET/docs" "$TARGET/docs/quality-reviews" "$TARGET/.github/workflows"
if [[ ! -f "$TARGET/docs/base-warn-baseline.txt" ]]; then
  # empty baseline (0 fingerprints) — comment-only allowed by compare if we strip comments
  printf '%s\n' '# Fingerprint baseline (one WARN per line). Seeded empty; run:' \
    '#   bash '"$REL_BASE"'/scripts/check-test-artifacts.sh --update-baseline --require-headers .' \
    > "$TARGET/docs/base-warn-baseline.txt"
  echo "  + $TARGET/docs/base-warn-baseline.txt"
fi
if [[ ! -f "$TARGET/docs/quality-reviews/.gitkeep" ]]; then
  : > "$TARGET/docs/quality-reviews/.gitkeep"
  echo "  + $TARGET/docs/quality-reviews/"
fi
# CI workflow：复制模板并改路径为 REL_BASE（模板用 path: base）
subst < "$TPL/ci-workflow.yml" | sed \
  -e "s|path: base|path: base-checkout|g" \
  -e "s|bash base/scripts|bash ${REL_BASE}/scripts|g" \
  -e "s|repository: \${{ github.repository_owner }}/base|# repository: set to your Base remote; or delete checkout Base step if sibling/submodule|" \
  > "$TARGET/.github/workflows/base-gates.yml"
echo "  + $TARGET/.github/workflows/base-gates.yml"

# 自验：引导文件存在 + sync
required=(
  "$TARGET/AGENTS.md"
  "$TARGET/.cursor/rules/base-governance.mdc"
  "$TARGET/.cursor/rules/base-test-gates.mdc"
  "$TARGET/.github/pull_request_template.md"
  "$TARGET/docs/forbidden-patterns.md"
  "$TARGET/docs/base-warn-baseline.txt"
  "$TARGET/.github/workflows/base-gates.yml"
  "$TARGET/docs/exemptions.md"
  "$TARGET/.gitleaks.toml"
)
for f in "${required[@]}"; do
  [[ -f "$f" ]] || { echo "ERROR: missing seeded file $f" >&2; exit 1; }
done

bash "$BASE_ROOT/scripts/check-base-sync.sh" --require-headers "$TARGET"

echo "OK: link-to-project 完成（9 类引导物已落盘；sync --require-headers 绿）"
echo "下一步：补 AGENTS 本地约定与测试命令；提供 npm run coverage（api+web→jacoco/lcov）后再开 coverage job；首次有 WARN 后跑 --update-baseline --require-headers"
