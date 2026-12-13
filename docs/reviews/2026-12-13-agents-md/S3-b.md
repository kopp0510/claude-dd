# S3 審查者 B（sonnet）

2026-12-13，範圍 `git diff b227170 80e2305`。Workflow 平行派三個 `code-reviewer`，這一份是第 2 個回來的。本機路徑換成 `<repo>`、`<scratchpad>`。

## 派工

Workflow 給它的 prompt 是「先用 Read 讀 `<scratchpad>/s3-rev-B.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者 B。職責：找漏洞、每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。全程唯讀：不改檔、不 commit。

範圍：repo <repo> 的 `git diff b227170 HEAD`（三個 commit：/dd-init、dd-loop、task-planner 與 dd-stop 改認 AGENTS.md）。
材料在 <scratchpad>/s3-diff.txt（共 2009 行）：用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。
裡面有整段 diff、幾個被改到的檔在 HEAD 的整檔、已經跑過的驗證與預期值。被改到的檔一律讀材料裡那一份或 `git show HEAD:<路徑>`，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀。
材料「④」列的驗證已確認，不要重跑測試、CI、安裝腳本；也不要執行 ./install-dd-pipeline.sh。要實驗就在 $TMPDIR 下自己開的拋棄式目錄做，gate 用 `git show HEAD:scripts/check-claude-md.sh` 抽出來的副本。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判。
只用手上的資料判斷，需要外部查證的列出來交回。

背景（事實）：「stub」= 去掉空白行後只有一行 @AGENTS.md 的 CLAUDE.md。gate（scripts/check-claude-md.sh，這段沒改它）沒設 dd.docfile 而根目錄 CLAUDE.md 是 stub 時記憶檔名解析成 AGENTS.md；`--docfile` 印解析結果。
部署在使用者機器上的 gate 可能是還沒有 --docfile 的舊版（只用 --commands-only 更新指令的人）：舊版把不認得的參數當成一次 pre-commit 檢查來跑。
設計文件：docs/designs/2026-12-13-agents-md-design.md（S3 一節與它底下的「設計補充」）。專案規則在各層 CLAUDE.md。

你的重點：commands/dd-init.md 整份讀一遍：Phase 0 第 3 步的五條分支與「舊版 gate 的例外」有沒有漏掉的狀態或互相矛盾（symlink、dd.docfile、AGENTS.md 在而 CLAUDE.md 是全文、stub 在而 AGENTS.md 不在）；每個 Phase 用到 <蓋章檔> 的地方前後一致嗎；Phase 5 的 git 指令換檔名後還對嗎；蓋章區塊跳 rev 14 該同批改的五處（根目錄 CLAUDE.md「動到 commands/dd-init.md 的蓋章區塊就必須跳 dd-loop-rev」那條的 ①–⑤）有沒有漏。
重點之外看到的問題照樣報。

交回格式：每條「級別（Critical／Important／Smell）｜檔案與原文｜問題｜具體的失敗情境｜證據」；最後兩節「Not reported」（看過、判斷不是問題的）與「What I ran」（跑過的指令）。
````

## 發現

逐字原文：

````
Critical 0 / Important 3 / Smells 1 — reviewer B, `git diff b227170 HEAD` (80e2305), focus on commands/dd-init.md at HEAD

Important｜commands/dd-init.md:31-32 (Phase 0 第 3 步第 2 條) 與 :364-366（Phase 5）、:410（Phase 6）｜Stub 在而 `AGENTS.md` 不在時只寫了「告知使用者、跳過 Phase 1」，沒有處理 Phase 5 與 Phase 6。第 2 條仍把 `<蓋章檔>` 定成 `AGENTS.md`，Phase 5 又規定每一處 `CLAUDE.md` 都換成 `AGENTS.md CLAUDE.md`。｜失敗情境：根目錄 `CLAUDE.md` 只有 `@AGENTS.md`、`AGENTS.md` 沒有（clone 不完整，或被 `git rm`）。跑 `/dd-init`，Phase 5 的 `git add AGENTS.md CLAUDE.md` 回 128，兩個檔都沒 stage，commit 被略過。Phase 6 照樣印「✅ 初始化完成」和「├── <蓋章檔> — 8 步開發迴圈」，但實際沒蓋章。Phase 3 仍會把 gate 掛上去，之後的 commit 會被 gate 擋（它要求根目錄 `AGENTS.md`），而文件沒叫使用者預期這件事。｜證據：我實跑 `git init` 加一份 stub `CLAUDE.md`，執行 `git add AGENTS.md CLAUDE.md`，輸出「致命錯誤: 路徑規格 “AGENTS.md” 未符合任何檔案」、exit=128、`git status --porcelain` 只有 `?? CLAUDE.md`。檔裡只有「寫檔前」答「不要」會「拿掉路徑、沒檔可 commit 就跳過 Phase 5」（:88），沒有涵蓋這一條。Phase 6 的「只列實際做了的」（:426）也只列「寫檔前」答「不要」跳過的與 Phase 3 使用者選擇不裝的兩種。

Important｜commands/dd-init.md:30（第 1 條）對上 :320-321（Phase 3 第 5 步）與 :412（Phase 6）｜第 1 條只要設了 `dd.docfile` 就一律把 `<蓋章檔>` 定成 `CLAUDE.md`，排在 stub 判斷之前，也沒排除 `dd.docfile` 指向別的檔的情況。這會造成兩種後果。(a) `dd.docfile=AGENTS.md` 加上 `CLAUDE.md`=`@AGENTS.md`：這個組合是舊版 `DD_PIPELINE_ARCHITECTURE.md` 教的用法，而且現行 gate 的 `--docfile` 對它回 `AGENTS.md`，因為 gate 只看 dd.docfile（check-claude-md.sh:59 的註解「自己設 dd.docfile=AGENTS.md 的 repo 不查 stub」）。第 1 條存在就補充模式，用 Edit 把整個 8 步區塊附加進那份 stub。(b) Phase 6 寫「改碼目錄缺記憶檔（<蓋章檔> 那個檔名）」，指的是 `CLAUDE.md`，但 Phase 3 第 5 步要求講 `dd.docfile` 的檔名，gate 實際要求的也是那個檔名（例如 `GEMINI.md`），兩句互相矛盾。｜失敗情境：(a) 的專案跑 `/dd-init`，stub 變成「一行加一整個區塊」。之後 `dd-loop` 步驟 8 照 `--docfile` 只審 `AGENTS.md`，這個區塊不在範圍內，不會被審；使用者若拿掉 `dd.docfile`，gate 的 `left_mode` 檢查（check-claude-md.sh:403-405）會擋，因為根目錄 `CLAUDE.md` 不再是 stub 而 `AGENTS.md` 還在。(b) 的專案，完成訊息把 gate 要的檔名講成 `CLAUDE.md`。｜證據：commands/dd-init.md:30、:321、:412；scripts/check-claude-md.sh:59、:403。CHANGELOG 與設計補充都寫「設了 `dd.docfile` 照舊蓋 `CLAUDE.md`」，所以第 1 條是設計決定，但 (a) 的 stub 組合與 (b) 的訊息矛盾沒被想到。

Important｜commands/dd-init.md:37-41（stub 判法）｜文件要求「用這條指令判，不要用看的」，目的是和 gate 一致，但 BOM 的判定不一致。gate 的 is_stub 以 `LC_ALL=C awk` 判，註解明說開頭帶 UTF-8 BOM 一律不是 stub（check-claude-md.sh:36）。dd-init 的 grep 判法在這台 macOS 上把 BOM 檔判成 stub。｜失敗情境：`CLAUDE.md` 是 BOM 加 `@AGENTS.md`。dd-init 走第 2 條，蓋章寫進 `AGENTS.md`、`CLAUDE.md` 不動；pre-commit 的 gate 判不是 stub、認 `CLAUDE.md`，要求改碼目錄同批更新那份一行檔，蓋章寫在錯的檔。｜證據：我實跑 `printf '\xef\xbb\xbf@AGENTS.md\n'` 餵 :40 的指令，輸出 `bom: stub`（BSD grep、macOS）。GNU grep 沒測，這個判定可能依平台或 locale 而不同。同一支測試的 CRLF、尾端空行都判 stub，和 gate 一致。

Smell（啟發式，非硬性違規）｜commands/dd-init.md:424 + :33｜Phase 6 對「`CLAUDE.md` 全文、非 stub、沒設 `dd.docfile`、非 symlink」一律建議「可以跑 `/dd-agents`」。但 CHANGELOG（agents-md 轉換腳本那條）寫同目錄已有內容不同的 `AGENTS.md` 時整支不改。｜失敗情境：專案有一份給別的工具用的 `AGENTS.md`，加上全文的 `CLAUDE.md`，跑完 `/dd-init` 被建議轉換，轉換腳本整支拒絕。後果只是建議落空，沒有資料風險。｜證據：CHANGELOG.md diff 第 7 行；dd-init.md:424。

蓋章區塊跳 rev 14 的 ①–⑤ 檢查（只讀 diff 與 HEAD 檔，沒跑 CI）
- ① 兩處：`dd-loop-rev: 14` 出現在 dd-init.md:105（現行版判定）與 :157（標記），都改了。
- ② 兩條判定線：dd-init.md:106-107（「比 14 大」「比 14 舊」）與 UPGRADING.md:82（「比 14 舊」）都改了。
- ③ 差異串：dd-init.md:120 新增「rev 13 沒有『根目錄 CLAUDE.md 只有一行…』那一段」。
- ④ CHANGELOG：已寫在 `## 未發布`。
- ⑤ 升級清單 heredoc：scripts/dd-init-upgrade.sh 新增三行（rev 14 標記，以及區塊新增的兩行 163、164 行）。位元組序比對 `根` 在 `段` 前、`那一行` 在 `那是` 前，插入位置符合排序。React 片段沒改。我沒跑 CI 的「每行都在清單裡」，這點未驗。
- 沒有漏。

