# Approval Bridge

将 **Cursor 已出现的受支持原生审批** 转发到现有 Ping Island，在用户点“允许一次／拒绝”后操作同一张原生卡片；原本自动执行的操作不增加审批。源码包含终端、工作区外文件、固定 Cursor 3.32.24 的完整参数 MCP、3.32.25 的原生动作摘要和新版文件，以及 3.34.23 / 3.35.11 的完整风险栈候选适配（终端、MCP、摘要、文件，含 Agents 窗口审批卡），以及 Agents 窗口提问托盘的只读提醒。**本仓库尚未完成按卡片类型逐项留证的真实 Cursor + Ping Island UI 端到端验收**，不能把隔离测试通过视为全部功能已接通。

这是 **macOS 实验性客户端 + 诊断 CLI + 运维 Skill**，不是 Cursor 插件，也不是 Ping Island 官方组件。当前不宣称支持所有审批。CodeBuddy 的接入经验保留在 Skill/文档，**未内置 CodeBuddy 原生转发适配器**。

## 能力与边界

- 菜单栏常驻；关闭窗口不退出；监听选择持久保存，登录自启动需主动勾选。
- 多窗口扫描，要求唯一、完整、可见的已支持卡片；多个待审批请求不能用一次批准批量放行。
- 文件审批显示完整路径、Edit/Create 类型及原生外部文件警告，但不主动读取文件或校验隐藏 diff；应先在 Cursor 核对修改，再决定是否批准。
- 待审批没有总等待截止：只要原卡片仍唯一、完整、可见，就会自动续发，不因错过提示被永久屏蔽。
- 每代岛内请求仍只有 90 秒有效，采用包含系统睡眠的连续时间；到期换新 UUID，旧决定拒绝。回传后重新校验进程、窗口、按钮和完整内容。
- 断连或关闭提示后按 2–30 秒退避重新展示；窗口/卡片不可见时安全暂停，重新识别后恢复。菜单提供“重新展示当前待审批”。
- 续期可能有短暂 UI 切换；不修改 Ping Island 自身的收起/显示逻辑，不能保证其面板始终展开。
- 不使用固定坐标、回车模拟、远程调试端口或应用包补丁。
- 未授权、卡片变化、读取失败、多个候选、断连：不点击，保留 Cursor 原生确认。
- 不包含永久放行、风险白名单、业务脚本、账号配置或内部 MCP。
- 终端识别要求已知根、完整正文及唯一的专属原生 Run/Skip；新版摘要和文件候选使用独立的严格布局校验，不靠泛化按钮文字。
- 3.32.24 完整参数 MCP 必须保留完整 JSON 与原生风险说明；3.32.25 动作摘要模式**不具备完整参数或页面目标信息**，弹窗明确提示该限制，不推断隐藏内容或安全等级。
- 新版文件候选保留完整路径和原生警告，Settings 不是批准目标；文件校验失败不回退摘要。未知布局、沙箱提权和信任提示不支持。
- Agents 窗口的 **提问托盘**（问题 + 字母选项 + Other... + Skip/Continue）不是审批，永远不会成为允许/拒绝候选。桥接只向 Ping Island 发送一条只读提醒（仅问题正文和选项数量，不含任何选项文字、不读取已勾选状态或自由输入答案），不提供任何可点击的作答按钮；提醒按 Ping Island 的“已转交终端处理的问题”通道发送（`suppress_in_app_prompt=true`、无 intervention），因此灵动岛会像审批一样自动展开、播放提醒音并显示注意力指示，但卡片上没有任何作答控件；点击提醒列表里的该行会打开 `approvalbridge://focus?q=<token>` 回到本应用，由桥接聚焦发起该问题的 Cursor 窗口并把托盘滚动到可见位置，作答仍在 Cursor 内完成。提醒不回应答而消失时会结束对应的 Ping Island 会话。
- Agents 窗口的 **后台会话待审批**：Cursor 会把已暂停等待用户处理（`awaiting: approval` 或 `input`）但当前未显示的会话写入 `~/Library/Application Support/Cursor/molten/interrupted-turns.json`。桥接只读该文件（加上会话的 `meta.json` 标题/工作区），并可选地读取被动 hook 记录（`tools/cursor_hook_observer.py` 只追加记录并始终返回 `{}`，不拦截、不改变 Cursor 自动执行规则；自动放行的调用不会转发）得到正在等待的工具摘要，向 Ping Island 发送一条可自动弹出的只读提醒。点击提醒会激活 Cursor 并在会话侧边栏按下标题匹配的会话项（只按已存在的 AXPress 元素，不模拟键盘或坐标），切换到该会话后由常规原生卡片流程转发真正的审批。当前可见会话已有原生审批候选在转发时不重复提醒。该能力仅在合成夹具与文件解析层面验证，真实界面切换尚未逐项验收。
- 中英文文案使用固定词表：支持“运行／跳过／设置”、中文文件动作和“运行中 服务 中的 工具”等模板；支持中英混排，路径、JSON 和风险说明保持原文。中文文件警告仅支持有限候选句式，不做关键词猜测；中文实机 UI 尚未逐类验收，原有版本及结构限制不变。

**支持版本与真实验收边界见 [compatibility](docs/compatibility.md)。安全模型见 [SECURITY](SECURITY.md)。**

## 构建

要求：macOS 14+、支持 Swift 5.9+ 的 Xcode Command Line Tools、Python 3.10+（CLI/测试），运行时仅使用系统框架和 Python 标准库。

```sh
make build
make test
```

