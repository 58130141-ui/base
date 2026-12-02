# Base bundle CHANGELOG

当前版本见 [VERSION](./VERSION)。各约束文档另有文内 §版本记录；本文件汇总 **bundle** 级变更，供业务工程升级对照。

## 升级步骤（通用）

1. 读本文件对应版本条目与「破坏性」标记  
2. 更新业务工程 `AGENTS.md` 中 **bundle** 与各文档版本号（对外以 bundle 为准）  
3. 同步 `.cursor/rules/base-governance.mdc`、`base-test-gates.mdc`、`.github/pull_request_template.md`、已播种模块 `TestCase.md` 头  
4. 跑 `bash ../base/scripts/check-base-sync.sh --require-headers .`（须全绿）  
5. 冻结指纹：`check-test-artifacts.sh --update-baseline`；PR 用 `--strict`；主干用 `--exact`（`--require-headers` 已废弃 no-op）
6. Base 维护者发版：确认 git+tag；先 `scripts/check-base-self.sh`，再勾 `templates/maintainer-checklist.md`

## 1.49.0 — 2026-12-02

- **04** → `1.46.0`：**诚信与回归修补**——① osv 安装同 step 用绝对路径 `--version`（修 GITHUB_PATH 时序空转）；② Web c8 `--all --src=src` + 排除入口/vite；③ **退役** artifacts `--require-headers` 空开关；④ CI 禁 `--allow-missing-*`；⑤ release-sca 仅 `v*` tag + sync 校验全部 workflow；⑥ `sha256sum` 优先；⑦ README 去掉 coverage 占位
- **非破坏性：** 旧 CI 仍可带 `--require-headers`（no-op）
- **业务仓升级：** bundle `1.49.0`（04=`1.46.0`）；修 sca version 步；收紧 c8；发版打 `v*` tag 或 `workflow_dispatch`

## 1.48.0 — 2026-12-02

- **04** → `1.45.0`：**fail-closed 修补**——① diff-cover **按语言面**独立缺报告失败（混合变更不可互相掩盖）；② 类型-only / 非可执行行跳过；③ `osv-scanner scan source --format table -r .` + `install-osv-scanner.sh`（`$RUNNER_TEMP`+SHA256）；④ `templates/ci-release-sca.yml` 发版硬跑；⑤ §10 增 file_missing 未匹配率；⑥ self-check 验 osv 语法与 SHA256
- **破坏性（机检）：** 混合 PR 缺任一侧面报告即红；坏 osv 命令不再“存在即绿”
- **业务仓升级：** bundle `1.48.0`（04=`1.45.0`）；同步 sca 安装/命令；c8 建议 `--all`；接入或引用 release-sca

## 1.47.0 — 2026-12-02

- **04** → `1.44.0`：**diff 闸硬化**——① 变更行**分支**覆盖（JaCoCo `cb/(cb+mb)`，无分支点退回行；LCOV BRDA/DA）；② `--strict`（无 merge-base 失败）+ `-z` 路径 + `src/` 产品根；③ Web 缺 `lcov.info` **硬失败**；④ `sca` 钉装 osv 扫 pom+lock（合入 soft / 发版硬）；⑤ gitleaks 白名单收窄 + PR 声明；⑥ NFR「不考核」计数台账行；⑦ fixture 补达标/低于/注释/LCOV/`src/`
- **破坏性（机检）：** 纯前端 PR 无 LCOV → coverage 红；CI 须 `--strict`
- **业务仓升级：** bundle `1.47.0`（04=`1.44.0`）；Web 用 c8 出 `lcov.info`；同步 `.gitleaks.toml`；workflow `--strict` + osv；拆 required/soft 表

## 1.46.0 — 2026-12-02