Not reported（看過、判斷不是問題的）
- 舊版 gate 的例外讓第 4 條（`AGENTS.md` 在、`CLAUDE.md` 不在）建一份新的全文 `CLAUDE.md`，不讀 `AGENTS.md` 的內容。這與改動前的行為相同，且文件有講明（dd-init.md:43-45），不算新缺陷。
- stub 判斷與 symlink 檢查都用 cwd 相對的 `CLAUDE.md`，但 gate 會 `cd` 到 toplevel（check-claude-md.sh:23-24），而 Phase 3 又支援「monorepo 子目錄執行」（:331）。這是整份指令原本就假設 cwd 是專案根，不是這次引入。
- AGENTS.md 是 dangling symlink 時，第 4、5 條的「存在」判斷會誤判成不存在，後面「寫檔前」那節會接住，因為它已規定 `<蓋章檔>` 是 `AGENTS.md` 時也檢查它。
- Phase 5 對 `AGENTS.md CLAUDE.md` 的 pathspec commit，其餘寫法（`if … fi`、`diff --cached --quiet` 的 pathspec 與 commit 一致）換檔名後仍成立；`.dd-upgrade` 與 `.bak` 也都改成 `<蓋章檔>`，沒有殘留寫死的 `CLAUDE.md.dd-upgrade`（git grep 已核）。
- dd-loop SKILL 步驟 8 指令的 `--docfile` 分支：`--docfile` 不合法時 exit 1，`f=$(…) || f=` 讓 `$f` 為空，文件也這樣寫，與 gate 行為一致。
- 其餘 diff（dd-stop.sh 的 `doc_name`、task-planner、全域模板、self-improving-agent、README、UPGRADING）不在重點範圍。我只掃過，沒有看到需要報的問題。
- 需要外部查證、我沒做的：GNU grep 對 BOM 的判定、CI「現行蓋章區塊每一行都在升級清單裡」那一步的實際結果。

