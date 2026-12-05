# 架构与经验

## 三层分工

- 客户端：常驻、观察原生卡片、等待 Ping Island 决定、校验后点击。
- CLI：确定性只读诊断和明确的客户端打开入口，不承担审批判定。
- Skill：指导 Agent 判断接入层级、升级、排障和验收，不替代后台服务。

`AccessibilityScanner → ApprovalPolicy → IslandClient → 二次扫描 → AXPress`。

`RuntimeSettings` 只保存是否希望监听；实际有效状态还要求辅助功能授权。`SMAppService.mainApp` 注册登录项，系统拒绝后不反复注册。关闭窗口只隐藏，退出本次进程不会被强制拉起。

## 最重要的经验：不要混淆三件事

1. 操作通知：告诉用户正在做什么，不控制执行。
2. 执行前 Hook：每次工具运行前触发，可以额外拦截；不是“IDE 决定需要人工审批”的事件。
3. 原生审批转发：必须发生在 IDE 已产生待审批之后，才不会改变原先自动执行行为。

将所有 PreToolUse/beforeShellExecution/beforeMCPExecution 转成 PermissionRequest 会增加额外审批。即使允许/拒绝链路实测成功，也不说明它接管了原生安全弹窗。

## CodeBuddy

历史实验包括前置 Hook 分流和原生安全层能力核验。全量转发曾造成普通操作重复审批。不要把检测命令中的危险词视为 IDE 的完整安全策略，也不要仅看 Auto Run 保存结果就说“审批已关闭”。

本仓库不分发 CodeBuddy 私有配置、包内代码或启用全量 Hook 的安装脚本。若未来有官方原生审批事件/API，应独立增加适配器，并保留原生安全层、会话和请求身份。不同版本能力必须重新查证。

## Cursor

当前实现仅识别已见的原生终端卡片。传统 Hook 与 CLI 审批实验证明的是额外审批链路，不应宣传为 IDE 全覆盖。无副作用 printf 被 Cursor 自动执行时，正确结果是岛内没有新增审批。

## macOS 与交互

临时签名构建更新可能使辅助功能授权失效。不要无变化重签名；避免给同 Bundle ID 的备份 `.app` 重复注册，备份用 zip。系统开关看似开启但实际 AXIsProcessTrusted=false，需要核对实际应用、进程和签名，不能循环重置授权。

监听已开启但当前无卡片，不应显示成“未启用”；本项目区分 `saved_monitoring_enabled`、`monitoring_enabled`、pending 和 state。卡片不完整或跨窗口有歧义时不选择“最像的”按钮。

“允许一次／会话允许／持久规则”不能混同。有些桥接 stdout 将两种允许折叠成同一个 allow，因此本原生客户端只提供一次允许，不实现永久授权。

## 与 Ping Island 集成

目前独立进程接入已有 Ping Island，未修改其安装包。未来可以向上游贡献适配模块，但需要上游同意辅助功能权限、版本兼容与发布策略。上游内置会减少一个客户端，不能消除操作系统权限或版本识别问题。
