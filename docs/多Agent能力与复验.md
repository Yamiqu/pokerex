# 格渡 RN v0.2 候选 · Build 3

包名 `app.paneferry.rn`，显示版本 1.0。本轮增加对 Mac 用户在 Rex 原窗格手工启动的 Agent 的识别。手机是否能读历史、观察当前回复、发送或批准，各按下表说明。独立验收仍由 Tester 执行。[逐文件冻结清单](RN_DEV_READY.json) · [构建与包摘要](evidence/builds.json) · [开发侧实测](evidence/v02-manual.json)

## 能力表

| 原窗格／条件 | 如何确认来源、读取历史 | 回复进行中 | 从手机操作原 TUI | 工具、指导、中断、审批 |
| --- | --- | --- | --- | --- |
| 普通 `codex` 0.172.0 | Rex 前台 PID、启动时刻和运行代数定位窗格。用户用原窗格 `/status` 的完整 UUID 核对「关联会话」候选。按 ID 读 Codex 原生轮次与项目 | 刷新本机已保存记录，显示来源时间；普通启动没有经验证的活动轮订阅 | 聊天只读。可切原终端显式输入 | 原生已记录的工具和文件变更沿用 Codex 卡片。指导、中断、批准回原终端 |
| 普通 `claude` 2.1.332 | 对照 Rex 前台 PID、进程启动时间、cwd 与交互进程的 sessionId 登记，读取该 ID 的主对话链。并排同目录窗格各自绑定 | 普通启动读取已落档的更新 | 聊天只读；已通过隔离中继在原终端输入标记、单独按回车，原记录恰有一个用户项 | 按原始工具 ID 合并调用与结果；权限决定留给原 TUI |
| Claude 原 TUI 启动时已载入格渡观察 hook | 同上，再校验回调进程的交互父进程、sessionId、cwd | **实时只读**。长答结束前同一消息观测到多个递增批次。按消息 ID、轮 ID、批次索引去重，主记录出现或 final/Stop 后移除预览 | 同普通 Claude | hook 只观察，无权限回调、无自动批准 |
| 普通 `agy` 1.5.21 | 识别 Rex 原进程。任务窗格使用本机常规登录环境也停在登录选择页。若本机已有可验证索引，可按完整 ID 选择对应工作区的已保存摘录 | 活动轮订阅未实证 | 可查看原登录页、操作原终端；聊天空态可切回。结构化发送关闭 | 索引不提供可验证的工具顺序或审批归属；后续需已登录的任务窗格 |
| 格渡创建的受控 Codex | 现有 Mac 单上游对应一个原生线程，同一 Rex TUI、iPhone 与回执库 | 结构化增量 | 聊天可发送；可切回同一终端 | 按原运行和当前请求开放，竞答只接受一次；旧请求已结束时告知 |
| 普通 shell／未知程序 | Rex 设备、会话、窗格、前台进程与代数 | 原终端网格 | 原终端按键 | 保留 Rex 明确的等待提示，普通 shell 使用终端布局 |

手工验证过的 Codex 显式 socket 在设计探针中可读同线程并将标记送回原 TUI。普通启动在本机使用共享 daemon，该实验没有证明任意普通窗格的订阅归属、桌面草稿或审批归属。候选对普通启动保留只读历史。agy 的 ACP 握手支持列出／加载／恢复，但尚无已登录活动轮证据。产品不会调用恢复、fork 或新建会话来进行这些关联。[设计探针与审批约束](多Agent方案评审.md)

## 从自己的 Mac 复验

1. 安装 Build 3，启动同版本 Mac 配套程序。首次连接用户已有 Rex，使用项目根的「启动真实 Rex 配对.command」，两端核对配对码。隔离体验使用「启动隔离配对.command」。[安装、签名及配对](README.md)
2. 在三个自建 Rex 普通窗格分别运行 `codex`、`claude`、`agy`。先在 Mac 留一条可辨认消息。手机选择对应 Mac、会话、窗格。Codex 在原 TUI 看 `/status`，到手机「关联会话」核对完整 UUID；候选列表只带 ID 和时间。Claude 在登记匹配时直接打开历史。agy 若提示登录，保留登录现场。
3. 三种已识别 Agent 的详情右上角都有同一位置的单个图标。聊天页读屏为「切换到终端」，点一次显示当前 Rex 原屏；终端页读屏为「切换到聊天」。未关联时可看「尚未关联对话」空态，发送关闭。「窗格」仍在图标旁。普通 shell 保持终端。可分别翻历史、水平滚动宽终端、保留中文草稿，快速连点及开启系统减弱动态效果后重试。
4. 若要观察 Claude 原活动回复，在**新建的任务测试窗格**启动前生成仅该 TUI 使用的设置。原来已经运行且没有观察 hook 的窗格保持普通历史模式。自定义 host.state 时给该进程设置相同的 `PANEFERRY_STATE`。

```bash
settings=$(mktemp /tmp/paneferry-claude.XXXXXXXX)
node companion/scripts/claude-observer-settings.mjs > "$settings"
claude --settings "$settings"
rm -f "$settings"
```

5. M04 在同一目录开两个相同 Agent，区分各自的标记。Claude `/clear` 后旧位置应提示原运行已结束；普通 Codex 新建另一线程后原关联失效，重新核对 UUID。只读关联只授权查看已选存档；缺少可识别的原生活动时不能据此发送、指导、中断或批准。终端按键带当前 lease、目标和已显示画面指纹，认证、画面或前台身份改变时需重新核对。不会自动重放回车。
6. M06 在隔离环境从直连切到项目自带的独立中继；对原 opID 查询回执，再进入原对话。对原窗格输入有意区分输入文字和按下回车，检查同一消息出现一次。配对凭据、原始用户聊天与直播密钥不进入证据。

## 可重复的开发自检

先按 README 安装依赖，使用 Node 24、Python 3、Rex、Codex、Claude Code、agy、OpenSSL。自检创建仅本次使用的 HOME、Rex socket、证书、工作目录及回环模型服务，调用产品 Mac host、独立 relay 与 TLS 接口。模型回复来自 Responses／Messages 夹具；真实 CLI 线程、进程、原屏、回执来自这些程序本身。

```bash
npm run check:source
npm run check:history
npm run check:agents
npm run check:companion
```

`check:agents` 的三条源格式断言覆盖 agy 同工作区筛选和索引分页、Claude 主链／外来记录／同文不同消息／工具归并、观察批次重复和缺口。随后的 Mac 联测从普通命令启动，另加一个已启用观察的 Claude。已登录 agy 的历史回放、活动轮、双向续聊、权限请求分别待测；源格式断言只证明读取器处理了该测试数据。

模拟器另行安装 Release，设置 `PANEFERRY_CHECK_SIMULATOR` 为**任务自建**模拟器 UDID、`PF_AXE` 为 AXe 可执行文件的绝对路径，然后运行 `python3 scripts/check-manual.py`。该路径在同一轮创建的 lab 里用系统公开配对入口核对 SAS，打开 Claude 历史及 agy 空态。真机使用签名途径，由 Tester 单列手机系统、构建、Wi-Fi/隔离中继、Mac 前台 PID 和原生 ID。新候选不包含付费 push 或真实公网部署。
