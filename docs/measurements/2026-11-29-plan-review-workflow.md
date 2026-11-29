# plan-review 改走 Workflow：實測（2026-11-30）

Claude Code 2.1.332。`claude -p`，主 session 用 sonnet，`--permission-mode dontAsk`，advisor 關掉，`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`。
受測專案是 scratchpad 裡的拋棄式 demo：`CLAUDE.md` 規定新增端點要同批在 `docs/api.md` 加一列（CI 不驗），計畫故意漏掉這件事。原始 jsonl 沒進 repo（含本機路徑）。

## 每一發

| 臂 | SKILL.md 版本 | 走的路 | 結論 | 抓到漏改 | 主 session 最後一則的 context（tokens） |
|---|---|---|---|---|---|
| wf1 | scriptPath 指向部署路徑 | 被拒 → 把腳本貼進 `script` 參數跑成 | 不通過（1 條重大） | 是 | 70,685 |
| wf2 | 同上 | 被拒 → Agent 退路 | 不通過（1 條重大） | 是 | 63,650 |
| agent | 同上，`--disallowedTools Workflow` | Agent 退路（工具清單沒有 Workflow） | 不通過（1 條重大） | 是 | 60,730 |
| plan | 同上，`--permission-mode plan` | Agent 退路（寫不了審查包） | 不通過（1 條重大） | 是 | 63,905 |
| wfA、wfB | 先 `cp` 到審查包目錄再 scriptPath | 副本也被拒 → Agent 退路 | 不通過（1 條重大） | 是 | 65,081、63,311 |
| wfC、wfD | `name: "plan-review"`（安裝腳本放進 `~/.claude/workflows/`） | Workflow 主路線 | 不通過（1 條重大） | 是 | 61,490、61,142 |

- 被拒的原文：`scriptPath must be a script path this tool returned, or a file you can already read (the working directory or a directory you have added)`。同一個互動 session 裡複製到 scratchpad 的副本收得下（重派那一發就是這樣跑的），`claude -p` 裡不收；差在哪沒查
- `name` 認的是腳本的 `meta.name`，不是檔名：放 `dd-probe2.js`（`meta.name: 'dd-probe-meta'`）時 `name: "dd-probe2"` 回 `not found`，`name: "dd-probe-meta"` 跑成。使用者層 `~/.claude/workflows/` 有被讀
- wfC 的 workflow：5 個 agent，`meta.json` 是 3 個 `haiku`、2 個 `opus`（讀檔檢查、裁決），都是 `general-purpose`；`journal.jsonl` 裡 3 個審查者的 `started` 都在第一個 `result` 之前
- 8 發的主 session 都只叫了 Skill `plan-review`，沒有叫 `workflow-authoring`
- context：主路線兩發（61,142–61,490）落在 Agent 退路幾發（60,730–65,081）之間，量不出差別；貼進 `script` 的 wf1 多了約 7–10k

## 重派與補派（互動 session 直接跑腳本）

R3 的方向裡寫「不要讀任何檔、報告裡不要出現路徑」：讀檔檢查判 R3 沒過 → 重派 R3b 仍沒過 → 補派 R4 → 有效 3 個 → 裁決 `不通過（1 條重大）`，共 9 個 agent。

## 花多久（2026-11-30）

同一份 demo 與計畫、`run.sh` 同樣的旗標，兩臂同時開跑、跑兩輪；秒數是 bash 量的整發 wall（`date +%s` 頭尾相減），不是紀錄檔的時間戳。

| 臂 | 走的路 | wall（秒） | 結論 | 費用（美元） |
|---|---|---|---|---|
| wfT1 | Workflow `name: "plan-review"` | 86 | 不通過（1 條重大） | 0.79 |
| wfT2 | 同上 | 89 | 不通過（1 條重大） | 0.73 |
| agT1 | `--disallowedTools Workflow`，Agent 退路 | 145 | 不通過（1 條重大） | 0.77 |
| agT2 | 同上 | 148 | 不通過（1 條重大） | 0.74 |

主路線每發快約 60 秒，費用差不多。四發都抓到故意漏的 `docs/api.md`。之前 wfC、wfD、wfE 與 agent、plan、wf2、wfB 用紀錄檔時間戳頭尾估的是 79–112 秒對 122–146 秒，方向一致。
快在哪沒拆開量：退路多一層（主對話派裁決者、裁決者再派審查者），這是推測。

## 沒驗證

- 全域 CLAUDE.md 沒有同意句的那一種退路（計畫驗證 3(b)）：`--setting-sources project,local` 會連使用者層的 skill 與 `~/.claude/workflows/` 一起拿掉（`Unknown skill: plan-review`）；把 skill 複製進專案 `.claude/skills/` 再跑，第一發沒查同意句就呼叫 Workflow（SKILL.md 因此加了「先確認那句在」），第二發用 Bash `grep ~/.claude/CLAUDE.md` 讀到磁碟上的那句、照樣呼叫。兩發都因為 `Workflow "plan-review" not found` 走退路、有告知。要驗這一種得換一個沒有那句的 HOME，沒做
- 互動 session 的 plan mode
- 審查者或讀檔檢查回 `null`、裁決者沒交回報告這幾條分支
