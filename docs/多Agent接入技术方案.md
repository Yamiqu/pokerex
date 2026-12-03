# 格渡 PaneFerry · 已有窗格中的多 Agent 接入

**2026-12-02 · 已批准进入开发**　[产品负责人的评审结论](多Agent方案评审.md)
需求依据为 [PRD v0.2「已有窗格中的多 Agent 会话」及 M01–M07](<PRD iPhone 产品设计/Rex iPhone 产品需求文档.md:89>)。实施对象是用户在普通 Rex 窗格里按日常方式启动、已聊过至少一轮的 Codex、agy 和 Claude Code。格渡可在它们启动以后加入。保留原进程、原对话、Mac 布局与各 Agent 的授权策略。

**建议采用按目标绑定、按动作开放的方案。** Rex 指认终端；Agent 的本机接口指认对话、消息和请求。只有能把两种身份对应起来，才把结构化内容放入该窗格。Codex 优先验证原 TUI 所用 App Server，Claude 优先使用进程登记及交互事件，agy 优先验证 ACP 对已有 TUI 的订阅语义。Build 2 由格渡创建 Codex 的单上游路径继续工作。三种手工启动路径分别验收。

## 1. 本次实证及能力矩阵

在独立 Rex Server 的三个普通 shell 窗格手工式启动 CLI。Rex 0.1.0-preview.25，API revision 24。使用独立 HOME、工作目录和 socket，两个模型服务只监听本机回环。本轮未读取用户现有会话、搬运登录凭据或修改全局配置。下表中的“探针”均为 Mac 侧客户端，本轮未运行新 iPhone 功能。PM 已允许后续在任务自建窗格内使用本机 CLI 的常规登录。

| 已有窗格 | 身份与历史 | 原活动回复 | 发回原 TUI | 工具、指导、中断、审批 |
| --- | --- | --- | --- | --- |
| Codex 0.172.0 | **条件实证。** 手工启动的 TUI 显式连接任务 Unix socket。原窗格的 `/status` 含完整 thread UUID；第二连接按该 UUID 读到桌面输入。 | 同一 socket 上的第二客户端 `thread/resume` 原 UUID 后，收到下一桌面轮的 `turn/started`、`item/agentMessage/delta`、`turn/completed`。 | 第二连接 `turn/start` 的唯一标记出现在原 Rex TUI；原前台 PID 未变，原线程中相应 user item 恰好 1 条。模型回复来自 Responses 夹具。 | 本轮未验证手工窗格的 steer、interrupt、工具字段完整性或第二连接的审批所有权。受控 Codex 的既有结果单列。无参数 `codex` 的端点发现亦待验。 |
| agy 1.5.21 | **协议实证。** `agy acp --stdio` 的 `initialize` 返回协议 1、`loadSession=true` 及 `sessionCapabilities.list/load/resume`。独立 `agy` TUI 的前台进程可定位，停在登录选择页。 | 未验证。此空环境的 `session/list` 返回 JSON-RPC `-32603`，没有可供打开的样本。 | 未验证。新 ACP 进程能接受协议调用，尚未证明它能向桌面正在使用的活动实例投递。 | 工具更新、cancel、权限请求归属均待同一活动轮实证。当前只可承诺 Rex 终端；指定历史成功回放后才开放历史页。 |
| Claude Code 2.1.332 | **条件实证。** 交互式 TUI 使用任务级 `--settings` 和显式 `--session-id`。`claude agents --json` 返回 `pid,startedAt,kind,sessionId,status,cwd,name`；该行 PID 等于 Rex 前台 PID，sessionId 等于交互 hook 上报值。 | 本机 Messages 夹具驱动真实 TUI。短回复仅收到一次 final；长回复在同一 session 收到 `MessageDisplay` 的 0、1、2 三个非 final 批次及第 3 个 final；还观察到 `UserPromptSubmit`、`Stop`。此路径要求原 TUI 已加载 hook。 | 探针只在任务窗格操作了原生输入框。尚未证明第三方接口可安全向任意已运行的普通 Claude TUI 递交消息；结构化发送暂关。 | `MessageDisplay` 只提供显示事件。`PreToolUse/PostToolUse` 和 `PermissionRequest` 的数据、决定归属、并发行为单测。没有可信决定权时显示来源并提供原终端。 |

**复现依据。** 建立空测试目录和专用 Rex socket，在其中打开三个普通 shell。所有 Rex 观测显式指定 `-S unix://… -s SESSION -b BLOCK`。每次记录 `block call … process '{}'` 的前台身份；测试结束只关闭自建资源。以下为协议层的最小对照，标记文本仅作测试断言，产品不扫描聊天寻找匹配。

