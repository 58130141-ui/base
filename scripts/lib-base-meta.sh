#!/usr/bin/env bash
# 解析 Base / 业务仓机器可读版本元数据（供 sync / self-check 共用）。
# 04 文档优先：<!-- base-doc: 04=x.y.z -->
# 业务文件：<!-- base-sync: bundle=a.b.c 04=x.y.z --> 或既有散文「已同步 Base…」

extract_base_doc04() {
  local file="$1"
  [[ -f "$file" ]] || { printf ''; return 0; }
  local v=""
  v="$(grep -E '<!--[[:space:]]*base-doc:' "$file" 2>/dev/null | head -1 | grep -Eo '04=[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d= -f2 || true)"
  if [[ -z "$v" ]]; then
    # 兼容旧散文头：> 04 文档 `x.y.z` 或 > Base `x.y.z`
    v="$(grep -E '^> 04 文档 `' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
  fi
  if [[ -z "$v" ]]; then
    v="$(grep -E '^> Base `' "$file" 2>/dev/null | head -1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
  fi
  printf '%s' "$v"
}

extract_sync_meta_bundle() {
  local file="$1"
  [[ -f "$file" ]] || { printf ''; return 0; }
  local v=""
  v="$(grep -E '<!--[[:space:]]*base-sync:' "$file" 2>/dev/null | head -1 | grep -Eo 'bundle=[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d= -f2 || true)"
  printf '%s' "$v"
}

extract_sync_meta_04() {
  local file="$1"
  [[ -f "$file" ]] || { printf ''; return 0; }
  local v=""
  v="$(grep -E '<!--[[:space:]]*base-sync:' "$file" 2>/dev/null | head -1 | grep -Eo '04=[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d= -f2 || true)"
  printf '%s' "$v"
}