- **04** → `1.43.0`：**残留收口**——① CI 模板 `coverage` 补 `setup-java` / `setup-node` / `npm ci`；② `gitleaks-action` 钉小版本 + 播种 `templates/gitleaks.toml`（测试夹具白名单）；③ §0.4/§2.9/发版清单补 **浏览器矩阵 / a11y**，NFR「本版不考核」**连续 ≤2 次**；④ 明确 Web 无 lcov 时 diff 行闸 soft
- **非破坏性：** 六门禁条数不变
- **业务仓升级：** bundle `1.46.0`（04=`1.43.0`）；Web `test:coverage` 开 `pipefail`；根置 `.gitleaks.toml`；钉 gitleaks；改「eight required」文案；`api:coverage` 注明 = test+JaCoCo report

## 1.45.0 — 2026-12-02

- **04** → `1.42.0`：**机检加深三刀**——① `scripts/check-diff-coverage.sh` 对 merge-base 变更行对照 JaCoCo（可选 LCOV），默认 ≥70%；② §8.2 `coverage` 须跑 diff 闸；新增 `sca` soft job（`npm audit` / osv），**发版强制**；③ §10 第二期默认目标带 + **每季度 ≥3 PR 门禁真实性抽查**
- **非破坏性：** 六门禁条数不变；SCA 不进合入 required（可升）
- **业务仓升级：** bundle `1.45.0`（04=`1.42.0`）；`coverage` job：`fetch-depth: 0` + diff-cover；加 `sca` soft；同步 AGENTS/headers；修正 branch-protection 中 coverage「占位」旧述

## 1.44.0 — 2026-12-02

- **04** → `1.41.0`：**生产就绪最小增量**——① §8.2 将 `secrets`（gitleaks）与落地后的 `coverage` 列入硬性 job；② §2.9 / `release-checklist` 补发版 NFR 预算、发布后观测窗口、灰度/kill switch、回滚演练；③ §0.4 指向发版门而非「永久不管」；④ CI 模板含 smoke `upload-artifact` + coverage/secrets job
- **非破坏性：** 六门禁条数不变；NFR/观测不进日常合入门禁
- **业务仓升级：** bundle `1.44.0`（04=`1.41.0`）；接入 JaCoCo + Node `--experimental-test-coverage` 并去掉 coverage 占位；加 gitleaks job；gitignore `smoke-artifacts/` / `data/`

## 1.43.0 — 2026-12-02

- **04** → `1.40.0`：**机检真阴性与冒烟口径**——① 未自动化 awk：`insec` 后任意新标题即停（防吞正文表假阴性）；② fixtures 覆盖 NO_HDR/NO_ROWS/BAD_CELLS/OK_EMPTY/`--allow-grow`/未钉 tag ERROR；③ `check-base-self` 断言 CI 模板含 `smoke-api` + `refs/tags/__BUNDLE__` + `--allow-grow`；④ 冒烟改为**代表主列表**（模块列表归门禁 5）；⑤ §8.2 改为硬措辞 + 私仓 Free 等价替代；⑥ diff 覆盖=变更行；变异须覆盖不同变更分支
- **破坏性（机检）：** 缺表头的「未自动化」节现在会 WARN（此前可能误绿）
- **业务仓升级：** bundle `1.43.0`（04=`1.40.0`）；workflow tag→`1.43.0`；AGENTS 写明代表主列表；smoke 失败保留/上传 `api.log`

## 1.42.0 — 2026-12-02

- **04** → `1.39.0`：**门禁机器强制加深**——① §8.2 required 增 `smoke-api`；② 覆盖率未落地**日落默认 2027-03-02**，P0 变异地板 **≥3**；③ 业务侧强制播种 `<!-- base-sync -->`；④ artifacts：扫根加 `packages/`、补 `*.spec.ts`/`*.test.js`/`*Test.kt`、未自动化表头+非空校验、`--update-baseline` 默认拒增大（须 `--allow-grow`）；⑤ 检出 Base 却无 tag 钉 → **ERROR**；⑥ 澄清 §2.6.1「命中即停」≠只测一行
- **破坏性（机检）：** 无 tag 的 Base checkout、基线抬高无 `--allow-grow`、未自动化表结构不合规 → 红；业务仓须加 `smoke-api` job 与 `api:smoke:ci`
- **业务仓升级：** bundle `1.42.0`（04=`1.39.0`）；workflow tag→`1.42.0`；补机器头；接入 smoke CI；声明覆盖率日落日

