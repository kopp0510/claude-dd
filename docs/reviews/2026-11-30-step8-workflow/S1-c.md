# S1-c（rev-opus，opus）

## 派工

Workflow 工具，`agentType: 'code-reviewer'`，model opus。prompt：

你是 8 步開發迴圈步驟 4 的審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：這一段的整段 diff（git diff 2f62243 HEAD），已存成 /private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1-step8-diff.txt（637 行，最後一行是 `<<<diff 檔結束>>>`）。用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔以 diff 檔裡那一份為準；沒被改到的檔照常讀專案。
這段做的事：dd-loop 步驟 8 改成主對話用 Workflow 工具（name: "dd-loop-step8"）跑 skills/dd-loop/step8.workflow.js，每份記憶檔一個 sonnet agent；同意句、README、CHANGELOG、測試、量測紀錄同步。
diff 檔第 ④ 節列的驗證已經跑過、已確認，不要重跑。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段動到識別符：workflow 名稱、同意句、檔名；也動到測試的斷言）。
職責：找漏洞。每條發現附證據（路徑:行，或 grep 指令與輸出）；沒證據的不要寫。特別查：文件與註解裡的宣稱（引別處的路徑、行號、數字、句子）在 HEAD 還成立嗎；同意句改字後引用它的地方是否都改了（git grep）；SKILL.md 步驟 8 的文字照做時會不會卡住或互相矛盾；腳本的 args 檢查與回傳格式和 SKILL.md、skills/dd-loop/CLAUDE.md 寫的是否一致；測試斷言能不能證明它宣稱的事。
只用手上的資料判斷，需要外部查證（上網、跑 claude -p）的列出來交回。不改檔、不 commit。報告照你的 agent 定義的格式（含 Not reported、What I ran），當作最後的文字交回。
你的重點：腳本邏輯與 SKILL.md 步驟 8 照做時的每條分支（主路線、核對、退路、docfile），以及測試與量測紀錄的斷言/結論證明了什麼。

## 發現

Critical 0 / Important 2 / Smells 0：審的是 git diff 2f62243 HEAD（diff 檔整份，到 `<<<diff 檔結束>>>`），重點看 step8.workflow.js、SKILL.md 步驟 8、測試、量測紀錄

[Important] skills/dd-loop/SKILL.md:151（第 3 點「逐份核對」）寫了「改到別的檔，那處改回快照的內容」，但照這段流程做，主對話看不到範圍外的檔被改，也改不回去。
  Failure：快照只存範圍內那幾份（第 1 點，:146），核對也只對每份跑 `git diff --no-index <快照> <檔>`。agent 是 general-purpose，有 Edit、Write、Bash（step8.workflow.js:40）。假設它違反「只准改這一份」（:23），去改了某支原始碼或範圍外的 CLAUDE.md，這兩個步驟都看不到，而且快照裡也沒有那個檔可以拿來「改回」。第 4 點退路（:153）也一樣：Workflow 中途報錯而有些 agent 已經動過檔時，退路只說「主對話自己逐份用 improver 審」，沒說要先拿快照比，agent 已經改過的地方就沒人核對。
  Evidence：SKILL.md:146 和 :151 的原文；全檔 `git grep -n 'git status' -- skills/dd-loop/SKILL.md` 只在 :105 命中，跟步驟 8 無關，也就是派工前後沒有任何「列出工作目錄改動」的步驟。

[Important] docs/designs/2026-11-30-step8-workflow-design.md:12 寫「只有主對話 context 穩定少一半」，量測紀錄撐不起「穩定」兩個字。
  Failure：量測檔對 context 只有一筆比較：「主對話 context 最後一輪 Workflow 臂約 71k、自己審約 137k（第一發）」。第二發沒有記，其他範圍大小的格子也沒有記。使用者「統一走 Workflow」的決定理由就記在這一行，日後回頭看會以為 context 減半有好幾發證據。
  Evidence：`git grep -n 'context' -- docs/measurements/2026-11-30-step8-workflow.md` 只有第 46 行一筆，結尾標「（第一發）」。

核過、成立的：
- 舊同意句「使用者同意步驟 4 與 plan-review」在 `docs` 以外已經沒有命中。新句命中 9 行：CHANGELOG 兩條、CLAUDE.md、README.zh-TW.md、安裝腳本、dd-loop SKILL.md 兩處、plan-review SKILL.md、全域模板。README.md 是改寫過的說法，已另外讀過。
- 腳本的 args 檢查（缺欄位、`files` 空或不是陣列、某項不是字串）和回傳格式（`<<<路徑>>>` 分段、「沒交回（回 null 或空字串）」），跟 SKILL.md:149–153、skills/dd-loop/CLAUDE.md 寫的一致。CLAUDE.md 沒寫第三項「某項不是字串」，但 SKILL.md 把所有「無法執行」都導去退路，所以不會卡住。
- 安裝腳本：`install_skill_workflows()` 用 glob 找 `*.workflow.js`（install-dd-pipeline.sh:814），uninstall 用 `rm -f "$WORKFLOWS_DIR/$skill."*.workflow.js`（:1449），所以設計文件說「不改安裝腳本」成立。
- 測試：test-install.sh 開了 `set -e`，`cmp -s` 不同就會中止，那條部署斷言有效。uninstall 那條 `[ ! -e ]` 本身不證明檔案曾經裝上，但同一支前面在 SANDBOX 已經斷言過首次安裝會部署它，所以能接受。
- 量測紀錄的數字對得上：92 對 143 贏、74 對 66 輸 8 秒；每份多 0.11 美元在 3 份和 8 份那兩格成立，2 份和 6 份那兩格是 0.13–0.19，「約 0.11」偏低但方向沒錯。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md → 全文
- Read 和 sed 讀 diff 檔 1–637 行 → 讀到 `<<<diff 檔結束>>>`
- git grep '使用者同意步驟 4 與 plan-review' → 只在 docs/ 下
- git grep '使用者同意步驟 4、8 與 plan-review 用 Workflow' -- . ':!docs' → 9 行
- grep DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md 的 workflow 字樣 → 都是通稱，沒有過期的地方
- grep install-dd-pipeline.sh 的 install_skill_workflows 和 WORKFLOWS_DIR → :811–831、:1449
- grep skills/plan-review/review.workflow.js 的 null 處理 → :88，agent 失敗時回 null 不丟例外，跟 step8 的處理方式一致
- grep tests/test-install.sh 的 set -e 和 uninstall 段 → :15、:93–100
- git grep 'context' 量測與設計文件 → 只有量測檔:46 一筆
- git grep '別的檔\|git status' skills/dd-loop/SKILL.md → :105、:151

Not reported：沒有重跑 ④ 列的驗證（照指示）。Workflow 工具在 agent 跑到一半時被中止或逾時，會不會留下已經改了的檔、會不會回報錯誤，要用 `claude -p` 實測才能確定（對應第一條發現的退路那一半）。全域模板 §7.4 那個條目的標題仍是「§3.9 迴圈裡的步驟 3、4」，底下的同意句卻也涵蓋步驟 8，這只是措辭，沒有失敗情境。

## 處置

2 條都採納：SKILL.md 步驟 8 第 1 點加存 `git diff HEAD`、未追蹤清單，第 3 點加前後比對抓範圍外改動，退路加「報錯時先比過再審」；「穩定」那條同 b。
