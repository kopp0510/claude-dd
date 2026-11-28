# S1-a（opus-claims，claude-opus-5-5）

## 派工

Workflow run `wf_6e8f99ae-9eb`，腳本全文（scratchpad 路徑以 `<scratchpad>` 代替）：

```js
export const meta = {
  name: 'step4-review-s1',
  description: '步驟 4：平行派 3 個 code-reviewer 審 dd-loop 步驟 4 改用 Workflow 的這段 diff',
  phases: [{ title: 'Review' }],
}
const DIFF = '<scratchpad>/s1-diff.md'
const base = (focus) => `你是 code-reviewer，審 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）一段文件改動：dd-loop skill 的步驟 4 改成用 Workflow 工具派審查者、Agent 工具留作退路。
材料：${DIFF}（2190 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀這份裡的版本；沒被改到的檔照常到 repo 讀。
第 ④ 節列的驗證已確認，不要重跑。審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到識別符與設定鍵）。
職責：找漏洞，每條附證據（路徑:行 + 原文，或指令與輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
重點方向：${focus}
報告照你的 agent 定義格式交回（含 Not reported、What I ran）。`
const FOCI = [
  { label: 'opus-claims', model: 'opus', focus: '新文字裡每一個宣稱有沒有證據撐著：實測 run 能不能證明它寫的事、「使用者決定」與 Workflow 工具同意規則的關係、null 處理規則照做時會不會做錯（例如補派的 model、字母、少於 3 份）。' },
  { label: 'sonnet-consistency', focus: '新文字和同一份 SKILL.md 其他段落、全域模板 templates/global/CLAUDE.md（§3.9 步驟 4、§7.2 code-reviewer 列、§7.4）、commands/dd-init.md 蓋章區塊、scripts/check-claude-md.sh 提示有沒有互相矛盾；條件有沒有在改寫時掉了。' },
  { label: 'sonnet-docs', focus: '兩份 README 與 CHANGELOG 的新句：中英是否同義、跟 SKILL.md 是否一致、根目錄 CLAUDE.md 規定要同批同步的地方（手動同步清單、CHANGELOG 規則、dd-loop-rev 跳號規則）有沒有漏。' },
]
return await parallel(FOCI.map(f => () => agent(base(f.focus), { label: f.label, phase: 'Review', agentType: 'code-reviewer', ...(f.model ? { model: f.model } : {}) })))
```

## 發現

Critical 0 / Important 5 / Smells 0 — git diff ab96376 HEAD (skills/dd-loop/SKILL.md 步驟 4 派工那條、兩份 README 步驟 4 段、CHANGELOG 未發布一條)

[Important] skills/dd-loop/SKILL.md:136(diff 檔行號)「這一條指示你呼叫 Workflow 工具…(使用者 2026-11-29 決定步驟 4 由 Workflow 派)」：這裡把「使用者同意」寫死在部署出去的 skill 裡，可是這個 skill 會裝到每個 clone 的人機器上。
  Failure: 別人裝了 claude-dd → dd-loop 是模型照 §3.9 自己叫的，不是使用者叫的 → Workflow 定義原文要的是「The user invoked a skill or slash command whose instructions tell you to call Workflow」(diff 檔 2190)，這條件不成立，而那位使用者從沒同意過。結果有兩種：模型拿作者的決定冒充當前使用者同意，或者自己拒絕呼叫。
  Evidence: diff 檔 2189「尚未做：部署後開全新 claude -p 實跑（模型會不會把 SKILL.md 的指示當成 Workflow 工具要求的使用者同意）」，所以這個宣稱目前沒有證據撐著。
[Important] skills/dd-loop/SKILL.md:138 退路條件只寫「工具清單沒有 Workflow、呼叫被拒或報錯」，沒寫模型照工具規則自己不呼叫的情況。
  Failure: 模型判斷 opt-in 條件不成立、不呼叫 Workflow → 三個條件都沒命中 → 文字沒說接下來怎麼辦，可能不派也不走退路。README.md:23、README.zh-TW.md:36 只寫「unavailable／沒有 Workflow 時」，跟 SKILL 和 CHANGELOG 909 的三個條件也對不上。
  Evidence: diff 檔 138 原文；README 兩處原文見 diff 檔 23、36。