## 1.41.0 — 2026-12-02

- **04** → `1.38.0`：**机检防漂移 / 制品假阳性**——① 文首 `<!-- base-doc: 04=… -->` + `scripts/lib-base-meta.sh`（sync/self-check 共用）；② `check-base-sync` 校验业务仓 workflow `refs/tags/x.y.z`＝`VERSION`；③ `check-test-artifacts` 扫 `apps/`+`modules/`、去掉 `head -500` 截断、版本头兼容 `<!-- base-sync -->`；④ stub/§2.6.4：未自动化节无事项写「无」，禁止删节
- **非破坏性：** 六门禁条数与 §2.6 行名不变
- **业务仓升级：** bundle `1.41.0`（04=`1.38.0`）；**必须**把 `.github/workflows/base-gates.yml` 的 Base tag 改为 `1.41.0`；模块 TestCase 补「未自动化」表（可写「无」）后重算 WARN 基线

## 1.40.0 — 2026-12-02

- **04** → `1.37.0`：**§2.6.2 方法矩阵可执行化**——与 §2.6.1 同序 `#1…#9`；缺陷行瘦身并指向 `p0-write-recipes`；明确无金额状态机→#9 / 账务→#2；S 档最低交付缩水规则；矩阵增「产物 / 常见补充 / 机检词」列；账务子表增 **J 迁移/期初**；选型 #5 含特性开关
- **非破坏性：** 六门禁条数与行名集合不变（仅可执行性与边界澄清）
- **业务仓升级：** bundle `1.40.0`（04=`1.37.0`）；PR/TestCase 写主方法时改用行号

## 1.39.0 — 2026-12-02

- **04** → `1.36.0`：**产品交付优化**（退出 1.38 稳定窗口）——① §1.2 / §0.1.2 **风险档** D/S/M/P0-R/P0-W，降日常 PR 仪式、禁止降档逃责；② **覆盖率工具态**（未落地则写路径 P0 唯一合法替代=变异留证，禁空头报告）；③ §3.0 **触发表**（按改动面勾选）；④ 冒烟/功能 **产品脸**（命令名 + ML-*）；⑤ 制品 `p0-write-recipes.md`、`module-testcase-stub.md`、`scripts/report-metrics.sh`；⑥ 对外同步强调 **bundle** 号
- **非破坏性：** 既有六门禁条数不变；写路径 P0 硬项不减
- **业务仓升级：** 改 AGENTS/rules/PR/TestCase 头至 bundle `1.39.0`（04=`1.36.0`）；PR 模板增加风险档；可选跑 `report-metrics.sh`

## 1.38.1 — 2026-11-30

- **04** → `1.35.1`：**稳定窗口勘误**（不改门禁条数、不动 §2.6 行名）——§8.1 补 N/A 核对；§2.8 承认 FP `MANUAL`；§1.0/§7 与 §2「通过或 N/A」对齐；§7 脚本补 `--require-headers` 并去掉「推荐」；WARN 扩大口径统一；tag **自 1.38.0 起**；§10 一次通过率含合法 N/A；稳定窗口退出 Owner/复核约定
- **制品**：`link-to-project.sh` 按 templates 全量播种（gates/PR/FP/基线/CI/exemptions/quality-reviews）+ sync 自验；`fixtures/link-seed.sh`；Base `.github/pull_request_template.md` + `CODEOWNERS` + `base-branch-protection.md`；CI `bash -n`
- **延期（下周期）**：`report-metrics.sh`、fixtures 扩容、抽查符合率、bundle 节奏策略