1. **Codex**　在隔离 CODEX_HOME 将 Responses 指向本地夹具。启动 `codex app-server --listen unix://绝对路径`，从测试 shell 运行 `codex --remote unix://同一路径`。桌面先发 A；第二客户端以 Unix socket 上的 WebSocket 进行 `initialize`，读原 thread，再订阅并等桌面发 B，最后从该客户端发 C。对照 B 的原生活动事件、C 在原窗格可见且仅出现一个原生用户项、TUI 的 `/status` 与前台 PID。直接对该测试 socket 使用 `app-server proxy --sock` 写逐行 JSON 的尝试未取得握手；成功样本使用 WebSocket。
2. **agy**　在临时数据目录执行 `agy acp --stdio --disable-telemetry`，发送 `initialize` 后以该工作目录调用 `session/list`。本次后端指向本机不可用端点，错误码只说明这轮没有取得会话。下一次在已常规登录的任务窗格先留历史，再对选定的完整 ID 验证回放与活动流。官方协议的 load 可通过 update 回放旧内容，resume 可恢复上下文；两者仍需后续桌面标记来证明正在订阅原实例。[ACP 会话生命周期](https://agentclientprotocol.com/protocol/v1/session-setup) · [agy 的会话选择与恢复](https://antigravity.google/docs/cli/commands/resume/)
3. **Claude**　隔离设置中仅给该测试交互进程挂观察 hook，返回时保留原显示和权限行为。本地 Messages 流分段发送含换行的长文本；按 `session_id/turn_id/message_id/index/final` 对照。短答只有一个批次，长答在结束前多批可见。还需用普通无参数已运行 TUI 验证登记、历史及可选接入的生效时机。[Claude Code 的 MessageDisplay 与权限事件](https://code.claude.com/docs/en/hooks#messagedisplay)

## 2. 从 Rex 窗格绑定到原对话

Mac 先核对配对的 Mac 身份、Rex server instance、session/window/block 及本机 terminal creator。读取目标前台进程的可执行路径、PID、启动时间和终端归属。shell 子 PID 可能长期不变；启动器、前台子任务及 PID 复用必须能区分。为每次已确认的运行生成 run 标记和绑定代数，关联 Agent 类型、完整原生 conversation ID，以及本机端点或事件源的实例标识。只缓存必要元数据，列表刷新继续合并；发写操作前只定点核验目标。

| Agent | 自动绑定依据与人工关联 | 原活动轮订阅和写入的准入条件 |
| --- | --- | --- |
| Codex | 找到可证属于该 TUI 的本机 daemon/端点，核对 Unix socket 所有者、实例及 TUI 的原生 thread ID。共享 daemon 可同时载入很多线程。`thread/loaded/list` 只列候选。自动关联缺证据时，让用户在 Mac 原 TUI 主动查看 `/status`、在格渡选完整 UUID；用户指定后先开放已核实的历史。 | 对已加载且身份一致的原 thread 实测订阅，无需重启 TUI。分页走 `thread/turns/list`，确认 owner、当前 turn 和空闲状态才开放 `turn/start`；指导需 `expectedTurnId`，中断也必须命中原 turn。普通启动、共享 daemon 和独立进程各测一次。`codex queue`、另起 stdio 或按 ID 恢复磁盘历史都不能单独证明原 TUI 已收到。 |
| agy | Rex 先识别可执行文件。用厂商接口列出本次授权范围的对话元数据；由原 TUI 可核实的 conversation ID 或用户明确选择建立历史关联。目录、标题、最近修改时间和短 ID 只辅助选择。同目录多个候选全部保持待关联。 | 对隔离测试先查同 ID 的 `session/load` 回放边界；从桌面发下一轮后，观察 ACP 客户端是否在结束前收到该轮的 `session/update`。再以测试标记单独验证 `session/prompt` 是否投到原 TUI；`session/cancel`、工具与 `session/request_permission` 也按各自来源校验。若恢复会另起 worker、抢占原 TUI 或需要厂商云中转，停用该控制路径。 |
| Claude | 在本机进程登记表按精确 PID/启动时间/可执行实例关联完整 sessionId。事件上报还须校验本机发送者、祖先进程与 Rex 窗格、允许的 transcript 路径及 sessionId。授权读取选定主会话的 transcript；子 Agent 的 transcript 独立标识。裸进程没有 hook 时，先测登记和持久记录可用性。 | 已订阅的 `MessageDisplay` 提供活动文本，prompt/tool/stop 事件与 transcript 对账。既有进程若允许用户在原 TUI 显式加载会话级观察配置，验证同 PID 生效后升级；否则维持该进程的现有能力。优先查厂商本机的原会话输入接口。`--resume`、print/SDK 新进程、后台 `attach` 都不能充当普通前台会话的写入凭据。 |

**冲突及换绑。** 同一 PID 可换线程，同一 block 可换进程，同一 thread 可在多个客户端打开。任何一个所有权条件失效，立即停订、撤回动作能力、作废旧 lease 下的写资格；原草稿、阅读位置、旧审批及历史仍属于旧目标。没有唯一证据时显示「关联会话」，列原生 ID、设备、窗格、项目及会话时间，只在用户选定后读该历史。菜单、模式、权限弹窗、桌面已有未发草稿或未知输入焦点一律保留在原 TUI。Rex 的前台查询与 send / send-key 是分离调用；若没有原生可寻址提交或可证的原子目标与编辑态校验，结构化发送保持关闭，由用户主动进入终端。终端本身继续校验本代屏幕和目标。

**在活动轮中途加入。** 本次 Codex 正例是先订阅、再由桌面发下一轮。三种 Agent 还要各做一次逆序测试：桌面先发慢回复，第一批出现后手机才进详情。Mac 先登记订阅并暂存事件，读同一 conversation/turn 的历史快照，再按原生 item、批次或可比较游标补齐。验证首段不丢、重叠只显示一次，并在完成事件之前从手机实际看到增长。若接口无法给出对账边界，先展示带时间的快照，等下一个可信活动轮再升级为实时。

**Claude 的下一项写入试验。** 当前 CLI 帮助将 `attach` 限定为后台 session，未列出按普通前台 sessionId 发消息的命令。先在自建普通窗格按 registry 定位 A，分别让 A 处于空输入、已有草稿、工具菜单三种状态，以只读探针检查厂商有无可验证的输入就绪状态和原子提交接口。若有，只在空输入试一次普通多行文本；以原 PID 的 `UserPromptSubmit`、相同 sessionId 的用户项和原 TUI 回复三者对照。任一条件缺失即关闭聊天发送；手机仍可由用户显式切到原终端。审批始终走独立的原生请求验证。

## 3. Mac、协议与手机的实施范围

- **Mac companion。** 扩展现有 `inventory/locate/capability` 和 Codex 受控适配，分别提供发现候选、核实运行、分页读取、活动订阅及逐动作能力。由同一绑定实例服务 detail、历史、通知和操作。旧 SQLite `bindings` 以 block 为主键；增加版本化绑定和事件游标，迁移已有受控记录，旧历史仅授予原来能证明的能力。新 adapter 不接管进程生命周期，断开观察者不结束 Agent。
- **事件与工具。** Mac 输出有归属的消息、增量、工具开始／完成、可用的输出／退出码／逐文件 diff、审批／提问及其解决事件。保留原生 turn、message、tool、request ID 和顺序，按绑定代数、来源、事件 ID 或可信游标去重。Claude 批次按 message + index 合并；final 与 transcript 完成记录对账。agy load 回放与在线更新分别记游标。没有稳定增量 ID 时，以权威快照替换当前项；无法对账就重读该段历史。缺退出码、diff 或选项时只画已取得的字段。Rex VT 网格、普通输出和 blocked 状态只供终端／等待提示。
- **能力与界面。** catalog/detail 明示 Agent、关联状态、历史更新时间、实时读、发送、指导、中断和逐请求可答能力。RN 列表标注 Mac/窗格/类型。未知 Agent、普通 shell、未关联时默认终端；已验证历史显示「只读历史」；仅能观察当前轮显示「实时只读」；动作按位开放。Mac 再做相同校验。旧客户端只理解 live/history/terminal：新 Agent 默认投影为 history 或 terminal，不向旧版暴露宽泛的 live 权限。
- **切换。** 沿用同一详情的两个视图、160 ms 可中断原生动画和 Reduce Motion 即时切换。最后一次点按决定可见视图。聊天按 turn 与行内偏移或底部跟随恢复；终端独立保留双轴偏移；中文多行草稿及编辑版本按完整目标保存。切换只移动手机焦点，收起无关键盘，保留键盘安全区；不改变 Mac 窗格焦点或尺寸。每次进入与重连分别重置聊天和终端的访问代数；旧回调可留下阅读缓存，不能解锁输入。历史前插保留可见行，离底新增内容显示「回到最新」。
- **回执和抢答。** 手机先可靠落盘 opID、目标、草稿版本及动作摘要；Mac 复用 SQLite 唯一回执，登记 dispatching 后才调用原生动作。重复请求核验摘要，冲突拒绝；查回 completed 只清理相同版本草稿。持久化成功前崩溃且动作可能生效则记 unknown，重新核对原生记录，禁止自动再发。Mac 自己输入和手机流都以原生用户项为最终依据；相同正文可以是两条合法消息，不能按正文去重。
- **审批和提醒。** 绑定 run、conversation、turn、原生 request 与可选决定。若原协议允许，对同一待处理请求仅让一次决定生效，以原 Agent 解决事件为准；桌面先完成时，旧通知进入原结果。若第二连接拿不到请求、抢答优先级不明、同步 hook 会挡住桌面审批，或仅能以回车模拟决定，则只显示已知状态及「前往终端」。保留原生策略，任何一次性批准不能扩大为永久授权。终端回车带 lease 与序号，失联后不重放。
- **重连与隐私。** 延用同网 mTLS、独立中继透传端点加密流量、设备撤销和本地文件保护。Agent 的控制 socket、日志读取及 hook 均在 Mac，只有已配对设备可通过已授权的 PaneFerry RPC 操作。连上后先重验原目标、查 opID、补游标缺口及本代网格，再逐项开放输入。中继／通知只见路由和不透明事件；诊断仅留错误类别、匿名关联标记、计时及计数，排除聊天正文、命令、环境和凭据。

## 4. 审核后的验证顺序与发布判定

第一步用三个日常启动命令建普通测试窗格，各先留一轮历史，再打开格渡。正常登录由原 CLI 使用；只操作任务资源。优先解决裸启动绑定与原活动轮归属，再接 RN 动作按钮。不能达到该等级仍可交付较低等级，逐 Agent 列明缺口。第二步在真实 iPhone 的 Release 上走生产配对与操作路径，直连和独立隔离中继各跑一次；最后提交候选及开发证据给 Tester 独立验收。

| PRD | 最小实测与判定 |
| --- | --- |
| M01 · Codex | 裸 `codex` 入场前已有历史；证实原 TUI 的 thread 和服务实例。桌面发 A，手机在结束前观察增量；手机发 B，原 TUI 可见并仅新增一项。普通启动结果与显式 socket、格渡受控三种启动分别报告。 |
| M02 · agy | 已登录的普通 `agy` 留历史，明确取得 conversation ID；第二客户端先完成回放，再让桌面发慢回复。区分旧回放、真正活动轮和独立 worker。手机发 B 后检查原屏、原实例及持久记录；另测权限事件归属。 |
| M03 · Claude | 裸 `claude` 与已加载观察 hook 的 TUI 分开。比对原 PID、sessionId、历史、至少两个非 final 批次与结束顺序；在桌面已有半段草稿、权限弹窗和切线程时尝试手机发送，必须保持原输入和菜单。安全提交未证实则维持实时只读或历史。 |
| M04 · 身份冲突 | 每类同目录开两个同名窗格 A/B。只在 A 造审批或标记；测试候选多选、A→B→A、同窗格换进程、同进程换对话、退出回 shell。检查旧订阅、草稿、输入和通知的原目标。任何串读或串写阻断发布。 |
| M05 · 阅读与动画 | 大字号、中文输入法／键盘安全区，长历史、中途增长和 150×75 终端；测 A→B→A 的可见行与两轴坐标。普通／连续打断／Reduce Motion 各串行 30 次，记录抬指到首个可见变化、CADisplayLink 首帧 p50/p95、最大间隔、最终模式；比对同设备 Build 2，视频检查白屏、焦点与意外输入。终端本次新屏到达前实际点按应产生 0 次写入。 |
| M06 · 故障与竞态 | 在隔离环境实际关直连、走独立中继，再切回；另测中继停启、睡眠或等价断开、撤销、发送已执行时丢回包、桌面先审批及双方竞争。核对上下游 opID、原生消息 ID、单次无害副作用和终端回车计数。真实睡眠与模拟丢链分别标注；无真实公网部署。 |
| M07 · 能力与设备 | 逐 Agent 填历史、完成前增量、原窗格续聊、指导、中断、工具、审批、终端来源；五档覆盖仅历史、实时只读、双向、未知、shell。物理 iPhone 记录系统／build、同网或隔离中继、两端可见顺序；模拟器、Mac 协议、模型输出夹具各记独立结果。蜂窝、真实模型或推送未测时明确标注。 |

Tester 接收不可变源码摘要、成品 build、按 Agent 的能力表、脱敏事件计数、两端观察与复现步骤。冒充原活动轮、静默新建会话、错误归属或重复副作用都阻止相应功能发布。
