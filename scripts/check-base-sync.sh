#!/usr/bin/env bash
# 核对业务工程多处声明的 Base bundle（及可选 04 文档版本）是否与 Base 一致。
# 用法: check-base-sync.sh [/path/to/project]
#       check-base-sync.sh --require-headers [/path/to/project]
set -euo pipefail

BASE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib-base-meta.sh
source "$BASE_ROOT/scripts/lib-base-meta.sh"
REQUIRE_HEADERS=0
PROJECT=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --require-headers) REQUIRE_HEADERS=1; shift ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) PROJECT="$1"; shift ;;
  esac
done
PROJECT="$(cd "${PROJECT:-.}" && pwd)"
EXPECTED="$(tr -d '[:space:]' < "$BASE_ROOT/VERSION")"
EXPECTED_04=""
if [[ -f "$BASE_ROOT/04.Test Constraints.md" ]]; then
  EXPECTED_04="$(extract_base_doc04 "$BASE_ROOT/04.Test Constraints.md")"
fi

if [[ -z "$EXPECTED" ]]; then
  echo "ERROR: empty VERSION at $BASE_ROOT/VERSION" >&2
  exit 2
fi
if [[ -z "$EXPECTED_04" ]]; then
  echo "ERROR: cannot parse 04 doc version (need <!-- base-doc: 04=x.y.z --> in 04.Test Constraints.md)" >&2
  exit 2
fi

extract_bundle() {
  local file="$1"
  [[ -f "$file" ]] || { printf ''; return 0; }
  local v=""
  v="$(extract_sync_meta_bundle "$file")"
  if [[ -z "$v" ]]; then
    v="$(grep -Eo 'bundle[^0-9]{0,8}[0-9]+\.[0-9]+\.[0-9]+' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -Eo '已同步 Base [^0-9]{0,3}[0-9]+\.[0-9]+\.[0-9]+' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -Eo '依赖 Base [^0-9]{0,3}[0-9]+\.[0-9]+\.[0-9]+' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -E '依赖 Base|Base `' "$file" 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
  fi
  printf '%s' "$v"
}

extract_04() {
  local file="$1"
  [[ -f "$file" ]] || { printf ''; return 0; }
  local v=""
  v="$(extract_sync_meta_04 "$file")"
  if [[ -z "$v" ]]; then
    v="$(grep -Eo '04=`?[0-9]+\.[0-9]+\.[0-9]+`?' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -Eo '04\.Test Constraints v[0-9]+\.[0-9]+\.[0-9]+' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -Eo '文档 `?[0-9]+\.[0-9]+\.[0-9]+`?' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  printf '%s' "$v"
}

errs=0
checked=0

check_file() {
  local rel="$1"
  local require="${2:-optional}"
  local file="$PROJECT/$rel"
  if [[ ! -f "$file" ]]; then
    if [[ "$require" == "required" ]]; then
      echo "ERROR: missing required file $rel" >&2
      errs=$((errs + 1))
    fi
    return 0
  fi
  local b o4
  b="$(extract_bundle "$file")"
  o4="$(extract_04 "$file")"
  if [[ -z "$b" ]]; then
    if [[ "$require" == "required" ]]; then
      echo "ERROR: $rel: no bundle version found (expected $EXPECTED)" >&2
      errs=$((errs + 1))
      checked=$((checked + 1))
    elif [[ "$REQUIRE_HEADERS" -eq 1 ]]; then
      echo "ERROR: $rel: missing Base version header ( --require-headers )" >&2
      errs=$((errs + 1))
    else
      echo "SKIP: $rel (no version declaration)"
    fi
    return 0
  fi
  checked=$((checked + 1))
  if [[ "$b" != "$EXPECTED" ]]; then
    echo "ERROR: $rel: bundle $b != Base VERSION $EXPECTED" >&2
    errs=$((errs + 1))
  else
    echo "OK: $rel bundle=$b"
  fi
  if [[ -n "$EXPECTED_04" && -n "$o4" && "$o4" != "$EXPECTED_04" ]]; then
    echo "ERROR: $rel: 04=$o4 != Base 04 header $EXPECTED_04" >&2
    errs=$((errs + 1))
  elif [[ -n "$o4" ]]; then
    echo "OK: $rel 04=$o4"
  fi
}

check_file "AGENTS.md" required
check_file ".cursor/rules/base-governance.mdc" required
check_file ".cursor/rules/base-test-gates.mdc" optional
check_file ".github/pull_request_template.md" optional

while IFS= read -r tc; do
  [[ -z "$tc" ]] && continue
  rel="${tc#"$PROJECT"/}"
  check_file "$rel" optional
done < <(find "$PROJECT/docs" -name 'TestCase.md' 2>/dev/null || true)

# 所有 workflow 中钉死的 Base tag 必须与 VERSION 一致（含 base-gates / release-sca 等）
wf_dir="$PROJECT/.github/workflows"
if [[ -d "$wf_dir" ]]; then
  while IFS= read -r wf; do
    [[ -z "$wf" || ! -f "$wf" ]] && continue
    checked=$((checked + 1))
    rel="${wf#"$PROJECT"/}"
    checks_out_base=0
    if grep -qE 'path:[[:space:]]*base(-checkout)?[[:space:]]*$' "$wf" \
      || grep -qE 'repository:[[:space:]]*.*[/]base[[:space:]]*$' "$wf"; then
      checks_out_base=1
    fi
    refs="$(grep -E 'refs/tags/[0-9]+\.[0-9]+\.[0-9]+' "$wf" | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | sort -u || true)"
    if [[ -z "$refs" ]]; then
      if [[ "$checks_out_base" -eq 1 ]]; then
        echo "ERROR: $rel: checks out Base but no refs/tags/x.y.z pin (须钉 tag=${EXPECTED}；禁止 ref: main)" >&2
        errs=$((errs + 1))
      fi
    else
      while IFS= read -r tag; do
        [[ -z "$tag" ]] && continue
        if [[ "$tag" != "$EXPECTED" ]]; then
          echo "ERROR: $rel: Base tag $tag != VERSION ${EXPECTED} (升级 bundle 须同步 workflow ref)" >&2
          errs=$((errs + 1))
        else
          echo "OK: $rel Base tag=$tag"
        fi
      done <<< "$refs"
    fi
  done < <(find "$wf_dir" -type f \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null | sort)
fi

if [[ "$checked" -eq 0 ]]; then
  echo "ERROR: no version-bearing files checked under $PROJECT" >&2
  exit 1
fi

if [[ "$errs" -gt 0 ]]; then
  echo "FAILED: $errs drift error(s); see $BASE_ROOT/CHANGELOG.md" >&2
  exit 1
fi
echo "OK: Base bundle $EXPECTED synced across $checked file(s) in $PROJECT"
