# S1 審查者 a

## 派工

Workflow run `wf_1c222703-0df`，`agentType: 'code-reviewer'`，方向 `c`，實際 model：claude-sonnet-5-5（紀錄檔另有 claude-fable-5-2 的訊息，推測是 advisor，沒查）。共用 prompt 與各方向原文（腳本原樣）：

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

Critical 0 / Important 2 / Smells 0 — git diff ec18db8 HEAD（HEAD 8fb8247），方向：部署與相容

[Important] skills/dd-loop/SKILL.md:72-73 「走了退路就告訴使用者」沒涵蓋 Workflow 回傳 null 的補派，兩條補派路徑的通知規則不一致
  Failure: 退路的定義只列三種情況（無 Workflow／全域沒有同意句／呼叫被拒或報錯）。第 78 行 null 補派也用 Agent，卻不在這三種裡。照字面，null 補派不用告訴使用者，模型可能照做也可能不做。使用者在 /workflows 略過 agent 的那一種，第 79 行已要求先問他，另當別論。
  Evidence: SKILL.md:72 「退路(只在 Workflow 不能用時):…」、:78 「Workflow 回傳陣列裡的 null…照上一句補派(用 Agent 工具…)」。通知句只掛在第 72-73 行，第 78 行沒有。
  另外，第 78 行整句沒標範圍，讀起來像退路的一部分，也像獨立規則。這是文意縫隙，不是實測失敗。

[Important] 只更新 skill、全域 ~/.claude/CLAUDE.md 沒拿到 §7.4 新句的使用者，文件沒說會怎樣
  Failure: 升級時互動合併選 k，或沿用舊版全域檔，skill 卻已更新。這時 SKILL.md:70 的條件「沒有那句就照退路」成立。步驟 4 每次都改用 Agent，並多印一行退路通知，而且次次如此。使用者不知道要把哪句貼進全域檔才能回到 Workflow。
  Evidence: UPGRADING.md 全文沒有 §7.4／Workflow／使用者同意（grep 0 筆）。CHANGELOG 新條只寫「少了這句時互動 session 會自己判斷沒同意、走退路」，沒寫升級時要補哪句、怎麼補。
  install-dd-pipeline.sh:285 的 --commands-only 不安裝 skills，所以不會產生「新 skill 配舊全域檔」。會碰到的是互動合併拒絕模板、或手改過全域檔的使用者，以及 UPGRADING.md:46 那種 --force 路線。
  這是行為降級，不是壞掉。缺的是文件，不是邏輯。

[提醒，未列為 finding] SKILL.md:70 與 templates/global/CLAUDE.md:94 寫「這份檔是使用者自己裝的」，但 --force 與例行更新會不問直接覆蓋全域檔（install-dd-pipeline.sh:284、UPGRADING.md:46）。這時使用者沒讀過那一句。「同意」是從「選擇安裝這份模板」推出來的，不是對這句單獨表示。這正是 S1-judge A1 駁回「在 dd-loop 寫已同意」的同一個顧慮，現在換成模板版。這是判斷題，由使用者決定要不要接受，我不定級。

CI 對這次改動的影響：沒有會紅的，依據是 diff 檔裡四支 test exit 0，加上我讀 ci.yml 的 step 清單。
- 迴圈步數四方一致只數 §3.9 的編號項，§7.4 不在 `^### 3\.9` 到 `^> 步驟 1` 之間，不受影響。
- §7.2 觸發目標那個 step 用 awk 抓 `### 7.2` 到 `### 7.3`，§7.4 不在範圍內。
- CHANGELOG 已發布區塊檢查：改動都在 `## 未發布` 內，不受限。
- 兩份 README 的數字宣稱沒動到。
- dd-loop-rev 沒跳號是對的：蓋章區塊在 commands/dd-init.md，這次沒改。
- 我沒查 ci.yml 有沒有針對 SKILL.md 內文的檢查，只讀了與 §7、README、CHANGELOG 相關的 step。

Not reported:
- measurements 文件自己寫明的未驗證項目（部署後走使用者層 ~/.claude/CLAUDE.md、互動 session）：文件已揭露，不重複列。
- 需外部查證、我沒做：真實使用者層管道下新句是否讓互動 session 呼叫 Workflow（要 claude -p 實驗，已被禁止跑）。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md 全文 → 對應條目是「diff 動到識別符要 git grep」，我只對「退路」「Workflow」「使用者同意」「§7.4」做了 grep
- Read review-diff.md 前 300 行（全部 105 行）→ 讀完
- grep ci.yml、tests、scripts、install-dd-pipeline.sh、UPGRADING.md、commands 找 7.4／Workflow／使用者同意 → 只有 install 腳本版本檢查與 dd-init-upgrade 的無關命中，UPGRADING 無相關說明
- grep SKILL.md 的 null／Workflow／補派 → 第 70、72、78、79 行
- 讀 ci.yml 與 §3.9、§7.2 相關 step 與 install 腳本 --commands-only／--force 的說明行 → 如上

## 處置

null 補派要不要告知：採納，SKILL.md 補「這不算退路，但同樣用一行告訴使用者」。舊全域檔的使用者：採納，CHANGELOG 補要貼哪一句；退路第二種情況的告知要附上缺的那句。--force 同意前提：見 S1-judge.md「需使用者決定」。
