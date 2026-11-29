# S1 審查者 b

## 派工

Workflow run `wf_1c222703-0df`，`agentType: 'code-reviewer'`，方向 `b`，實際 model：claude-sonnet-5-5（同上）。共用 prompt 與各方向原文（腳本原樣）：

```js
const BASE = `你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）的步驟 4 審查者。
範圍：git diff ec18db8 HEAD（HEAD 8fb8247）。整段 diff 與已確認的驗證放在 ${args.diff}，用 Read 的 offset/limit 每次 300 行讀到最後一行。被改到的檔讀 diff 檔裡那一份；沒被改到的檔照常讀 repo。
diff 檔列的驗證已確認，不要重跑（claude -p 實驗很貴，不要跑）。
這段的目的（事實，不是結論）：GlucoHub 互動 session 三次在步驟 4 用 Agent 而非 Workflow，理由寫「沒有使用者對 Workflow 的明確同意」。這次把 dd-loop 退路的「照 Workflow 工具規則判斷不該呼叫」拿掉，改由全域模板 §7.4 寫一句使用者同意，並要求走退路時告訴使用者。前一段審查曾駁回「在 dd-loop 寫使用者已同意」，理由是 skill 會部署到別人機器、替別人表示同意（docs/reviews/2026-11-29-step4-workflow/S1-judge.md 的 A1）。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判。
職責：找漏洞，每條附證據（檔案路徑＋引文或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
報告格式：分級 Critical / Important / Smells，每條附失敗情境；最後列 Not reported（看了但不報的）與 What I ran。
你的方向：`
const DIRS = [
  { label: 'a-opus', model: 'opus', dir: '宣稱與證據：新寫法真的解決了 GlucoHub 那種情況嗎？量測紀錄（docs/measurements/2026-11-29-step4-workflow.md 新增節）的每個宣稱撐得住嗎（原始 jsonl 路徑在 diff 檔，可以讀、用 python3 解析，不要重跑 claude）？模板那句同意是否仍是在替別的安裝者表示同意？退路條件清單有沒有漏或互相矛盾（例如那句在但模型仍判斷不該呼叫時怎麼辦）？' },
  { label: 'b', dir: '文字一致性：模板 §7.4、dd-loop SKILL.md、兩份 README、CHANGELOG 對退路條件與同意的講法是否一致；repo 裡還有沒有講舊退路（「判斷不該呼叫」「not called」之類）而沒改的地方（git grep 掃判準，不只掃措辭）；SKILL.md 同一段（null 補派那幾行）有沒有因這次改動自相矛盾。' },
  { label: 'c', dir: '部署與相容：CI（.github/workflows/ci.yml）哪些檢查會碰到這次改的檔、會不會紅；已安裝舊版全域 CLAUDE.md、只更新 skill 的使用者（--commands-only、互動合併時拒絕模板）會發生什麼，文件有沒有說；「走退路要告訴使用者」在 Workflow 回傳 null 補派時是否也適用、有沒有寫清楚。' },
]
```

## 發現

Critical 0 / Important 3 / Smells 0 — git diff ec18db8 HEAD，只審文字一致性（模板 §7.4、dd-loop SKILL.md、兩份 README、CHANGELOG、舊退路殘留）

[Important] skills/dd-loop/SKILL.md:72 退路標題與條件互相矛盾
  Failure: 標題寫「(只在 Workflow 不能用時)」，同一行第二個條件卻是「全域 CLAUDE.md 沒有上面那句同意」。那種情況下 Workflow 能用，只是沒同意。照標題讀會認為沒同意句時不退，照條件讀會退。兩份 README 抄了標題的講法，也漏了這個條件。
  Evidence: SKILL.md:72「**退路**(只在 Workflow 不能用時):工具清單沒有 Workflow、全域 CLAUDE.md 沒有上面那句同意、呼叫被拒或報錯 →」。README.md:126 寫「only when Workflow cannot be used does it fall back」，README.zh-TW.md:129 寫「Workflow 不能用時才退回」。只有 CHANGELOG.md:12 列了「沒有使用者同意那句」這個條件。

