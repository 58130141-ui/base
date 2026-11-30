# AGENTS

本项目依赖 **Base**（质量底座）。所有 Agent / 开发者必须遵守：

| 文档 | 路径 |
|------|------|
| 01. Architecture Constraints | __BASE_REL__/01.Architecture Constraints.md |
| 02. UI Constraints | __BASE_REL__/02.UI Constraints.md |
| 03. Code Constraints | __BASE_REL__/03.Code Constraints.md |
| 04. Test Constraints | __BASE_REL__/04.Test Constraints.md |

当前同步的 Base 版本（bundle）：`__BUNDLE__`。各文档自带版本：01 / 02 / 03 见文内；**04=`__DOC04__`**；引用条款编号时以文档内版本为准。

**测试命令（以根 `package.json` / 构建脚本为准，请填写）：** `api:test` / `web:test` / 冒烟命令：  
**覆盖率：** 若尚未接入 JaCoCo / c8：非 P0 用 `04` §2.2 三行替代；写路径 P0 须报告或变异留证。

## Cursor Rules（强制执行入口）

| 规则 | 作用 |
|------|------|
| `.cursor/rules/base-governance.mdc` | 全局：先读 Base 再改代码；合入前 `/review` |
| `.cursor/rules/base-test-gates.mdc` | 提交/PR：04 六类门禁 |

PR 模板：`.github/pull_request_template.md`（含 Base 勾选）。

## 修改流程（强制）

每次修改必须按 Base `04` §1.0：① 文档 → ② 测试用例与测试代码 → ③ 产品源码 → ④ 门禁通过再提交（通过或合法 N/A）。

## 本地约定

- 产品展示名：
- 技术标识（小写）：
- 业务模块架构文档：
