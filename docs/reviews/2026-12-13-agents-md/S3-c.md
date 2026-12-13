# S3 審查者 C（sonnet）

2026-12-13，範圍 `git diff b227170 80e2305`。Workflow 平行派三個 `code-reviewer`，這一份是第 3 個回來的。本機路徑換成 `<repo>`、`<scratchpad>`。

## 派工

Workflow 給它的 prompt 是「先用 Read 讀 `<scratchpad>/s3-rev-C.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者 C。職責：找漏洞、每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。全程唯讀：不改檔、不 commit。

範圍：repo <repo> 的 `git diff b227170 HEAD`（三個 commit：/dd-init、dd-loop、task-planner 與 dd-stop 改認 AGENTS.md）。
材料在 <scratchpad>/s3-diff.txt（共 2009 行）：用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。
裡面有整段 diff、幾個被改到的檔在 HEAD 的整檔、已經跑過的驗證與預期值。被改到的檔一律讀材料裡那一份或 `git show HEAD:<路徑>`，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀。
材料「④」列的驗證已確認，不要重跑測試、CI、安裝腳本；也不要執行 ./install-dd-pipeline.sh。要實驗就在 $TMPDIR 下自己開的拋棄式目錄做，gate 用 `git show HEAD:scripts/check-claude-md.sh` 抽出來的副本。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判。
只用手上的資料判斷，需要外部查證的列出來交回。

背景（事實）：「stub」= 去掉空白行後只有一行 @AGENTS.md 的 CLAUDE.md。gate（scripts/check-claude-md.sh，這段沒改它）沒設 dd.docfile 而根目錄 CLAUDE.md 是 stub 時記憶檔名解析成 AGENTS.md；`--docfile` 印解析結果。
部署在使用者機器上的 gate 可能是還沒有 --docfile 的舊版（只用 --commands-only 更新指令的人）：舊版把不認得的參數當成一次 pre-commit 檢查來跑。
設計文件：docs/designs/2026-12-13-agents-md-design.md（S3 一節與它底下的「設計補充」）。專案規則在各層 CLAUDE.md。

你的重點：文件裡的宣稱對不對得上實際：templates/global/CLAUDE.md 新加的幾句、skills/dd-loop/SKILL.md 步驟 7 與 8 的新段落、skills/task-planner/SKILL.md、commands/dd-stop.md、skills/code-simplifier/SKILL.md、promote/SKILL.md、UPGRADING.md 新的一節、CHANGELOG.md 未發布、DD_PIPELINE_ARCHITECTURE.md、兩份 README、scripts/CLAUDE.md、tests/CLAUDE.md。逐句核：它引的別處（檔名、節名、指令、行為）存在嗎、說法跟 gate 與腳本實際行為一致嗎、同一件事在不同檔講法有沒有矛盾、還有沒有該改而沒改的地方（git grep 'CLAUDE\.md' 找會讀寫專案記憶檔而沒跟著改的指令或 skill 文字）。UPGRADING「要取消轉換」那句照它做 gate 過得了嗎。
重點之外看到的問題照樣報。

交回格式：每條「級別（Critical／Important／Smell）｜檔案與原文｜問題｜具體的失敗情境｜證據」；最後兩節「Not reported」（看過、判斷不是問題的）與「What I ran」（跑過的指令）。
````

## 發現

逐字原文：

````
審查者 C 報告。範圍：git diff b227170 HEAD（HEAD=80e2305），重點是文件宣稱對不對得上 gate 與腳本的實際行為。Critical 0 / Important 4 / Smell 4。

【Important】

1. Important｜UPGRADING.md「要取消轉換：同一個 commit 把根目錄 `AGENTS.md` 的內容搬回 `CLAUDE.md` 並 `git rm` 根目錄 `AGENTS.md`」
   - 問題：照做後那個 commit 過得了 gate，但專案停在半轉換狀態。子目錄的 stub 與 `AGENTS.md` 都還在，只有根目錄退回。
   - 失敗情境：取消之後有人改 `src/a.py` 的 commit 被擋，訊息是「未同步更新：src/CLAUDE.md」。子目錄的內容在 `src/AGENTS.md`，gate 卻要人去改那一行的 stub，所以內容會寫進 stub 或被 SKIP 掉。
   - 同一件事兩檔矛盾：S2 的 `commands/dd-agents.md`「已知限制」寫的是「把每個目錄的 AGENTS.md 內容搬回 CLAUDE.md」，新的 UPGRADING 只講根目錄。
   - 證據：我在 $TMPDIR 用 `git show HEAD:scripts/check-claude-md.sh` 抽出的 gate 實跑。fixture 是根目錄與 src/ 各有 stub 加 AGENTS.md。照 UPGRADING 那句做，cancel commit 的 exit=0，`--docfile` 印 CLAUDE.md，之後 `src/a.py` 的 commit 被擋，印出「未同步更新：src/CLAUDE.md」。

2. Important｜UPGRADING.md 新一節第 5 步「想把蓋章區塊升到現行版就再跑一次 `/dd-init`」（寫成可選）
   - 問題：對照 `commands/dd-init.md` 的 rev 13 差異條目：「rev 13 沒有…那一段：已經轉成 AGENTS.md 的專案照區塊的字面做，步驟 7 會把內容寫進那一行的 `CLAUDE.md`」。UPGRADING 把它講成可選，兩邊矛盾。
   - 失敗情境：轉換後沒重跑 `/dd-init`，AGENTS.md 裡還是 rev 13 區塊。`git show b227170:commands/dd-init.md` 第 154–155 行寫的是步驟 7「/revise-claude-md 寫進 CLAUDE.md」。UPGRADING 自己說專案 CLAUDE.md 的優先序高於全域，所以新加的全域 §3.9 步驟 7 那句會被舊區塊蓋過，建議寫進 stub，之後的 commit 被 gate 的 bad_stub 擋下。
   - 證據：UPGRADING 新一節第 5 步原文、`commands/dd-init.md` 的 rev 13 條目、`git show b227170:commands/dd-init.md` 的步驟 7 原文。

3. Important｜skills/self-improving-agent/CLAUDE.md 新加那條「`skills/remember`, `skills/review`, `skills/status` and the agents only read `CLAUDE.md` through that import and were not changed」，以及設計文件分類表把 `skills/self-improving-agent/` 其餘判成「不改：只讀不寫；已知限制只有 status」
   - 問題：`review` 與 `memory-analyst` 是用 Read 明確去讀 `CLAUDE.md` 檔，不是靠 import。Read 不會展開 `@AGENTS.md`，在已轉換的專案讀到的是那一行。
   - 失敗情境：`skills/self-improving-agent/skills/review/SKILL.md:88-95` 的 Step 4 與 `agents/memory-analyst.md:26-31` 要拿 MEMORY.md 去比對「重複的規則」與「矛盾」。在已轉換的專案，AGENTS.md 裡已有的規則被當成「待升級的新規則」，矛盾也看不出來。這種漏報不會有任何訊號。
   - 證據：`git show HEAD:skills/self-improving-agent/skills/review/SKILL.md` 第 90–95 行「Read the CLAUDE.md files…Compare」。`memory-analyst.md` 第 27–28 行同樣寫法。

4. Important｜skills/plan-review/SKILL.md:204，設計文件分類表判「不改：審查者讀到 stub 的 @AGENTS.md 那一行就是指路」
   - 問題：這句原文是「在各層 CLAUDE.md 搜「新增」「同時改」「同批」「要一起」「同步」「手動同步」」，是對 CLAUDE.md 檔做搜尋。
   - 失敗情境：已轉換的專案，各層 CLAUDE.md 只有一行 `@AGENTS.md`，搜尋 0 命中。審查者得到「沒有要一起改的地方」，漏改清單這道檢查靜默通過，正是專案 CLAUDE.md 與全域 §2.6 說的「漏改不會報錯」那種缺口。`skills/plan-review/review.workflow.js:155` 與 SKILL.md:176、:198 的「專案規則在根目錄與各層 CLAUDE.md」也有同樣問題。
   - 這是 S3 的「該改而沒改」範圍，我沒法確認設計上是否已接受這個後果，需要使用者決定：是接受這個限制並寫進已知限制，還是改字（改字會讓既有實測不算數）。

【Smell】

5. Smell｜commands/dd-stop.md 新句「那一段列的檔名、兩組的標題、每行的開頭都是那個檔名」
   - 問題：gate 只有「缺少 ${DOC_FILE} 的目錄」那組標題帶檔名。另一組標題是固定的「未同步更新：」（`git show HEAD:scripts/check-claude-md.sh` 約第 449 行），所以「兩組的標題都是那個檔名」不對。
   - 另外 AGENTS 模式的 `off` 還可能多印「缺少一行 @AGENTS.md 的 CLAUDE.md」那組（no_stub），這份文件沒提。同檔第 393 行舊句仍寫「缺少 CLAUDE.md 的目錄」，與新句並存。

6. Smell｜README.zh-TW.md 與 README.md 的 `/dd-init` 列：「已經有 `CLAUDE.md` 的專案照舊蓋在它上面」/「a project that already has a `CLAUDE.md` keeps it」
   - 問題：CLAUDE.md 是 stub 的已轉換專案，蓋章實際落在 AGENTS.md，不是蓋在 CLAUDE.md 上。這句只對還沒轉換的專案成立。

7. Smell｜CHANGELOG.md 未發布段「結果記在 `docs/reviews/2026-12-13-agents-md/S3-judge.md`」
   - 問題：HEAD 沒有這個檔（`git cat-file -e` 回「路徑不存在於 HEAD」；該目錄只有 S1、S2 的報告）。可能是等步驟 4 的報告產出，commit 前要確認它真的在。
   - 同一段另說「沒有乾跑：promote 那一句與 commands/dd-stop.md 新加的那幾句」。專案 CLAUDE.md「新增 Command 步驟」要求改 commands 也乾跑，這是申報過的例外，只是記一筆。

8. Smell｜設計文件 S3 本文第 420 行寫「`install-dd-pipeline.sh` 環境檢查的「AGENTS.md 載入」那行措辭照新路線核一次」，diff 沒動 `install-dd-pipeline.sh`，也沒記核對結果
   - 現況：install-dd-pipeline.sh 約 497 行仍印「兩種都要讀：把 Project instructions 設成 claude-md-and-agents-md」，沒提 stub 路線不需要設。這與新的 DD_PIPELINE_ARCHITECTURE.md 第 199 行（轉過的專案不用改設定）不矛盾，因為那行本來就標「可選」。但待辦沒有結論，建議補一句「核過，不改」。

【Not reported（看過、判斷不是問題）】
- 取檔名的指令：`--docfile` 在 gate 裡早於 SKIP_DOC_CHECK 與暫停處理（`case "$1"` 在第 262 行），且 gate 已 `cd "$top"`，所以從子目錄跑、`dd.stopped` 與 `SKIP_DOC_CHECK=1` 下都能印對。`dd-stop.sh` 的 `doc_name()` 與 SKILL.md 的前兩行判斷一致。
- dd-loop SKILL 步驟 8 的 `[ -n "$f" ] && base=... | while` 優先序與舊版相同；`--docfile` 非 0 時整段不印東西並 exit 非 0，與文字說明一致。
- 全域模板新句引的別處都存在：dd-loop 的「步驟 8：先算範圍」「步驟 7、8 的關係」第一條；§7.2 前兩列確實是 improver 與 revise。
- CHANGELOG 說「§3.9 步驟 7、8、§4.1、§4.4、§7.2 各補一句」，與 template diff 的五處吻合；「七種情況」與 ④ 的 n1、n2、c1、u1、a1、c2、o1 吻合。
- task-planner 規則區塊新增那條涵蓋區塊內寫 CLAUDE.md 的 138、136–137、142 行；非區塊的 75、113 行由第 112 行涵蓋。
- scripts/CLAUDE.md 引的 `inL()`、`CLAUDE.md 維護` 錨點、`commands/dd-init.md` 第 7 步 awk 都存在；tests/CLAUDE.md 與 CHANGELOG 的 O 節描述和 test-dd-stop.sh diff 一致。
- 設計文件分類表其餘「不改」項（code-reviewer／code-simplifier 官方備份、verification-gate、gate-guard 等）沒發現會寫入記憶檔的行為。`design-brainstorm/SKILL.md:31` 讀 CLAUDE.md 認模式，與第 4 項同型但影響更小，沒單列。
- 沒有拿 ④ 已確認過的測試、CI、安裝腳本再跑一次。

【What I ran】
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 套用的是「diff 動到的識別符各 git grep、逐條核 HEAD 還成立嗎」那條。
- Read s3-diff.txt（1–~950、1180–1290、1995–2010）→ 讀完 diff 與材料 ④ 的驗證清單。
- git show HEAD:scripts/check-claude-md.sh | sed/grep（--docfile、is_stub、AGENTS_MODE、left_mode、no_stub、結尾訊息）→ 確認取檔名的流程與各組標題。
- git show HEAD:skills/task-planner、HEAD:skills/dd-loop/SKILL.md、step8.workflow.js、promote、remember、review、status、memory-analyst、plan-review 的 CLAUDE 出現處 → 找到第 3、4 項。
- git show b227170:commands/dd-init.md | grep 步驟 7、8 → rev 13 區塊步驟 7 寫的是 /revise-claude-md 寫進 CLAUDE.md。
- git grep -c 'CLAUDE\.md' HEAD -- commands skills scripts templates agents output-styles rules，加 git grep 'CLAUDE.md gate' 與 '進度以|指路句'、'docfile'、rev 13／14 殘留 → 對照設計文件分類表，沒有其他漏改。
- git cat-file -e HEAD:docs/reviews/2026-12-13-agents-md/S3-judge.md → 路徑不存在於 HEAD（第 7 項）。
- 拋棄式 repo（mktemp -d，內有 gate 副本）：根目錄與 src/ 都是 stub 加 AGENTS.md，照 UPGRADING 取消轉換那句做 → cancel commit exit=0，之後改 src/a.py 的 commit 被擋（「未同步更新：src/CLAUDE.md」）。
````

## 處置

- Important 1（UPGRADING「取消轉換」只講根目錄）：採納。審查者回來之前主對話已經改成「每個轉過的目錄都搬回、根目錄那一份的兩件事同一個 commit」；審查者實跑的結果跟這個改法一致。
- Important 2（UPGRADING 把重跑 `/dd-init` 寫成可選）：採納。第 5 步改成要做，並寫出不做的後果；CHANGELOG 那一條補一句。
- Important 3（`review`、`memory-analyst` 是用 Read 讀 CLAUDE.md）：採納。兩處各補一句（只有那一行時改讀同目錄的 `AGENTS.md`），`skills/self-improving-agent/CLAUDE.md` 那條記錄改成實際情況。沒有乾跑。
- Important 4（plan-review 叫審查者在各層 CLAUDE.md 搜同步規則）：需使用者決定。那幾句會原樣進 subagent prompt，改字之後先前的實測不算它的；設計文件與 CHANGELOG 記成已知沒改的，問題在最終回報交給使用者。
- Smell 5（dd-stop.md「兩組的標題」）：採納，改成只有「缺少 … 的目錄」那一組帶檔名，並補「缺少一行 @AGENTS.md 的 CLAUDE.md」那一組。
- Smell 6（README「已經有 CLAUDE.md 的專案」）：採納，兩份都改。
- Smell 7（CHANGELOG 指到還不存在的 `S3-judge.md`）：這份報告與 `S3-judge.md` 同一個 commit 進來。
- Smell 8（設計文件的待辦沒有結論）：採納，設計文件補「核過、不改」與理由。