产物：`build/Approval Bridge.app`。构建/测试不会启动客户端、注册登录项、授予辅助功能权限或点击 IDE。测试在本项目内创建隔离 Unix socket（`build/s-*` 和 `.gate-*`），结束后清理；过长的工作区路径需换成较短路径后测试。

只做验证、不重打已签名应用包：`make test build/ApprovalBridge`。原始属性图对照报告可运行 `./build/bridge-tests --probe-scanner build/raw-scanner-report.json`；它执行生产扫描代码，但使用隔离系统响应，不读取真实 Cursor。修改源码不等于当前已安装客户端已生效。

开发构建默认 ad-hoc 签名。修改后签名身份可能改变，需要重新添加辅助功能权限；未改源码时增量构建保留签名。面向普通用户发布必须稳定签名与公证，见 [发布清单](docs/releasing.md)。

## 首次使用

1. **先停止其他同类桥接程序**，避免两个客户端竞争同一审批。新项目使用独立 Bundle ID，不自动迁移或替换既有原型。
2. 打开已构建应用：
   ```sh
   python3 -B cli/approval_bridge.py open --app 'build/Approval Bridge.app'
   ```
3. 在应用中请求辅助功能授权，在系统设置选择**这份实际运行的应用**。工具不自动修改系统权限数据库。
4. 菜单栏选择“开启监听并记住”。初始默认暂停。需要自启动再勾选“登录时自动启动”。系统若要求批准，使用菜单内系统设置入口。
5. 在 Cursor 保持受支持的待审批卡片展开，确认岛内动作、路径/命令与原卡片一致；文件审批须另外核对拟修改内容，然后选择允许一次或拒绝。

用户选择拒绝将操作卡片原有 Skip；是否中止后续任务仍由 Cursor 决定。自动恢复的是监听，不是批准。

**不要直接将原型的 `.app`、偏好或授权复制过来。新版本需单独验收；不建议同时运行原型与本项目。**

## 只读诊断进程

需要排查“看得见原生按钮却没转发”时，可在退出同一客户端后明确启动：

```sh
open 'build/Approval Bridge.app' --args --diagnostics-only
```

它仅统计已授权读取中的固定标记和按钮来源类别，不发 Ping Island 请求、不操作 Run/Skip、不改原监听或登录项选择。原生审批此时仍在 Cursor 内确认。诊断开关只能暂停/恢复本次采集；正常退出后，不带此参数启动才回到原模式。系统辅助功能权限仍然必须由用户授予。`monitoring_enabled=false` 在此模式是预期结果，检查 `diagnostics_only` 和 `diagnostic_sampling_active`，不能误报为客户端失效。

## CLI

不安装也可直接运行：

```sh
python3 -B cli/approval_bridge.py status --json
python3 -B cli/approval_bridge.py doctor --app 'build/Approval Bridge.app' --json
python3 -B cli/approval_bridge.py inspect --json
```

可选安装到你自己的 Python 虚拟环境：`python3 -m pip install .`，之后使用 `approval-bridge`。

- `status`：脱敏状态与新鲜度，停机或超过 30 秒的状态不会报告正常。
- `doctor`：检查状态、权限、监听、socket 类型/所有者，可核验指定应用签名；不发测试审批。
- `inspect`：只有窗口编号、计数、按钮类别，不输出命令或窗口标题。
- `open --app …`：明确打开指定构建应用，不默认启动监听或登录项。
- CLI **没有**任意 `approve`、自动授权、风险白名单、直接修改偏好的命令。暂停/恢复/退出/自启动在菜单管理。
- 退出码：`0` 成功，`1` 未就绪/无状态，`2` 输入或状态不可信。`--status-file` 只用于本地离线夹具。

正常状态文件：`~/Library/Application Support/ApprovalBridge/status.json`，目录权限 `0700`、文件 `0600`。socket 默认 `/tmp/island.sock`；必要时通过 `APPROVAL_BRIDGE_SOCKET` 环境变量指定本机 socket。更换 socket 必须核实服务来源，同 UID 检查不能防御同一账号的恶意进程。

## Skill

`skills/approval-bridge-ops/` 是自包含 Skill，包含审批层级判断、诊断、版本升级和无副作用验收流程。按你的 Agent 的 Skill 安装方式复制此目录；本项目不自动安装进 CodeBuddy/Cursor，也不更改它们的 Hooks。

## 源码打包

```sh
make package
```

生成 `dist/approval-bridge-0.4.2-source.zip` 与文件摘要。采用源码白名单，拒绝 symlink，检查部分私钥标记、当前 home 路径及特定内部域名，排除构建产物和运行记录。检查不覆盖所有凭据或内部地址，也不会自动约束 Git 暂存区；发布前仍须核对实际提交清单及权属。

## 目录

- `Sources/ApprovalBridge/`：Swift 客户端、协议、安全校验、偏好/登录项。
- `cli/`：Python 标准库诊断工具。
- `Tests/`：合成卡片、模拟本地 socket、CLI 和偏好测试。
- `skills/approval-bridge-ops/`：接入与排障经验。
- `docs/`：架构、兼容边界、发布检查。

## 开源状态

源码采用 MIT，参见 `LICENSE` 和 `NOTICE`。本仓库仅提供**实验性源码**，尚未发布经过完整实机验收、稳定签名及公证的二进制版本。贡献或再分发前请确认代码权属、版权署名和第三方使用条款。请勿把“测试通过”描述成“所有 Cursor/CodeBuddy 审批均已适配”。
