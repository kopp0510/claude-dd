# S1 審查者 C（2026-12-13）

## 派工

Workflow 工具平行派出，`agentType: code-reviewer`，model：sonnet（agent 定義）。範圍 `git diff ea9464a 52a666b`。派工 prompt（路徑已去識別）：

````
你是程式碼審查者 C。職責：找漏洞，每條附證據（檔名與你讀到的原文、或你實跑的指令與輸出），沒證據不算。不寫優點。
材料檔：<scratchpad>/s1ag-diff.md（共 2009 行）。用 Read 的 offset／limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀 <repo> 底下的。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這次 diff 是「擋誤用的機制」與「測試的鑑別力」）。
材料檔「④ 已跑過的驗證」已確認，不要重跑整支測試；要驗某個具體輸入時，在 $(mktemp -d) 開拋棄式 git repo、用 `git show HEAD:scripts/check-claude-md.sh` 取出的 gate 副本實跑，跑完刪掉，不要動專案工作目錄的任何檔。
只用手上的資料判斷，需要外部查證的列出來交回。
你的重點：文件裡的宣稱對不對得上程式碼：scripts/CLAUDE.md 新條目與變異表、tests/CLAUDE.md、CHANGELOG.md、DD_PIPELINE_ARCHITECTURE.md、兩份 README 那兩行、docs/measurements/2026-12-13-agents-md-stub.md、gate 檔頭與新註解。逐句核對；另外查 repo 裡其他描述 gate 行為的地方（templates/global/CLAUDE.md §3.9、skills/dd-loop/SKILL.md、skills/task-planner/SKILL.md、commands/dd-init.md、scripts/dd-stop.sh、tests/CLAUDE.md、根目錄 CLAUDE.md）有沒有因為這次改動變成錯的句子（還沒做的 S2–S4 範圍內的不算，但要列出來）。
交回格式：每條「級別（Critical／Important／Smell）｜位置｜問題｜證據｜具體失敗情境」；最後列「Not reported」（看過、判定不算問題的）與「What I ran」。直接把報告當回覆文字交回，不要寫成檔。
````

## 發現

審查者交回的原文（路徑已去識別）：

````
審查者 C 報告（範圍：材料檔 s1ag-diff.md，ea9464a..52a666b，重點為文件宣稱 vs 程式碼）

Critical 0 / Important 3 / Smell 2

1. Important｜scripts/CLAUDE.md「AGENTS 模式多查三件事」③與 CHANGELOG「內容沒有被寫進那份一行檔」｜根目錄 stub 被寫進內容時，gate 不擋，而是無聲退回 CLAUDE.md 模式
   證據：scripts/check-claude-md.sh 第 55–56 行，不帶參數時 `AGENTS_MODE` 取決於 index 裡的根目錄 CLAUDE.md 是不是 stub。這份被 staged 的新內容就在 index 裡。所以 `bad_stub`（第 375–379 行）對根目錄 CLAUDE.md 永遠到不了。文件寫的是「staged 的 CLAUDE.md 旁邊有 AGENTS.md 時不可以有 stub 以外的內容」，沒有排除根目錄。
   實跑：拋棄式 repo，根目錄 stub 加 a/AGENTS.md 加 a/CLAUDE.md（stub）。同一個 commit 把根目錄 CLAUDE.md 改成 `# 全文`，改 a/x.sh，並讓 a/CLAUDE.md 有內容。結果 commit 通過，之後 `--docfile` 印 `CLAUDE.md`。
   失敗情境：有人把內容寫進根目錄 stub，這是 ③ 要防的誤用。結果沒有任何提示，整個專案被判成「沒轉換」。其他目錄的 AGENTS.md 此後不再受檢查，也不會被要求同步。
   測試的鑑別力：⑱ 的 h4 只測 a/CLAUDE.md，h2b 只測工作目錄的改動。沒有測「根目錄 stub 在同一個 commit 被 staged 成全文」。