What I ran
- Read lessons.md 全文 → 讀完，逐條對照（驗證識別符的 git grep 一條）
- Read s3-diff.txt 的 1-900 行（分段讀）→ 讀完
- `git show HEAD:commands/dd-init.md > scratchpad/ddinit-B.md`，再讀全 439 行 → 完成
- `git grep` 'CLAUDE.md gate'、dd-loop-rev/rev 13/14、CLAUDE.md.dd-upgrade/bak、被改名的 Phase 標題 → 沒有殘留的寫死引用
- `git show HEAD:scripts/check-claude-md.sh | sed -n 1,92p`、`255,275p`、`git show HEAD:scripts/dd-init-upgrade.sh | grep CLAUDE.md` → 讀 gate 的 is_stub 與 `--docfile`、升級腳本的檔名依賴
- `mktemp -d` 拋棄式 repo：`git add AGENTS.md CLAUDE.md`（AGENTS.md 不存在）→ exit=128、只剩 `?? CLAUDE.md`；stub 判法餵 CRLF、BOM、尾端空行 → 三種都印 stub
````

## 處置

- Important 1（stub 在、AGENTS.md 不在時只跳過 Phase 1）：採納。那一條改成告知之後結束、Phase 1–6 都不做。沙盒臂 x1 重跑：停在 Phase 0 第 3 步，`git status --short` 是空的、沒有掛 hook。
- Important 2(a)（`dd.docfile=AGENTS.md` 加上一行檔時會把區塊寫進那一行檔）：採納。順序對調：先看 `CLAUDE.md` 是不是 stub，是就蓋在 `AGENTS.md`。沙盒臂 x2 的結果見 `S3-judge.md`。
- Important 2(b)（Phase 6 把 gate 要的檔名講成蓋章檔）：採納。那一行改成指 Phase 3 第 5 步講的檔名。
- Important 3（判 stub 的指令對 BOM 的判定跟 gate 不同）：採納。換成跟 gate 的 `is_stub` 同一條 awk（整行寫成 `$(0)`，指令檔不能出現錢字號接數字）。七種內容（一般、CRLF、前後空白、BOM、兩行、空檔、中間有空白）在 `/bin/bash` 與 zsh 各跑一次，都跟 gate 的判定相同。`skills/dd-loop/SKILL.md` 新加的那一行用同一條。
- Smell（建議 `/dd-agents` 時沒提已有不同內容的 AGENTS.md 會被拒絕）：採納，那一句補上。
