# Base

统一质量底座：所有业务工程（如 Bondex）都应依赖并遵守本仓库中的约束文档。

## 本仓库做什么

| 文件 | 用途 |
|------|------|
| [01.Architecture Constraints.md](./01.Architecture%20Constraints.md) | 技术架构（分层+前后端）、安全、集成、可维护性、可靠性、选型、评审（业务域留给子项目） |
| [02.UI Constraints.md](./02.UI%20Constraints.md) | 整体（顶栏、列布局、详情 A/B/C、§2.7）/ 交互（脏检测、Esc、初始焦点≠触碰）/ 控件（选择器、测宽含后缀/轨宽、**附着复合短控**、静态/动态分轨）/ 国际化 / 禁止清单 |
| [03.Code Constraints.md](./03.Code%20Constraints.md) | 命名、单一职责、体积上限、输入零信任、API、OWASP Web 安全、禁止事项 |
| [04.Test Constraints.md](./04.Test%20Constraints.md) | §1.0 四步序+证据；§1.2 风险档；P0 写/读；六门禁+发版；§3 触发表；§10 度量 |
| [CHANGELOG.md](./CHANGELOG.md) | **bundle** 级变更汇总（升级对照） |

技术标识（目录/包前缀）建议统一用小写：`base`。展示名：`Base`。

## 业务工程如何依赖 Base

推荐三种方式（可组合）：

### 1）文档依赖（最低成本，必做）

在业务工程根目录 `AGENTS.md`（或 `docs/base.md`）写明：

```markdown
本项目必须遵循 Base 约束：
- ../base/01.Architecture Constraints.md
- ../base/02.UI Constraints.md
- ../base/03.Code Constraints.md
- ../base/04.Test Constraints.md
```

也可用脚本一键写入：

```bash
bash ../base/scripts/link-to-project.sh /path/to/your-project
```

### 2）Cursor 规则依赖（AI 编码时强制生效）

把 `templates/project-base-governance.mdc` 复制到业务工程：

```text
your-project/.cursor/rules/base-governance.mdc
```

并按模板内注释改成相对路径指向本 Base。

### 3）后续技术依赖（可选演进）

- Java：Base 提供 parent POM / 公共 starter（后续再建 `packages/java`）
- 前端：Base 提供共享 lint/prettier/组件规范包（后续再建 `packages/web`）

当前版本以**文档 + Cursor 规则**为主，先统一质量口径，再沉淀可执行制品。

## 版本与变更

- 当前版本见 [VERSION](./VERSION)；汇总见 [CHANGELOG.md](./CHANGELOG.md)
- 约束变更需在本仓库提交，并在业务工程 release note 中注明「已同步 Base 版本」
- 发布防漂移（Base 维护者）：`templates/maintainer-checklist.md`
- 业务发版：`templates/release-checklist.md`

## 制品脚本（建议业务工程 CI 接入，见 04 §8.2）

```bash
# Base 维护者发版前
bash scripts/check-base-self.sh
# 业务工程
bash ../base/scripts/check-base-sync.sh --require-headers .
# 缺版本头始终 WARN 并进指纹（artifacts 的 --require-headers 已废弃 no-op，可省略）
bash ../base/scripts/check-test-artifacts.sh --update-baseline .
bash ../base/scripts/check-test-artifacts.sh --strict .   # PR
# bash ../base/scripts/check-test-artifacts.sh --exact .  # 主干
# §10 最小取数（粘贴 quality-review）
bash ../base/scripts/report-metrics.sh .
```

写路径 P0 配方：`templates/p0-write-recipes.md`。新模块 TestCase 脚手架：`templates/module-testcase-stub.md`。  
示例工作流：`templates/ci-workflow.yml`（coverage = 报告 + `check-diff-coverage.sh --strict`；发版 SCA = `ci-release-sca.yml`，打 **`v*` tag**）。

## 目录结构

```text
base/
  README.md
  VERSION
  CHANGELOG.md
  01–04.*.md
  templates/   # exemptions / release / example-pr / quality-review / maintainer / ci-workflow / warn-baseline.example
  scripts/     # link-to-project / check-base-sync / check-test-artifacts / check-base-self (+ fixtures/)
```
