<!-- base-sync: bundle=__BUNDLE__ 04=__DOC04__ -->

## Summary

-

## Base 门禁（04.Test Constraints v__DOC04__ / bundle __BUNDLE__）

- [ ] **风险档（§1.2）：** D / S / M / P0-R / P0-W：（写出）
- [ ] §1.0 四步序 + §1.0.1 证据：A / B / C / D：（写出）
- [ ] 已执行 `/review`，无未关闭**阻断**（或已豁免并说明）
- [ ] §1.1：非 P0 / 只读可见性 P0 / 写路径 P0
- [ ] 六门禁各项：通过 **或** 不适用（理由：）；§1.1 P0 强制子项不得不适用
- [ ] 单元 / 接口 / 冒烟（**命令名**）/ 功能（**ML-***）：通过或 N/A；`覆盖：` 已标
- [ ] 覆盖率：已落地命令 / 未落地+P0 变异留证 / 非 P0 三行替代；纯布局行仍按行覆盖（不达须补测或豁免）
- [ ] Web c8 排除清单若有变更（`--exclude` / 入口文件）：**理由**
- [ ] 禁用模式：`check:patterns`（FP-01～07：PASS / MANUAL+留证 / 豁免）
- [ ] `bash __BASE_REL__/scripts/check-base-sync.sh --require-headers .`
- [ ] `bash __BASE_REL__/scripts/check-test-artifacts.sh --strict .`
- [ ] 上生产时另勾 §2.9 / `__BASE_REL__/templates/release-checklist.md`；发版 SCA：打 **`v*` tag** 或 `workflow_dispatch` → `release-sca`

## 豁免（如有）

- 原因 / 风险 / 补测计划 / 负责人 / 有效期（台账编号）：

## 安全扫描白名单（如改 `.gitleaks.toml`）

- [ ] 无改动 / 有改动：新增 path 或 regex：**理由**（禁止无说明整目录放行 docs/ 或全部测试）