2. Important｜README.md:43、README.zh-TW.md:131「每份 AGENTS.md 旁邊都有那份一行的 CLAUDE.md」（英文版：also requires that one-line CLAUDE.md next to each one）｜宣稱比程式碼寬
   證據：no_stub 只在迴圈裡查 `staged_dirs` 與 `owed`（check-claude-md.sh 第 390–398 行），也就是有程式碼變動或有欠帳的目錄。CHANGELOG 與 scripts/CLAUDE.md 寫的是「要求記憶檔的目錄」，那是對的。
   實跑：AGENTS 模式下，d/ 只有 AGENTS.md、沒有 stub、沒有程式碼。commit d/AGENTS.md 的改動，exit 0。
   失敗情境：使用者讀 README 以為 gate 保證每個 AGENTS.md 旁邊都有 stub。實際上純文件目錄缺 stub 時，Claude Code 載入不到它（依 docs/measurements/2026-12-13-agents-md-stub.md 的結論），gate 卻不報。

3. Important｜README.md:131 與 README.zh-TW.md 同段「Skipping only defers」、DD_PIPELINE_ARCHITECTURE.md 的「SKIP 不是豁免」｜`bad_stub` 沒有欠帳機制，SKIP 可以繞過
   證據：`bad_stub` 只看這次 staged 的 CLAUDE.md（第 375–382 行），沒有追溯。
   實跑：`SKIP_DOC_CHECK=1` 的 commit 把內容寫進 a/CLAUDE.md，同時更新 a/AGENTS.md 並改 a/x.sh。之後一個正常 commit（只改 d/AGENTS.md）exit 0，a/CLAUDE.md 到現在還有內容。原因是 a 這個目錄在 SKIP commit 裡已經補了 AGENTS.md，所以不算欠帳，no_stub 也不會被觸發。
   失敗情境：檢查點 commit 用 SKIP 時寫壞的 stub 永遠不會被抓到。`no_root` 沒有這個問題，因為它每次正常 commit 都重算。scripts/CLAUDE.md 的 AGENTS 條目沒有說明這個缺口。

4. Smell｜skills/dd-loop/SKILL.md:130 與 :138、skills/dd-loop/CLAUDE.md:15、skills/dd-loop/SKILL.md:157、skills/dd-loop/step8.workflow.js:29｜這次改動讓這幾句與 gate 不一致（屬 S3，列出備查）
   - SKILL.md:138「沒設或設成空字串就是 `CLAUDE.md`，跟 gate 的讀法一樣」，現在對自動偵測成 AGENTS 的專案是錯的。
   - SKILL.md:130 的範圍指令取到 `f=CLAUDE.md`。
   - CLAUDE.md:15「沒設就是 CLAUDE.md」，workflow 的 `a.docfile === 'CLAUDE.md'` 判斷同理。
   失敗情境：轉換後的專案步驟 8 範圍列出的是 stub CLAUDE.md，改叫 claude-md-improver 審 stub。S3 做完前這幾句是錯的。
   其他屬 S3 範圍、尚未處理的：commands/dd-init.md Phase 3 寫死 CLAUDE.md 的訊息。scripts/CLAUDE.md 的「已知限制」說「設了 dd.docfile 的 repo」才會有 gate 認的檔名與訊息不一致，現在自動偵測的專案也會，措辭過窄。

5. Smell｜README.md:43｜英文版把「Claude Code loads a subdirectory's AGENTS.md only through it」寫成無條件。docs/measurements/2026-12-13-agents-md-stub.md 的限制是：只測 haiku、每種 2 發、只測上層有 CLAUDE.md 時。CHANGELOG 的寫法有「上層有 CLAUDE.md 時」，README 沒有。

Not reported（看過，判定不算問題）
- scripts/CLAUDE.md 變異表 9 列，我實跑了 8 列（其中 `if false`、`if true`、symlink 的 mode case、旁邊要有 AGENTS.md 那行、`no_root=0` 是一批，後補 `END` 恆真、`no_stub` 的 `index_is_stub "$stub"`→true、`bad_stub` 的 `index_is_stub "$f"`→true）。全部和表格吻合。
  - `if false`：只有 `said "a/AGENTS.md"` 一則紅。
  - `if true`：只有兩則 `--docfile` 紅。
  - 拿掉 mode case：expect 加 said 共 2 則紅。
  - 拿掉「旁邊要有 AGENTS.md」：1 則紅。
  - `no_root=0`：expect 加 2 則 said 紅。
  - `END` 恆真：42 個 ❌，從頭一路紅。
  - `no_stub`→true：5 個 ❌，吻合表列的「新目錄只有 AGENTS.md」與 symlink 各自的 expect 加 said。
  - `bad_stub`→true：3 個 ❌。
  - 沒跑：「自己設 dd.docfile=AGENTS.md 時也把 `AGENTS_MODE` 設成 1」那列。
