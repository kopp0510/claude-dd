# S3 審查者 A（opus）

2026-12-13，範圍 `git diff b227170 80e2305`。Workflow 平行派三個 `code-reviewer`，這一份是第 1 個回來的。本機路徑換成 `<repo>`、`<scratchpad>`。

## 派工

Workflow 給它的 prompt 是「先用 Read 讀 `<scratchpad>/s3-rev-A.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者 A。職責：找漏洞、每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。全程唯讀：不改檔、不 commit。

範圍：repo <repo> 的 `git diff b227170 HEAD`（三個 commit：/dd-init、dd-loop、task-planner 與 dd-stop 改認 AGENTS.md）。
材料在 <scratchpad>/s3-diff.txt（共 2009 行）：用 Read 的 offset/limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。
裡面有整段 diff、幾個被改到的檔在 HEAD 的整檔、已經跑過的驗證與預期值。被改到的檔一律讀材料裡那一份或 `git show HEAD:<路徑>`，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀。
材料「④」列的驗證已確認，不要重跑測試、CI、安裝腳本；也不要執行 ./install-dd-pipeline.sh。要實驗就在 $TMPDIR 下自己開的拋棄式目錄做，gate 用 `git show HEAD:scripts/check-claude-md.sh` 抽出來的副本。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判。
只用手上的資料判斷，需要外部查證的列出來交回。

背景（事實）：「stub」= 去掉空白行後只有一行 @AGENTS.md 的 CLAUDE.md。gate（scripts/check-claude-md.sh，這段沒改它）沒設 dd.docfile 而根目錄 CLAUDE.md 是 stub 時記憶檔名解析成 AGENTS.md；`--docfile` 印解析結果。
部署在使用者機器上的 gate 可能是還沒有 --docfile 的舊版（只用 --commands-only 更新指令的人）：舊版把不認得的參數當成一次 pre-commit 檢查來跑。
設計文件：docs/designs/2026-12-13-agents-md-design.md（S3 一節與它底下的「設計補充」）。專案規則在各層 CLAUDE.md。

你的重點：測試與被測程式：scripts/dd-stop.sh 的 doc_name 與 tests/test-dd-stop.sh 的 O 節（每則斷言成立時證明了什麼、有沒有恆真的、舊 gate 用改參數名的副本代表合不合理）；skills/dd-loop/SKILL.md 步驟 8 那段 bash（各種失敗路徑：--docfile exit 非 0、gate 不在、舊 gate、有進度表時換 base 的寫法還套不套得上）；scripts/dd-init-upgrade.sh 的清單新增行。
重點之外看到的問題照樣報。

交回格式：每條「級別（Critical／Important／Smell）｜檔案與原文｜問題｜具體的失敗情境｜證據」；最後兩節「Not reported」（看過、判斷不是問題的）與「What I ran」（跑過的指令）。
````

## 發現

逐字原文：

````
審查者 A：Critical 0／Important 2／Smell 2。範圍是 `git diff b227170 HEAD`（HEAD=80e2305）。

**Important｜skills/dd-loop/SKILL.md 步驟 8 的 bash 第 2 行與第 1430 行**
- 原文（程式）：`if grep -q -- '--docfile' "$g" 2>/dev/null; then f=$("$g" --docfile) || f=; else ...`
- 原文（說明）：「`--docfile` exit 非 0（`dd.docfile` 設了不合法的值）時 `$f` 是空的，整段不印東西、exit 非 0：照 gate 印的先修好再重跑。」
- 問題：gate 的錯誤訊息印在 stdout。gate 第 72 行是 `echo "❌ check-claude-md.sh：git config dd.docfile 必須是單純檔名…"`，接著 `exit 1`；第 314 行的註解也寫明「那句錯誤印在 stdout」。這句被 `$(...)` 吃進 `$f`，接著又被 `|| f=` 清成空的，所以畫面上什麼都沒有，說明裡的「照 gate 印的」不存在。
- 失敗情境：專案設了 `dd.docfile=a/b`，步驟 8 跑這段，得到「無輸出、exit 1」。照第 1453 行，exit 非 0 是「範圍沒算出來」，要把 `base=` 換成取到的起點重跑，但重跑一樣空，因為卡在 `[ -n "$f" ]`。主對話看不到真正的原因，最後去問使用者段落起點，問錯了問題。同一份檔第 1320 行說「dd.docfile 不合法…照它印的先修好」，這條路徑在新寫法下也走不到了。
- 證據：拋棄式 repo，gate 取自 `git show HEAD:scripts/check-claude-md.sh`，設 `dd.docfile 'a/b'` 後照 SKILL 原文跑，輸出是 `exit=1 f=[]`，沒有任何訊息；直接跑 `gate --docfile` 才在 stdout 印出「❌ … 目前是「a/b」」，exit=1。
- 修法：改成 `f=$("$g" --docfile) || { printf '%s\n' "$f"; f=; }`，或改寫那一句說明。

**Important｜skills/dd-loop/SKILL.md 第 1431 行的 ⚠️ 只寫在文字裡**
- 原文：「⚠️ **算出來是 `CLAUDE.md`、而根目錄 `CLAUDE.md` 只有一行 `@AGENTS.md` 時不要往下做**」
- 問題：舊 gate 配上已轉換專案時，bash 本身不擋。`$f` 會是 `CLAUDE.md`，管線最後一段是 `sort -u`，所以 exit 0。那幾份 stub 在段落裡不會變動，範圍因此是空的。這個結果和第 1453 行的「範圍算出來是空的才跳過這一步」，以及全域模板 §3.9 步驟 8 的寫法完全一樣。要擋下來，得靠主對話自己記得去看 `$f`，但 `$f` 預設不印（第 1443 行要另外加 `echo "docfile=$f"` 才看得到），還要自己判斷根目錄 CLAUDE.md 是不是 stub，SKILL 沒給判斷指令。
- 失敗情境：用 `--commands-only` 更新的人，手上是新 SKILL 加舊 gate。已轉換的專案跑步驟 8 時印不出任何東西、exit 0，步驟 8 被當成「範圍空」靜靜跳過，本段改過的 AGENTS.md 沒有人審。步驟 7 引用的是同一個 ⚠️，也一樣。這正是 lessons.md「0 紅／無輸出的第一個嫌疑人是實驗本身」那一類的情況。專案 CLAUDE.md 也寫「要模型照做的檢查，能寫成腳本就寫成腳本」。
- 證據：材料 ④ 第 2001 行寫 v1.6.22 的 gate「不印路徑、docfile=CLAUDE.md」，這就是空範圍。程式碼是 SKILL 第 1421–1425 行，exit code 取自最後的 `sort -u`。
- 修法：在 bash 裡加一行，例如 `[ "$f" = CLAUDE.md ] && [ -f CLAUDE.md ] && [ "$(grep -c '[^[:space:]]' CLAUDE.md)" = 1 ] && grep -qxE '[[:space:]]*@AGENTS\.md[[:space:]]*' CLAUDE.md && { echo '已轉換的專案配舊版 gate：先更新'; false; } ||`，或讓整段一律印出 `docfile=$f`。

**Smell｜tests/test-dd-stop.sh 第 1971 行用 sed 改參數名的 gate 代表舊 gate**
- 原文：`sed 's/--docfile/--xdocfile/g' "$GATE" > "$WORK/nodocbin/check-claude-md.sh"`
- 問題：這份副本仍然會自動偵測 AGENTS.md，真正的舊 gate 不會。在「不查就呼叫 `--docfile`」這個變異下：
  - 用這份副本：stdout 是「AGENTS.md gate 暫停中…」，`said "恢復後要補 CLAUDE.md"` 變紅。
  - 用真的 v1.6.22 gate：它第 305 行印的是 `${DOC_FILE} gate 暫停中…`，`DOC_FILE` 是 CLAUDE.md，`doc_name` 會吐出「恢復後要補 CLAUDE.md gate 暫停中…」，那則 `said` 用子字串比對照樣綠。
- 也就是說，那則 `said` 的鑑別力來自副本跟真舊 gate 不一樣的那個地方。目前真正擋得住的是 `ck "… on 沒有讓 gate 記下起點" absent "$OBASE"`。這一則在真舊 gate 上也成立：v1.6.22 暫停中的 pre-commit 路徑，沒有起點檔時會寫起點，HEAD 版第 349–352 行也是這個邏輯。
- 失敗情境：之後有人把副本換成「更像」的真舊 gate，或刪掉 OBASE 那則，這條測試就失去鑑別力，而且不會有任何訊號。
- 證據：上面兩行 gate 原文，以及 `git show v1.6.22:scripts/check-claude-md.sh | grep -n 'gate 暫停中'` 得到第 305 行。

**Smell｜O 節沒有測「舊 gate + 設了 dd.docfile」這一格**
- 原文：`doc_name` 的 else 分支 `f=$(git config --local --get dd.docfile 2>/dev/null) || f=""`
- 問題：o2 只測舊 gate 沒設 `dd.docfile`、該印 CLAUDE.md 的情況。如果 else 分支被改成固定印 CLAUDE.md，O 節全綠。另外 o1「設了 dd.docfile：off」那一行之後沒有 `said`，不過 `off` 用的是同一個函式，`on` 那則已經涵蓋到。
- 失敗情境：else 分支回歸時，只用 `--commands-only` 更新、又設了 `dd.docfile` 的人會看到錯的檔名。這只影響訊息，不影響旗標。
- 證據：tests/test-dd-stop.sh 第 1964–1980 行。o2 沒有 `git config dd.docfile`。

**Not reported**（看過，判斷不是問題）
- `doc_name` 在 `on` 裡是設旗標之後才呼叫，但 gate 的 `--docfile` 分支在第 261 行的 `case`，前面的頂層程式只定義函式、不寫任何狀態，所以暫停中呼叫也不會記起點。
- `grep -q -- --docfile` 拿來判斷新舊 gate 是可靠的：`git log -S'--docfile' -- scripts/check-claude-md.sh` 只有 52a666b 一個 commit 引入這個字串，在那之前的 gate 檔裡都沒有。
- SKILL 步驟 8 在 gate 不存在時，`grep` 失敗、走 else 分支，接著 `--segment-base` 失敗、exit 非 0，跟改之前一樣。有進度表時把 `base=$("$g" --segment-base)` 換成 `base=<值>`，在新寫法下仍套得上，因為前面多的 `[ -n "$f" ] &&` 不影響替換。
- zsh 下的 `g=~/...` 會展開，材料 ④ 寫 zsh 與 bash 結果相同，這一點我沒重跑。
- `scripts/dd-init-upgrade.sh` 新增的三行（rev 14 標記，以及蓋章區塊新段落的兩行）正好對應 dd-init.md 新增的 248、249 行與標記行，插入位置照位元組排序也正確。CI「每一行都在清單裡」已經綠。
- dd-init 用來判 stub 的指令（`grep -c` 加 `grep -qxE`）跟 gate 的 `is_stub` 結果一致：CRLF 判成 stub，開頭帶 BOM 判成不是，只有空白的行不算。
- `doc_name` 遇到 `dd.docfile` 不合法時會靜靜印 CLAUDE.md，但只影響訊息，`off` 的欠帳檢查本身會印出 gate 的錯誤。
- 用 `--start-segment` 這類參數的部分與 O、N 節的順序沒問題。

**What I ran**
- `git log -S'--docfile' -- scripts/check-claude-md.sh` → 只有 52a666b
- `git show HEAD:scripts/check-claude-md.sh`，看了第 1–112、255–268、338–360 行 → 確認錯誤訊息印在 stdout、`--docfile` 分支沒有副作用、暫停中會寫起點
- `git show v1.6.22:scripts/check-claude-md.sh | grep -n 'gate 暫停中'` → 第 305 行，`${DOC_FILE}` 是 CLAUDE.md
- `git show HEAD:tests/test-dd-stop.sh` 的第 1–80 行 → 看了 `newrepo`、`said`、`run` 這幾個 helper
- 在拋棄式 repo 裡，用 HEAD 的 gate、設 `dd.docfile=a/b`，照 SKILL 步驟 8 原文跑 → `exit=1 f=[]`，沒有訊息；直接跑 `gate --docfile` → 印出 ❌，exit=1（暫存目錄已刪）

材料 ④ 列的測試、shellcheck、CI 與變異都已確認，沒有重跑。需要外部查證的項目：沒有。
````

## 處置

- Important 1（`--docfile` 失敗時 gate 的錯誤被吃掉）：採納。那一行改成失敗時把 gate 印的那句轉印到 stderr，說明文字跟著改。拋棄式 repo 設 `dd.docfile=a/b` 重跑：印出 gate 那句、`docfile=` 是空的。
- Important 2（已轉換的專案配舊版 gate 時範圍是空的、exit 0）：採納。指令多一行自己判（沒設 `dd.docfile`、算出來是 CLAUDE.md、根目錄 CLAUDE.md 只有一行 `@AGENTS.md`），印一句到 stderr 並讓整段 exit 非 0。v1.6.22 的 gate 配已轉換的沙盒 repo 重跑：印「已經轉換的專案配舊版 gate…」、不列路徑；從子目錄跑也一樣。
- Smell 1（改參數名的 gate 副本不等於真的舊版）：採納成說明。`tests/CLAUDE.md` 寫明哪一則在真的舊版上也有牙、哪一則沒有；測試沒換成真的舊版（要從 git 歷史抽檔）。
- Smell 2（沒測「舊 gate、設了 dd.docfile」）：採納。O 節加兩則；變異「else 那一支不讀 dd.docfile」紅在 `said "恢復後要補 GEMINI.md"`。