[Important] templates/global/CLAUDE.md:603、621 跟新的步驟 4 打架：§7.2 寫 `code-reviewer`(agent,用 Agent 工具派)，§7.4 又寫「§3.9 迴圈裡的步驟 3、4:§7.2 的 code-simplifier / code-reviewer 兩列照樣適用」。
  Failure: 步驟 4 時全域 CLAUDE.md 說用 Agent 工具，dd-loop 說用 Workflow。SKILL.md:75 的平手規則「以全域 §3.9 的關卡為準」管不到 §7。CHANGELOG 909 說「全域模板…寫法沒變」是真的，但正因為沒改才留下這個矛盾。
  Evidence: `git grep -n '用 Agent 工具派' templates/global/CLAUDE.md` → 603；`grep -n '步驟 3、4' templates/global/CLAUDE.md` → 621。
[Important] skills/dd-loop/SKILL.md:143-144 null 的處理規則照做時會互相卡住。使用者在 /workflows 略過、但沒在對話裡講 → 規則要補派，等於推翻使用者剛做的動作（他可能就是嫌那個審查者卡住或太貴才略過）。使用者有講 → 「不補」，報告就變 2 份，撞上 146「少於 3 份 → 不算跑過步驟 4…不續行」，文字沒說這時該等使用者還是補派別的。
  Failure: 派 3 個、使用者在對話裡講明略過 1 個 → 照 144 不補 → 照 146 步驟 4 不算數、迴圈停住，沒有出路。
  Evidence: diff 檔 144「只有使用者在對話裡講了是自己略過的不補」對上 146「收回的完整報告少於 3 份 → 不算跑過步驟 4,照實說,不續行」。
[Important] skills/dd-loop/SKILL.md:139、145 有兩個宣稱沒有可查的證據。①「Workflow 也是,2026-11-29 實測 run `wf_0dc6f294-43a`」引的是 run ID，不是 repo 裡的量測檔；同一句其他宣稱都引 docs/measurements/*.md，而 `ls docs/measurements | grep 11-29` 沒有輸出，讀者無從核對。②「全文也在完成通知列的 `journal.jsonl`」在 ④ 驗證清單裡完全沒出現。
  Failure: context 被壓縮後主對話照 145 去找 journal.jsonl 取回報告，如果這個說法不對，報告就沒了；①的 model 宣稱日後被質疑時拿不出原始紀錄。
  Evidence: diff 檔 2187-2190 只有 model 解析的探針結果，沒有提到 journal.jsonl；`ls docs/measurements | grep 11-29` 沒有輸出。

What I ran
Read ~/.claude/skills/dd-loop/lessons.md → 讀完，照「diff 動到的每一個識別符各跑一次 git grep」那條判
Read s1-diff.md 1-300、886-945、2186-2191 → diff 本體在 1-63，④ 在 2186-2190
grep -n '^# \|^## =====' s1-diff.md → 切出 ①②③④ 各節的位置
git grep -n -E '同一則訊息|single message|Agent 工具|subagent_type|Workflow' -- . ':!docs/reviews' ':!docs/measurements' ':!CHANGELOG.md' → 找到 templates/global/CLAUDE.md:603 的 Agent 工具列；scripts/dd-init-upgrade.sh:46-47 是舊版判定清單，屬正常；install-dd-pipeline.sh:533 Workflow ≥ 2.1.154
grep -n '步驟 3、4' templates/global/CLAUDE.md; grep Workflow DD_PIPELINE_ARCHITECTURE.md docs/measurements/CLAUDE.md; ls docs/measurements | grep 11-29 → 找到 §7.4 那行（621）；ARCHITECTURE 與 measurements/CLAUDE.md 都沒有 Workflow；沒有 11-29 量測檔

Not reported: 需要外部查證、我沒查的有三項。①Workflow 工具呼叫會不會擋住主對話到整個 workflow 結束：會的話，SKILL.md:140「先派工、派完自己讀 diff 檔(跟審查者同時進行)」做不到；要開全新 session 實跑 Workflow，看呼叫是不是立刻返回。②parallel() 裡某個 agent 回 null 時，整個陣列是照常回來還是丟例外：要讀 workflow-authoring skill 裡 parallel 那段。③完成通知裡有沒有 journal.jsonl 路徑、裡面是不是全文：要找一次真實的完成通知來看。④列的探針與乾跑照指示沒有重跑。另外，乾跑在 null 規則改寫後沒有重跑（④ 原文自述），目前 143-145 這版沒有乾跑證據。

## 處置

已處置，見 S1-judge.md：A1、A2、A4、A5 採納並修正；外部查證三項中 ②③ 已查（見 judge）。
