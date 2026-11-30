#!/usr/bin/env bash
# 将 Base 约束链接到业务工程（写入 AGENTS.md + Cursor rule）
set -euo pipefail

BASE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-}"

if [[ -z "$TARGET" ]]; then
  echo "用法: $0 /path/to/your-project"
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"
REL_BASE="$(python3 - <<'PY' "$BASE_ROOT" "$TARGET"
import os, sys
base, target = sys.argv[1], sys.argv[2]
print(os.path.relpath(base, target))
PY
)"

mkdir -p "$TARGET/.cursor/rules"

# AGENTS.md
cat > "$TARGET/AGENTS.md" <<EOF
# AGENTS

本项目依赖 **Base**（质量底座）。所有 Agent / 开发者必须遵守：

| 文档 | 路径 |
|------|------|
| 01. Architecture Constraints | ${REL_BASE}/01.Architecture Constraints.md |
| 02. UI Constraints | ${REL_BASE}/02.UI Constraints.md |
| 03. Code Constraints | ${REL_BASE}/03.Code Constraints.md |
| 04. Test Constraints | ${REL_BASE}/04.Test Constraints.md |

当前同步的 Base 版本：$(cat "$BASE_ROOT/VERSION")
EOF

# Cursor always-apply rule
cat > "$TARGET/.cursor/rules/base-governance.mdc" <<EOF
---
description: 业务工程必须遵守 Base 质量约束
alwaysApply: true
---

# 依赖 Base 约束（强制）

本业务工程依赖 **Base**。实现与评审时必须遵守：

- \`${REL_BASE}/01.Architecture Constraints.md\`
- \`${REL_BASE}/02.UI Constraints.md\`
- \`${REL_BASE}/03.Code Constraints.md\`
- \`${REL_BASE}/04.Test Constraints.md\`

提交前按「04. Test Constraints」六类门禁勾选（Review / 单测 / 接口 / 冒烟 / 功能 / 禁用模式扫描）；禁止违反模块依赖方向与金额/状态无审计变更。

EOF

echo "已链接 Base -> $TARGET"
echo "  - $TARGET/AGENTS.md"
echo "  - $TARGET/.cursor/rules/base-governance.mdc"
echo "  - Base 相对路径: $REL_BASE"
echo "  - Base 版本: $(cat "$BASE_ROOT/VERSION")"