[Important] templates/global/CLAUDE.md:622 與 SKILL.md:70 用「使用者自己裝進去的」當同意依據，這個前提不是一律成立（等於把前段 A1 駁回的問題換個位置）
  Failure: `--force` 例行更新時全域 CLAUDE.md 不問直接覆蓋，使用者沒讀過這句，也沒機會拒絕。這句話又出現在模板裡，部署給別人時仍是替人表示同意。
  Evidence: install-dd-pipeline.sh:284「--force ... 全域 CLAUDE.md 不問直接覆蓋（先備份）」。模板:622「這份檔是使用者自己裝的,這句就是 Workflow 工具要的「使用者明確同意」」。前段駁回理由在 docs/reviews/2026-11-29-step4-workflow/S1-judge.md 的 A1（我沒讀該檔，依任務敘述）。
  這條要不要成立，要看使用者是否視「首次互動比對時接受模板」為同意。這點需要使用者判斷，我無法從 repo 證實。

[Important] CHANGELOG.md:12 把因果寫成定論，但實測沒拆開變因
  Failure: CHANGELOG 寫「少了這句時互動 session 會自己判斷沒同意、走退路」，讀者會以為 §7.4 那句是必要條件。
  Evidence: docs/measurements/2026-11-29-step4-workflow.md 新增段落，「舊」與「新」兩臂同時改了 dd-loop（拿掉「判斷不該呼叫」）與 §7.4（加同意句）。同一份文件第 65 行寫「沒拆開量」，第 67 行寫「還沒驗證：走使用者層…會不會呼叫；互動 session 會不會…」，每臂只跑 1 發。此外舊臂的回覆是「照 dd-loop 的退路」，原因可能是 dd-loop 的措辭，不一定是缺 §7.4 那句。

Smells: 無。

次要（未計入）：SKILL.md:78 的 null 補派一律用 Agent 工具，但沒說算不算「走了退路」、要不要照 SKILL.md:73 向使用者說一行。可能漏報，也可能多報，兩種讀法都說得通。其餘 null 補派那幾行沒有因這次改動自相矛盾，`/workflows` 略過那條和 Workflow 呼叫前提一致。

舊退路殘留掃描：沒有。判準是「判斷不該呼叫／不該呼叫／使用規則／Workflow 工具／同一則訊息」，掃 skills、commands、templates、README、DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md、docs/designs。「判斷不該呼叫」只剩 docs/measurements/2026-11-29-step4-workflow.md:52 與 :58，兩處都是記錄舊行為，正確。commands/dd-init.md:146 只寫「主對話平行派」，沒指定工具，與 §3.9 蓋章區塊一致，不需要跳 rev。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 已讀。對照最相關的是「diff 動到的識別符各跑 git grep，核『這句話在 HEAD 還成立嗎』」這一條。
- Read review-diff.md 全部（104 行）→ 已讀
- git grep -nE '判斷不該呼叫|不該呼叫|not called|沒呼叫它|不能用時|Workflow 工具|先用 Workflow…'（排除 docs/reviews、measurements、CHANGELOG）→ 命中 README 兩份、SKILL.md、模板，都是本次改動的行
- git grep -nE 'Workflow' -- commands skills/task-planner skills/plan-review DD_PIPELINE_ARCHITECTURE.md UPGRADING.md tests scripts → 0 命中
- sed -n 66,84p skills/dd-loop/SKILL.md 與 git grep 'Agent 工具…|同一則訊息' → 只有 plan-review:158（無關，haiku 審查者）與模板 §7.2 兩列（既有、被 §7.4 覆蓋）
- git grep 判斷不該|使用規則 於 measurements/designs/CHANGELOG/ARCHITECTURE/UPGRADING → 只有 measurements 兩處歷史記錄
- grep force install-dd-pipeline.sh → :284 確認 --force 不問就覆蓋全域 CLAUDE.md

Not reported：沒跑 claude -p（任務禁止）。需外部查證的事項：
1. 新版走 ~/.claude/CLAUDE.md 使用者層時是否真的呼叫 Workflow（measurements 文件自己也列為未驗證）。
2. S1-judge.md A1 的原文，用來確認第二條 Important 與當時駁回理由是否同構。

## 處置

退路標題與條件矛盾：採納，標題改「只有下面四種情況」、兩份 README 補「沒有那句」。--force 同意前提：需使用者決定。CHANGELOG 因果寫成定論：採納，改寫成各 1 發、沒拆開、使用者層與互動 session 未驗證。null 補派：同 S1-a。
