# Base 维护者发布检查清单（防漂移）

> **仅 Base 仓库维护者**在 bump `VERSION` / 改门禁条数或章节号时使用。  
> 业务工程上生产请用 [release-checklist.md](./release-checklist.md)（`04` §2.9），勿与本清单混淆。

- [ ] **仓库底座：** Base 为 git 仓库；本 bundle 已打 tag（与 `VERSION` 一致）；CI 跑 `check-base-self.sh`
- [ ] **先跑** `bash scripts/check-base-self.sh`（须全绿；含 fixtures）
- [ ] 相关约束文档文内版本号已升，且文内 changelog 有行；弱化条款摘要带 `退役：` 前缀
- [ ] 根 `VERSION` 与 [CHANGELOG.md](../CHANGELOG.md) 已记 bundle 摘要（含升级步骤/破坏性标记/稳定窗口，若有）
- [ ] 若改 04 门禁数/章节号/§2.6 行名：同步 `04` §0、§7、§8.1；TOC `sec-*` 锚点仍可解析
- [ ] 检查 `scripts/link-to-project.sh` 生成文案是否仍正确
- [ ] 检查 `templates/` 全套：`AGENTS.md`、`project-base-governance.mdc`、`exemptions.md`、`example-pr.md`（无写死版本）、`release-checklist.md`、`quality-review.md`、`ci-workflow.yml`、`warn-baseline.example.txt`、`forbidden-patterns.md`、本清单
- [ ] 检查 `scripts/`：`check-base-sync.sh`、`check-test-artifacts.sh`（含 `--exact`）、`check-base-self.sh`、`link-to-project.sh`、`fixtures/run.sh`
- [ ] 业务工程 `AGENTS.md`、`base-*-gates.mdc`、PR 模板、**全部**模块 TestCase 头已同步
- [ ] 本地跑：`bash scripts/check-base-sync.sh --require-headers /path/to/business-project`
- [ ] 本地跑：`bash scripts/check-test-artifacts.sh --update-baseline --require-headers`（发版重算，只许缩小）后 `--exact --require-headers`
- [ ] 豁免/缺头 fixture：`bash scripts/fixtures/run.sh`
