# 模拟器缺陷修复核查

基于 `dfeb60a0d5d5cccdbdd04a468a69e21331a46818`。只修复 SoD 副本注册和本地账表工资计算，不增加数据字段、通信、自动操作或兼容性声明。实际客户端验证仍未完成。

## AddDB 调用

`Core/DB/DB.lua` 内有两个不同作用域的 AddDB：

- 布局签名（126 行）：`FB, width, height, maxt, maxb, bossNumTbl, diffTbl, diffIDTbl, maxiTbl, zaxiangI, payMaxi`，共 11 个形参。
- 基础信息签名（321 行）：`FB, instanceID, phase, maxplayers, lootQuality, phaseTable, bossPositionTbl, shortName`，共 8 个形参。第 7 位为数值位置表，第 8 位为可省略的字符串简称。

逐一核查了两个作用域各 45 个有效调用点（合计 90 个；Forever 循环各执行 4 次）；另检查了 215–216 行已注释的 HS 布局调用。按客户端分组如下，行号以本次修复后文件为准：

| 分支 | 布局调用行 | 基础信息调用行 | 结论 |
| --- | --- | --- | --- |
| SoD | 163,165,167,169,171,173,175 | 359–365 | 仅 Worldsod 错位：删去第 7 位多余 nil，将 `{1,1}` 移到 Boss 位置表参数；其他正确 |
| Forever | 186–189 | 380–381 | 循环参数正确，末位 raid.name 为字符串 |
| 永久 60 | 193,195,197,199,201,203 | 392–397 | 正确 |
| TBC | 207,209,211,213 | 409,411,418,427 | 正确；合并副本简称位于第 8 位 |
| WLK | 249,251,253,255,258,260,262,264,266,268 | 439–442,465–470 | 正确；难度/难度 ID 表、Boss 位置表未错位 |
| Titan | 272,274,276,278,280,282,284,287,289 | 484,492,496,506,518,527,534,539,540 | 正确；阶段表和 Boss 位置表位置正确 |
| CTM | 293,295,297 | 549,561,562 | 正确 |
| MoP | 301,303,305 | 574,588,589 | 正确 |
| Retail | 310,314 | 597,614 | 正确 |

未发现第二处同类参数错位或超出形参个数的调用。省略可选尾参是合法行为。保留原有 `shortName=nil` 的设计：`BG.GetFBinfo(FB,"shortName")` 在 nil 时返回 localName；测试同时约束原字段只能为 nil/字符串，并断言每个实际 UI 简称返回值均为字符串。Worldsod 修复后通过既有 localName 回退显示“世界Boss”。

## 除法与工资消费者

使用 PowerShell `Get-ChildItem -Recurse -Filter '*.lua' | Select-String` 搜索全仓库 Lua 中的 `/`、`GetWages`、`jine4`、`splitCount`、分钱人数及工资文本；覆盖 Core、UI、导出、通报和拍卖。字符串中的斜杠、贴图路径、固定单位换算及纯布局运算不作为分钱计算。

| 位置（修复后行号） | 检查结论 |
| --- | --- |
| `Core/FBUI/FBUIfunction.lua:55–70` GetWages | 原 61/63 行两个分支均直接除以 num。现在仅对有限正数人数执行一次除法；无效人数、NaN、无限值和商溢出归零，再使用原 modf 或两位小数格式，显示 0 / 0.00；正常与负净收入舍入不变 |
| `Core/FBUI/FBUIfunction.lua:133–143` UpdateZhiChuMan | 数字人数来自 `%d+人`，非数字不匹配，0 已跳过除法并清除旧提示；匹配值不可能为负。保留原行为，补测试 |
| `Core/BGNext/CurrentSettlementChecklist.lua:302–339` | 两处 netIncome/splitCount 均在 countUsable（有限正整数）检查和提前返回之后；已有同等保护。补 0、负数、nil、非数字、无穷、NaN 回归 |
| `Core/BGNext/LeaderToolsView.lua:11–15,125–140` | finiteWhole 在除法前拒绝无效人数，工资保留 nil；`LeaderToolsUI.lua:411` 按既有设计显示“待核对”。补异常人数和正常工资回归 |
| `Core/BiaoGe.lua:646` | 工资消费者，只调用 GetWages；文件未改 |
| `Core/FBUI/FBUIfunction.lua:1011` | 账表更新只调用 GetWages，无第二份除法 |
| `Core/TongBao/ZhangDan.lua:125` | moneyNum/sum 是支出占总收入比例，已有 sum 非零保护；不是分钱人数 |
| `Core/TongBao/ZhangDan.lua:160–175` | 通报/文本表读取 jine5，五人工资仅乘 5；无独立人数除法 |
| `UI/`、`BG.CreateExportFrame`（`Core/function2.lua:2816`）及 `Core/BGNext/ChatYYCopy.lua` | 无分钱人数除法；文本导出展示调用方传入的文本，不另算工资 |
| `Core/TongBao/ZhangDan.lua:628`、`Core/Module/Trade.lua:2221` | 解析已经通报的工资文本，无人数除法 |
| `Core/BGNext/LeaderToolsRuntime.lua:130`、`Core/Module/ClearBiaoGe.lua:115–146`、`Core/Options.lua:1556–1653` | 读取/设置人数，未执行工资除法 |
| `Core/Module/ClearBiaoGe.lua:241` | sameCount/maxCount 为旧/新名单重合率，不是金额分摊；未纳入本次修复 |
| `Core/Module/SendMail.lua:141` | 除以 UI 缩放 es，已有 `0.1 < es < 10` 检查；金币换算均除以固定 10000，无人数除法 |
| `Core/Module/Auction.lua:431`、`AuctionLog.lua:1635,1642`、`AuctionWA.lua:1038,1345`、`AuctionWAEvent.lua:191` | 仅坐标缩放/动画/倒计时除法，无金额除以人数；拍卖模块未改 |
| `Core/function1.lua:16,580–629` 及 UI 金额格式化/交易/邮件/流拍通报 | 小数精度、千/万/百万缩写及铜币转换使用固定非零除数，无人数除法 |

