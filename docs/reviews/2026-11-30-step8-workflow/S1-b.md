# S1-b（rev-claims，sonnet）

## 派工

Workflow 工具，`agentType: 'code-reviewer'`，model sonnet。prompt：

你是 8 步開發迴圈步驟 4 的審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：這一段的整段 diff（git diff 2f62243 HEAD），已存成 /private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1-step8-diff.txt（637 行，最後一行是 `<<<diff 檔結束>>>`）。用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔以 diff 檔裡那一份為準；沒被改到的檔照常讀專案。
這段做的事：dd-loop 步驟 8 改成主對話用 Workflow 工具（name: "dd-loop-step8"）跑 skills/dd-loop/step8.workflow.js，每份記憶檔一個 sonnet agent；同意句、README、CHANGELOG、測試、量測紀錄同步。
diff 檔第 ④ 節列的驗證已經跑過、已確認，不要重跑。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段動到識別符：workflow 名稱、同意句、檔名；也動到測試的斷言）。
職責：找漏洞。每條發現附證據（路徑:行，或 grep 指令與輸出）；沒證據的不要寫。特別查：文件與註解裡的宣稱（引別處的路徑、行號、數字、句子）在 HEAD 還成立嗎；同意句改字後引用它的地方是否都改了（git grep）；SKILL.md 步驟 8 的文字照做時會不會卡住或互相矛盾；腳本的 args 檢查與回傳格式和 SKILL.md、skills/dd-loop/CLAUDE.md 寫的是否一致；測試斷言能不能證明它宣稱的事。
只用手上的資料判斷，需要外部查證（上網、跑 claude -p）的列出來交回。不改檔、不 commit。報告照你的 agent 定義的格式（含 Not reported、What I ran），當作最後的文字交回。
你的重點：文件裡的事實宣稱。CHANGELOG、README 兩份、設計文件、量測紀錄、skills/dd-loop/CLAUDE.md 裡的每個路徑、數字、引用句，逐條核 HEAD。

## 發現

Critical 0 / Important 4 / Smells 0 — git diff 2f62243 HEAD，重點是文件事實宣稱（CHANGELOG、兩份 README、設計文件、量測紀錄、skills/dd-loop/CLAUDE.md）。

[Important] docs/measurements/2026-11-30-step8-workflow.md:191 把「差在退路那邊要多一層 agent」寫成事實，來源卻明寫是推測
  Failure: 讀的人會以為 plan-review 主路線快 60 秒的原因已經查清楚，並拿它解釋步驟 8 為什麼沒有同樣的差距。
  Evidence: docs/measurements/2026-11-29-plan-review-workflow.md:39 原文「快在哪沒拆開量：退路多一層…這是推測」。

[Important] docs/designs/2026-11-30-step8-workflow-design.md:99 寫「主對話 context 穩定少一半」，量測紀錄只有 1 組數字
  Failure: 「穩定」撐不住。這句話是使用者決定統一走 Workflow 的理由之一。
  Evidence: 量測紀錄 :211 只有「最後一輪 Workflow 臂約 71k、自己審約 137k（第一發）」一組。同一行說自己審的第二發沒叫 improver，沒有第二組 context 數字。

[Important] 量測紀錄 :212 的「Workflow 每份多約 0.11 美元」與同一份表格的數字對不上
  Failure: 這個單價是統一走 Workflow 的成本依據，但除了小檔那兩格，其餘格子都高於 0.11。
  Evidence: 表格 :203-208 算出來，2 份中檔 (0.65-0.28)/2≈0.19，6 份真實檔第二發 (1.51-0.52)/6≈0.17，第一發 (1.47-0.86)/6≈0.10，3 份小檔約 0.11，8 份小檔 (1.08-0.23)/8≈0.11。

[Important] 量測紀錄 :208 的「6 份真實檔（S1 的範圍，base 4ec0743，約 142KB）」會讓人誤會範圍
  Failure: 本設計文件裡的 S1 是步驟 8 這一段，起點是 2f62243。表上這格實際量的是上一段（plan-review）的範圍。
  Evidence: `git diff --name-only 4ec0743 2f62243` 列出的 CLAUDE.md 剛好是那 6 份（根目錄、diagrams/src、docs/measurements、skills/plan-review、templates/global、tests），在 2f62243 的總大小是 142337 bytes，所以 6 份與 142KB 本身對得上。本段 S1 的範圍是 `git diff --name-only 2f62243 HEAD` 的 4 份，其中 skills/dd-loop/CLAUDE.md 是新檔。

