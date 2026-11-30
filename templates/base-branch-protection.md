# Base 仓库分支保护（最小清单）

> 复制到托管平台设置；不自动生效。对照 `01`「变更须走 Base 仓库评审」。

## `main` / `master`

- [ ] 禁止直接推送（或仅维护者）
- [ ] 合入须 PR；至少 1 名 CODEOWNERS 审批
- [ ] Required checks：`base-self`（`scripts/check-base-self.sh`，含 `bash -n` + fixtures）
- [ ] 合入后打 tag = `VERSION`（自 bundle `1.38.0` 起；`check-base-self` 校验）

## 稳定窗口

见根 `CHANGELOG.md` 当前条目；窗口内除勘误/脚本真 bug 外不发新机制版。