- tests/CLAUDE.md 的 ⑱ 位置（⑰ 之後、⑯ 之前）、三個 repo（ag1、ag2、ag3）、`docfile_is`、`undo18` 的描述都和 test-gate.sh 一致。
- CHANGELOG「沒轉換的專案行為不變」：程式碼上成立。
  - AGENTS_MODE=0 時，兩個提早 exit 的條件加上的項目都是恆真。
  - 已手動寫過「根目錄 CLAUDE.md 只有 `@AGENTS.md`」的專案是例外，那是設計上要改變的。
- dd-stop.sh（第 202 行，不帶參數）、pre-commit 框架（`pass_filenames: false`）、lefthook、githooks/pre-commit 都不帶參數，所以「不帶參數讀 index」的前提成立。
- ARCH 第 195 行的「三處使用點」與 scripts/CLAUDE.md「檔名在三處各自出現」一致。
- 檔頭註解、`--docfile` 說明和程式碼一致。

需要外部查證，沒做
- 官方文件 `https://code.claude.com/docs/en/memory.md` 對 `claude-md-or-agents-md` 預設值的說法，測量文件宣稱一致。我沒網路驗證。
- ubuntu（bash 5、mawk/gawk）上 `is_stub` 的 awk（`gsub(/^[ \t]+|[ \t]+$/, "")`）行為，材料第 ④ 節自己也寫沒跑。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 套用「擋誤用機制三件事」與「鑑別力測試要比對固定版輸出」兩條。
- Read s1ag-diff.md 全部（1–1200 分段讀，尾段 1995–2010；第 1200 到 1995 行是 test-gate.sh 已有部分，不屬本次 diff 的部分只用 grep 找標題）。
- `git grep` 在 templates、commands、skills、scripts、CLAUDE.md、tests/CLAUDE.md 找 dd.docfile、DOC_FILE、check-claude-md.sh、--segment-base → 找到上面第 4 項的幾處。
- `git archive HEAD` 解到暫存目錄，對 gate 做變異副本 → 8 列都和表格一致（見上）。
- 拋棄式 repo 三個探針（根目錄 stub 被 staged 成全文、純文件目錄缺 stub、SKIP commit 寫壞 stub）→ 分別是第 1、2、3 項。
- 暫存目錄與 /tmp/c_* 副本已刪。
````

## 處置

- 根目錄 stub 被寫進內容不擋（Important）：採納，與 A 的第 1 條重疊，修法見 `S1-b.md`。
- README「每份 AGENTS.md 旁邊都有」比程式碼寬（Important）：採納，兩邊都動。gate 的迴圈連 staged 的 AGENTS.md 一起看（只有文件的新目錄也要 stub，測試加一則）；沒被 commit 碰到的目錄仍然不查，所以兩份 README 改成「這次 commit 碰到的每份 AGENTS.md 旁邊、以及改了程式碼的目錄」。
- `SKIP_DOC_CHECK=1` 的 commit 寫壞 stub 不記帳（Important）：採納成文件，不改程式。寫進 `scripts/CLAUDE.md`「擋不到的」與 CHANGELOG；之後的 commit 再碰到那個目錄的 CLAUDE.md、AGENTS.md 或程式碼時會抓到（gate 那個迴圈現在連 AGENTS.md 一起看）。沒有替 stub 另做欠帳：那要改 `owed_dirs` 的記帳對象，超出這一段。
- dd-loop 那幾句與 gate 不一致（Smell）：屬 S3，設計文件 S3 已列（`skills/dd-loop/SKILL.md` 步驟 8 的範圍指令、`step8.workflow.js`、`commands/dd-init.md`）；`scripts/CLAUDE.md`「已知限制」那句補上自動偵測的 repo。
- README 英文版把載入條件寫成無條件（Smell）：採納，兩份 README 都加上「實測一次、上層有 CLAUDE.md 時」。
- 外部查證（官方文件的說法）：沒有重查；`docs/measurements/2026-12-13-agents-md-stub.md` 記的是 2026-12-13 讀到的內容。