已核對、沒問題的宣稱：
- 舊同意句：`git grep -n '使用者同意步驟 4 與 plan-review 用 Workflow' -- . ':!docs'` 在 HEAD 無命中。新句出現在 CLAUDE.md:24、install-dd-pipeline.sh:1498、skills/dd-loop/SKILL.md:70 與 :148、skills/plan-review/SKILL.md:49、templates/global/CLAUDE.md:622。兩份 README 與 CHANGELOG 未發布區塊的改寫句也改了。
- CHANGELOG 與設計文件引的路徑都存在：docs/measurements/2026-11-29-plan-review-workflow.md、docs/designs/2026-11-29-plan-review-workflow-design.md、docs/measurements/2026-10-23-reviewer-real-sessions.md。
- plan-review 秒數 86、89 對 145、148 與引用處一致。
- skills/dd-loop/CLAUDE.md 的 args 欄位、`【步驟 8】無法執行（args 不合法：…）` 與 `<<<路徑>>>`、「沒交回」，跟 step8.workflow.js 以及 SKILL.md 步驟 8 一致。SKILL.md:149 的「上面第一行取到的 `$f`」指的是 :130 的 `f=$(git config …)`，成立。
- 設計文件第 5 點說「仍成立、不改」的幾處在 HEAD 都還在：gen_loop.py:37、:73 的 improver、dd-init.md:158、dd-init-upgrade.sh:182、templates/global/CLAUDE.md:263。DD_PIPELINE_ARCHITECTURE.md 沒寫步驟 8 由誰派。
- CODE_EXT 含 js（scripts/check-claude-md.sh:42）。「腳本裡不能用 Date.now() 等」那句有 skills/plan-review/CLAUDE.md:29 可對照。

需要外部查證，我沒做：
- SKILL.md 步驟 8 退路裡的錯誤字串 `Workflow "dd-loop-step8" not found` 沒有量測紀錄證實，要用沒部署腳本的 `claude -p` 跑一發看實際訊息。
- 量測紀錄「沒驗證」一節已承認：agent 有沒有真的用 Skill 叫 claude-md-improver、docfile 臂有沒有讀 writing.md，沒有證據。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md 整份；diff 檔 637 行讀完。
- git grep 舊同意句與新同意句（排除 docs）→ 舊句 0 處，新句 6 處（見上）
- git grep 'install_skill_workflows' install-dd-pipeline.sh → 定義在 :811，呼叫在 :804
- git diff --name-only 4ec0743 2f62243 | grep CLAUDE.md，再算大小 → 6 份、142337 bytes
- git diff --name-only 2f62243 HEAD | grep CLAUDE.md → 4 份（根目錄、skills/dd-loop、templates/global、tests）
- grep '花多久' docs/measurements/2026-11-29-plan-review-workflow.md → 86/89/145/148，:39 標明是推測
- grep improver、CODE_EXT、README 的 dd-loop 表格列 → 見上

Not reported
- docs/measurements/CLAUDE.md:3 寫「每個目錄各有 CLAUDE.md」，但 docs/measurements/2026-11-26-plan-review-split/ 只有 out/、沒有 CLAUDE.md。這是既有問題，不在本段 diff 內，量測紀錄 :210 也已記到。
- README 兩份 Promoted Skills 表格的 dd-loop 列只寫「步驟 8 範圍」，沒寫步驟 8 現在也派 agent。我覺得不構成矛盾，沒有報。

## 處置

4 條都採納：量測紀錄的「多一層 agent」標成推測；「穩定少一半」改成「少一半（只量到 1 發）」；「約 0.11」改成「約 0.10–0.19」；「S1 的範圍」改成「上一段 plan-review 的範圍」並附設計文件路徑。外部查證（`not found` 錯誤字串）沒做，見 judge。
