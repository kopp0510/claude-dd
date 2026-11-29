# S1-a（rev-sync，sonnet）

## 派工

Workflow 工具，`agentType: 'code-reviewer'`，model sonnet。prompt：

你是 8 步開發迴圈步驟 4 的審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：這一段的整段 diff（git diff 2f62243 HEAD），已存成 /private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1-step8-diff.txt（637 行，最後一行是 `<<<diff 檔結束>>>`）。用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔以 diff 檔裡那一份為準；沒被改到的檔照常讀專案。
這段做的事：dd-loop 步驟 8 改成主對話用 Workflow 工具（name: "dd-loop-step8"）跑 skills/dd-loop/step8.workflow.js，每份記憶檔一個 sonnet agent；同意句、README、CHANGELOG、測試、量測紀錄同步。
diff 檔第 ④ 節列的驗證已經跑過、已確認，不要重跑。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段動到識別符：workflow 名稱、同意句、檔名；也動到測試的斷言）。
職責：找漏洞。每條發現附證據（路徑:行，或 grep 指令與輸出）；沒證據的不要寫。特別查：文件與註解裡的宣稱（引別處的路徑、行號、數字、句子）在 HEAD 還成立嗎；同意句改字後引用它的地方是否都改了（git grep）；SKILL.md 步驟 8 的文字照做時會不會卡住或互相矛盾；腳本的 args 檢查與回傳格式和 SKILL.md、skills/dd-loop/CLAUDE.md 寫的是否一致；測試斷言能不能證明它宣稱的事。
只用手上的資料判斷，需要外部查證（上網、跑 claude -p）的列出來交回。不改檔、不 commit。報告照你的 agent 定義的格式（含 Not reported、What I ran），當作最後的文字交回。
你的重點：同步點。照根目錄 CLAUDE.md、各層 CLAUDE.md 寫的「同批」「同時改」「手動同步」規則逐條對這段 diff，找漏改的地方。

## 發現

Critical 0 / Important 1 / Smells 0 — git diff 2f62243 HEAD，只查同步點（同意句、同批規則、部署陣列、README、測試、各層 CLAUDE.md）

[Important] /Volumes/T7/home/project/my_project/claude-dd/README.md:167 與 README.zh-TW.md:173 還寫「設了 dd.docfile 的專案，步驟 8 改成自己逐份審（reviews the files by hand）」，而這段 diff 讓那種專案走 Workflow，由 agent 讀 writing.md 審
  Failure: 設了 `dd.docfile=AGENTS.md` 的使用者照 README 以為主對話手審，實際是 sonnet agent 平行審並直接改檔（`skills/dd-loop/step8.workflow.js:32-34` 的 docfile 分支）；只有退路才是手審（`SKILL.md:156`）。
  Evidence: `git grep -n improver -- README.md README.zh-TW.md` 的輸出；設計文件第 5 項只列「README 迴圈第 8 步那行（README.md:121）等仍成立」，沒提這兩行。兩份 README 須同批更新（根目錄 CLAUDE.md 注意事項）。

已逐條核過、沒有漏改的同步點：
- 舊同意句「使用者同意步驟 4 與 plan-review 用 Workflow … 派審查者」：在 docs 與 CHANGELOG 以外 `git grep` 零命中。新句出現在 templates/global/CLAUDE.md:622、install-dd-pipeline.sh:1498、skills/dd-loop/SKILL.md:70 與 148、skills/plan-review/SKILL.md:49、根目錄 CLAUDE.md:24，兩份 README 的改寫說法（README.md:126、README.zh-TW.md:129）也改了。根目錄 CLAUDE.md 裡的 grep 指令已換成新句。
- 部署陣列：`install_skill_workflows()` 掃每個 skill 的 `*.workflow.js`，所以 `dd-loop` 不必動陣列。解除安裝的 `rm -f "$WORKFLOWS_DIR/$skill."*.workflow.js`（install-dd-pipeline.sh:1449）涵蓋 `dd-loop`。
- tests/test-install.sh:58 與 :103 加了 cmp 與刪除斷言，tests/CLAUDE.md:10 同步。`~/.claude/workflows/` 裡兩支腳本都在。
- 新增 skills/dd-loop/CLAUDE.md，args 欄位（root、files、docfile）與失敗回傳字串跟腳本一致（step8.workflow.js:12-20）。SKILL.md:149 也一致。
- 兩份 README 的「不編號步驟」那句都已改成含 dd-loop。
- 蓋章區塊沒動，所以不跳 `dd-loop-rev`，`commands/dd-init.md:158` 與 `templates/global/CLAUDE.md:263` 的「用 improver」在 Workflow 路線下仍成立。
- DD_PIPELINE_ARCHITECTURE.md 只有 :39 與 :78 提到 workflows，措辭泛稱，仍成立。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 無命中的適用教訓以外，只用了「diff 動到識別符要各跑 git grep」那條
- Read diff 檔（行 1–637，分三段讀完）→ 已讀
- `git grep -n '使用者同意步驟 4 ' -- . ':!docs/reviews'` → 只剩 CHANGELOG.md:30（已發布性質的 11-29 條目，正確）與 docs/designs 兩處
- `git grep -nE '使用者同意|用 Workflow 工具派|Workflow 工具派|consent'` → 上列新句各處
- `git grep -n 'plan-review|improver|workflow' -- install-dd-pipeline.sh tests DD_PIPELINE_ARCHITECTURE.md .github README*` → 如上
- 讀 install-dd-pipeline.sh:805-830、1440-1452 → 見上
- `ls ~/.claude/workflows` → dd-loop.step8.workflow.js、plan-review.review.workflow.js

Not reported
- CHANGELOG.md:12：plan-review 那條（未發布區塊）被就地改成「同意句擴大成步驟 4、8 與 plan-review」，事實上那是步驟 8 這段做的；新舊兩條重複描述同一個改動。未發布區塊可改，且無失敗情境，所以不列。
- 需外部查證的沒有。
- 腳本行為與 SKILL.md 步驟 8 的流程邏輯不是這次的重點，沒深查。

## 處置

採納：README.md 與 README.zh-TW.md 的 docfile 那句改成「不用 improver，照 `skills/dd-loop/writing.md` 的判準逐份審」（兩條路都成立）。