未发现额外无保护的“金额除以人数”路径。未知分金预览继续显示“待核对”，不会将未核对的结算变成可支付的 0。

## 测试与审查

新增 3 个 suite，注册在 `tests/run.lua`（PowerShell 脚本通过它发现测试，无需修改工具）：

- `test_db_raid_labels.lua`：运行实际 Init.lua 客户端检测及 DB.lua 布局/注册区段，覆盖 9 个客户端分支，包括 IsEngravingEnabled=true；验证所有简称返回字符串、Worldsod 的 1–1 范围和其他世界 Boss 的位置。
- `test_wages_finite.lua`：调用实际 GetWages；覆盖默认/显式 FB、两种舍入、0/负数/nil/空白/非数字人数、NaN/无穷、0 净收入、负净收入、正常人数及商溢出。
- `test_split_division_guards.lua`：验证既有支出分摊、结算核对、实收分金预览的保护与正常计算。

修复前定向运行：`passed=0 failed=2`。失败为 `Worldsod optional shortName must be text: expected true, got false` 和 `invalid participants 0 is finite: expected true, got false`。修复后定向运行：`passed=3 failed=0`。

完成检查：`powershell -File tools/run-lua-tests.ps1 -Theme both` 通过（classic 198、preview 159 个 suite，均 0 失败；包括现有英文语言测试）；`powershell -File tools/verify-baseline.ps1` 通过；`git diff --check` 通过。

改动前基线已验证（186 个 upstream 文件、1 个排除项、47 个 overrides）。逐文件审阅实际 diff 后，仅更新 DB.lua 和 FBUIfunction.lua 两条现有 override 哈希；未改 upstream 清单、来源和排除项。

安全/隐私/来源人工结论：仅改变静态 Boss 位置参数和内存中的本地工资计算；没有新增/迁移持久字段、玩家资料、采集、发送、接收方、协议或外部传输。没有引入第三方代码/资产；两个禁止修改的文件未改。混组协议、数据保留/清除和客户端接口声明均不变。未访问游戏目录、真实存档或密钥，未打包/推送/开 PR/发版。真实客户端启动、混组以及实际 UI 验收尚未执行，不能由 Lua 测试替代。

## 本地交接状态

- 状态：`needs_game_validation`；实际客户端启动和输入回归待验证。
- Worktree：`emulate-bugfix`；分支：`fix/emulate-bugs-0833`。
- Base 与 HEAD 均为 `dfeb60a0d5d5cccdbdd04a468a69e21331a46818`；改动留在工作区，未暂存、未提交。
- 共 8 个相关文件：DB.lua、FBUIfunction.lua、override 清单、本核查说明、tests/run.lua 和上述 3 个新测试文件。
- `agent-verify.ps1 -Risk high -Base dfeb60a0d5d5cccdbdd04a468a69e21331a46818` 自动检查通过：lua-tests、baseline、diff-check、luac。输出的人工审查事项由上文安全/隐私/来源结论覆盖；真实客户端、游戏安装内容和真实存档仍未验证，没有将这些项目标记为 PASS。
- `git add` 因沙箱无法创建 Git 共享目录中的 `index.lock` 失败。按任务约定未提权重试提交，由维护者自行提交。
- 请求运行 `-WriteHandoff` 并写共享 inbox 的额外权限时，自动审批返回 `approval request failed`；共享交接记录未生成。本说明保存在当前 worktree 中，作为可复核的本地交接依据。
