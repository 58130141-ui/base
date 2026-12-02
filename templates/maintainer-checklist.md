# Base 维护者发布检查清单（防漂移）

> **仅 Base 仓库维护者**在 bump `VERSION` / 改门禁条数或章节号时使用。  
> 业务工程上生产请用 [release-checklist.md](./release-checklist.md)（`04` §2.9），勿与本清单混淆。  
> **勘误版**（不改门禁条数、不动 §2.6 行名）：至少跑 `check-base-self.sh` + 同步业务仓版本头；本清单可缩略。

- [ ] **仓库底座：** Base 为 git 仓库；本 bundle 已打 **同名 tag**（自 `1.38.0` 起）；CI 跑 `check-base-self.sh`
- [ ] **先跑** `bash scripts/check-base-self.sh`（须全绿；含 `bash -n`、fixtures、`link-seed`）
- [ ] 相关约束文档文内版本号已升，且文内 changelog 有行；弱化条款摘要带 `退役：` 前缀
- [ ] 根 `VERSION` 与 [CHANGELOG.md](../CHANGELOG.md) 已记 bundle 摘要
- [ ] `04.Test Constraints.md` 含机器头 `<!-- base-doc: 04=x.y.z -->`（与文内版本一致）
- [ ] 若改 04 门禁数/章节号/§2.6 行名：同步 `04` §0、§7、§8.1；TOC `sec-*` 锚点仍可解析
- [ ] 检查 `scripts/link-to-project.sh`：**生成物集合**仍含 AGENTS、governance、test-gates、PR 模板、forbidden-patterns、warn-baseline、base-gates.yml、exemptions（勿只看文案）
- [ ] 检查 `templates/` 全套（含 `project-*`、`base-branch-protection.md`、`forbidden-patterns.md`、本清单）
- [ ] 检查 `.github/`：`pull_request_template.md`、`CODEOWNERS`、`workflows/base-self.yml`
- [ ] **业务仓 CI：** `.github/workflows/base-gates.yml` 的 `refs/tags/<bundle>` 与本 `VERSION` 一致；检出 Base 未钉 tag 为 ERROR；**8 required**（含 `coverage --strict` / `secrets` 钉 SHA）；根窄白名单 `.gitleaks.toml`；`sca` soft（osv+npm）；发版清单含 browser/a11y + 不考核计数台账
- [ ] 业务工程版本头已同步（含 `<!-- base-sync -->`）；本地跑 sync / artifacts `--exact`（基线抬高须 `--allow-grow`）
- [ ] 豁免/缺头/播种 fixture：`bash scripts/fixtures/run.sh` 与 `link-seed.sh`