## 1.38.0 — 2026-11-30

- **04** → `1.35.0`：**收口稳定版**——FP 判定形态（grep/依赖分析/人工）+白名单；§2「通过或 N/A」措辞；产品代码 diff 定义；豁免≠成本阀；TOC 全显式锚点；制品逐项列举；补 1.34.0 `退役：` 前缀
- **制品**：`--exact` 棘轮；缺头始终 WARN；`--update-baseline` 默认采集头；`fixtures/run.sh`；§10 WARN 燃尽指标；example-pr 占位符；Base 须 git+tag+CI（§9 / maintainer 首条）
- **稳定窗口：** 自本 bundle 起 **7 日内除勘误不发新机制版**（仅 typo/脚本真 bug），便于业务仓消化 1.35→1.38 升级欠账
- **破坏性：** 主干若切 `--exact`，修掉 WARN 后须缩小基线否则红；`check-base-self` 在无 git 时失败

## 1.37.0 — 2026-11-30

- **04** → `1.34.0`：**只修矛盾、不扩机制**——① 变异抽查仅写路径 P0 强制（§2.6.2 与 §1.1/§2.6.5 对齐；P2 不强制）；② 六门禁增加「不适用声明」列并与 §7 对齐；③ 门禁 6 改为引用 `templates/forbidden-patterns.md`（FP-01～07）可复现枚举
- **制品**：新增 `forbidden-patterns.md`；术语表补 WARN 基线模板路径；§2.9 稳定锚点 `sec-2-9`；去「silently」
- **明确延期**：项目 profile（demo/internal/prod）、大段去重、覆盖率流程瘦身——见 04 §0.4，下周期再议

## 1.36.0 — 2026-11-30

- **04** → `1.33.0`：工具真实覆盖度——豁免有效期按表头定位（防 $8/$9 错列）；WARN **指纹集合**棘轮（禁纯计数）；模块 TestCase 版本头强制（`--require-headers`）；`check-base-self.sh`；CI 二次 checkout Base + coverage 占位；§2.6.3 补缺陷/时钟/UI 步骤表头；§10 允许模板拆行
- **制品**：`check-test-artifacts` 指纹基线；`check-base-sync --require-headers`；`fixtures/exemptions-expired.md`；`maintainer-checklist` 补全制品清单；`warn-baseline.example.txt` 改为指纹示例
- **破坏性**：`--strict` 不再接受整数基线；缺 TestCase 版本头在 `--require-headers`/`--strict` 下计错/WARN；业务仓须二次 checkout 或 submodule 才能跑 Base 脚本

## 1.35.0 — 2026-11-30

- **04** → `1.32.0`：执行闭环（多文件 sync、artifacts `--strict`、§2.6.1 补行义务、§2.9↔§10、§8.2 CI、maintainer-checklist、术语）
- **制品**：`check-base-sync` 多文件；`check-test-artifacts --strict` / `--update-baseline`；`maintainer-checklist.md`（原 publish-checklist 改名）；`ci-workflow.yml`
- **破坏性**：`check-base-sync` 现对 PR 模板 / gates / 带版本号的 TestCase 头漂移会 **fail**（不再只校 AGENTS）

## 1.34.0 — 2026-11-30

- **04** → `1.31.0`：§1.0.1 四步序证据；P0 写/读分档；账务子勾选；角色路径；`quality-review.md`

## 1.33.0 — 2026-11-30

- **04** → `1.30.0`：§1.0 修改四步序

## 1.32.0 — 2026-11-30

- **04** → `1.29.0`：§0 导航；业财五要点；§8.1；§10；制品脚本初版

## 1.31.0 — 2026-11-30

- **04** → `1.28.0`：§1.1 P0；§2.9 发版；逃逸止损

## 1.30.0 — 2026-11-30

- **04** → `1.27.0`：`覆盖：` 唯一追溯；分层；三行替代

## 更早

- 见各文档文内版本表。
