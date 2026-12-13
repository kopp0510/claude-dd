# 專案記憶檔改成 AGENTS.md（內容）＋一行 CLAUDE.md

名詞：「stub」= 內容去掉空白行後只有一行 `@AGENTS.md` 的 `CLAUDE.md`。「AGENTS 模式」= 專案的記憶檔名解析結果是 `AGENTS.md`。

## 進度表

| ID | 段落 | 狀態 | 依賴 | 驗收（步驟 5 要看到什麼） | commits |
|---|---|---|---|---|---|
| S1 | gate 自動偵測檔名、AGENTS 模式查 stub | DONE | — | `bash tests/test-gate.sh` exit 0；拋棄式 repo：沒轉換的照舊認 CLAUDE.md、根目錄是 stub 的認 AGENTS.md、缺 stub 的 commit 被擋 | ea9464a..66d7805 |
| S2 | 轉換腳本與 `/dd-agents` 指令 | DONE | S1 | `bash tests/test-dd-agents.sh` exit 0；拋棄式 repo 跑 `--apply` 後每份 CLAUDE.md 變 stub、內容在 AGENTS.md、重跑無變化；`tests/test-install.sh` exit 0 | `2fbfc2a..cc7a2f0` |
| S3 | 會讀寫記憶檔的元件改認解析結果（dd-init、dd-loop、task-planner、dd-stop、全域模板措辭） | DONE | S1、S2 | 拋棄式 repo 由沙盒 agent 照 repo 的 `commands/dd-init.md` 文字實跑：新專案建出 AGENTS.md＋stub、蓋章在 AGENTS.md；步驟 8 範圍指令在 AGENTS 模式列出 AGENTS.md；五支測試（含 `test-dd-agents.sh`）exit 0 | `b227170..dda1062` |
| S3.5 | plan-review、design-brainstorm 讀規則的句子點名 AGENTS.md | DONE | S3 | 已轉換的拋棄式 repo：照新字派的 haiku 審查者 3 發都指出只寫在巢狀 `AGENTS.md` 的同步規則（判定先寫死在 `docs/measurements/2026-12-14-plan-review-agents-md.md`）；`review.workflow.js` 語法檢查過 | `acff637..9c80f46` |
| S4 | claude-dd 自己轉換，同步 CI、大小上限、README、架構文件 | DONE | S1、S2、S3 | 要轉的 31 份都是 stub、內容在 AGENTS.md，`templates/global/CLAUDE.md` 沒變；本機逐 step 跑 ci.yml lint job `fail=0`；五支測試（含 `test-dd-agents.sh`）exit 0；使用者部署後全新 `claude -p` 貼得出子目錄 AGENTS.md 才有的一行 | `c6dd152..4807f73` |

- 狀態只有 `TODO`、`IN_PROGRESS`、`BLOCKED`、`DONE`；同一時間最多一段 `IN_PROGRESS`
- 下一段：由上往下第一個 `TODO`，而且它依賴的段落都已 `DONE`。有段落 `BLOCKED` 時先停下來問使用者，不自己跳去做別段
- 開工：`~/.claude/scripts/check-claude-md.sh --start-segment` 記起點；這段標 `IN_PROGRESS`，commits 欄先填 `<起點>..`（短 SHA；起點是空樹時填它印出的完整 SHA；回頭做 `BLOCKED` 過的段落時，欄裡原本的起點保留不改）；該段有「開工前提」就先查完，結果寫進「段落與小任務」該段底下。這些改動跟第一個小任務的 commit 一起送
- 每個小任務：照「段落與小任務」列的做，實作、驗證、commit，commit 訊息第一行結尾帶編號（例如 `（S2-1）`）。可用 `SKIP_DOC_CHECK=1` 先跳過 CLAUDE.md 檢查，gate 會記帳。測試照文件裡的測試清單加；想加清單以外的測試，先問使用者
- 小任務 commit 了不等於段落完成。小任務全部 commit 完，而且 SKIP 欠下的 CLAUDE.md 都補上了，才對整段跑步驟 3–8，範圍從表上這段的起點算。最後一個小任務用正常 commit；補 SKIP 改過的目錄的 CLAUDE.md 時，用 `git diff <起點> -- <目錄>` 看整段改了什麼，不要只看這次 staged 的（gate 只查 CLAUDE.md 有沒有一起送，不查寫了什麼）。步驟 6、7、8 的 commit 訊息第一行結尾帶段落編號（例如 `（S2）`）
- 標 `DONE`：步驟 3–8 全部跑完才標；commits 欄補上終點（標 `DONE` 之前最後一個 commit 的短 SHA，所以標 `DONE` 的 commit 自己不在範圍內），跟步驟 7、8 的 commit 一起送，7、8 都沒改檔就單獨開一個 docs commit。標到表上每段都 `DONE` 的那個 commit，刪掉根目錄 CLAUDE.md 的指路那段
- 接手：`IN_PROGRESS` 那段就是目前這段。拿「段落與小任務」的清單對 `git log --oneline <表上這段的起點>..HEAD` 裡結尾帶 `（S2-` 的 commit（不加範圍會對到別份文件的同編號 commit）。
  **前綴是「這一段自己的 ID 加一個 `-`」**，不是固定字串：插隊進來的 `S2.5` 要找的是 `（S2.5-`，
  拿 `（S2-` 去比對不到它，拿 `（S2` 又會把 S2.5 的 commit 誤算成 S2 的，還沒 commit 的小任務先做完。小任務都做完了，再看同一範圍裡有沒有帶 `（S2）` 的 commit：有，代表步驟 6 之後的步驟做到一半；沒有就從步驟 3 開始
- `BLOCKED` 用在這段要先停：外部卡住（等使用者決定、環境壞了），或使用者要先做別的事（別段、臨時修 bug）。狀態格寫 `BLOCKED` 和原因，外部卡住時停下來問使用者。先停之前，用正常 commit 補完這段 SKIP 欠下的 CLAUDE.md（不然 `--start-segment` 會拒絕）；專案有 `docs/reviews/` 目錄時，先停還要 commit 一份申報檔 `S<段落>-BLOCKED.md`（跟進度表標 `BLOCKED` 的改動、補的 CLAUDE.md 放同一個 commit）—— 這段還沒有 review 報告，少了它 `--start-segment` 一樣會拒絕。申報檔寫明停在哪個小任務、為什麼停、先停之前已經 commit 的範圍；放的位置照專案 `docs/reviews/CLAUDE.md` 的規定，專案有好幾張進度表時放這張表自己的子目錄、不要放進別張表的，寫之前先 `ls`（要的是新增的檔，蓋掉或改既有的不算）；同一段第二次先停另建 `S<段落>-BLOCKED-2.md`。回頭做這段時，範圍一樣從表上這段的起點算，步驟 4 照跑、報告照落地（`-BLOCKED.md` 只是申報，不算報告）。依賴還沒完成的段落維持 `TODO`
- 做到一半冒出新工作：先問使用者，同意才加一列 `TODO` 排進該在的位置；ID 不重編，插在中間用 `S2.5`。
  **同一批要在「段落與小任務」補上這一段的小任務**（名稱、要動的檔案、驗證方式、commit 訊息）——
  只加表上那一列的話，接手的 session 照上面「接手」那條去對 commit，清單本來就是空的，
  它會判定「小任務都做完了」而直接跳到步驟 3，整段程式碼從頭到尾沒人寫。
  沒有小任務條目的段落不得標 `IN_PROGRESS`
- 每列一行，細節寫進 commit 訊息

## 來源

使用者 2026-12-13 的要求：把記憶檔改成 AGENTS.md，「因為鎖死 CLAUDE.md 是之前的問題」；「所有的專案都是透過 claude-dd 去建立初始的，claude-dd 做好完善規劃，也會需要做一個 command 來給其他專案做 CLAUDE.md 轉 AGENTS.md 的功能」。

使用者用 AskUserQuestion 選的（2026-12-13）：

- 轉換後留「AGENTS.md＋一行 CLAUDE.md」，不改使用者層設定（另一個選項是只留 AGENTS.md、由安裝腳本把 `instructionFiles` 設成 `claude-md-and-agents-md`）。
- 預設檔名「自動偵測」：沒轉換的專案照舊，一個一個轉。
- claude-dd 自己轉換時，`docs/measurements/` 底下 17 個實驗子目錄「全部都轉」（建議答案是不轉）。
- 測試清單「照這份清單加」。

查到的事實：

- 載入實測（2026-12-13，Claude Code 2.1.346，haiku，n=2，全新 `claude -p`，cwd 是 repo 內的拋棄式子目錄）：根目錄與子目錄的 stub 都把同目錄 AGENTS.md 帶進 context（各 2/2）；子目錄只有 AGENTS.md、沒有 CLAUDE.md 時沒載入（0/2）；直接寫內容的子目錄 CLAUDE.md 對照臂有載入（2/2）。S1-1 寫成紀錄。
- 官方文件 `https://code.claude.com/docs/en/memory.md`（2026-12-13 由 subagent 取回）：預設 `claude-md-or-agents-md`，工作目錄或上層有 CLAUDE.md、CLAUDE.local.md 時只讀 CLAUDE.md；`~/.claude/CLAUDE.md` 不算在內、照常載入；使用者層只列 `~/.claude/CLAUDE.md`；不讀 `AGENTS.local.md`；文件自己的共用做法是 CLAUDE.md 寫 `@AGENTS.md`。

## 假設

- A1 指令名 `/dd-agents`、腳本名 `dd-agents-md.sh`（我定的）。
- A2 轉換不自動改寫檔內「CLAUDE.md」字樣（可能指全域檔或工具行為，機械取代會改錯）。
- A3 自動偵測只認根目錄；monorepo 子專案各自有根的情況不處理。
- A4 既有專案不會被自動轉換；使用者逐專案跑 `/dd-agents`。
- A5 全域模板的檔名與 §編號不動；模板裡講專案記憶檔的句子只補指路，不全面改寫。
- A6 這份草稿經 plan-review 三輪：第 1 輪不通過（2 條重大：轉換範圍會吃掉凍結紀錄與全域模板、`/dd-init` Phase 5 的 commit 寫死檔名），第 2、3 輪通過。審查者數 5、5、4。第 3 輪採納的 8 條小事已改進下面的段落，改完沒有再送審。
- A7 駁回的批評（各輪）：S1 沒測 `--docfile` 讀工作目錄（T-G1、G2、G4 已涵蓋）；S3 的分類表還沒產出（排在開工前提）；凍結子目錄日後改程式碼會被要求轉換（D2(b) 有意的行為）；`git ls-files` 沒寫 `-z`（T-A9 會逼出來）；D2(a) 與既有檢查不一致（是加在既有檢查上面）；S3-3 沒點名各 skill（開工前提的 grep 涵蓋整個 skills 目錄）。

## 設計（每段都依這幾條）

D1 檔名解析只有一個來源：`scripts/check-claude-md.sh` 內一個函式，並新增子指令 `--docfile` 印出解析結果。順序：①`git config --local dd.docfile` 有值就用它（既有行為，原有的字元與副檔名檢查照舊）②根目錄 `CLAUDE.md` 是 stub → `AGENTS.md`（不看 AGENTS.md 在不在；不在是 D2 要擋的錯）③其他 → `CLAUDE.md`。判定訊號是「根目錄 CLAUDE.md 是 stub」，不是「有 AGENTS.md」：本來就放一份 AGENTS.md 給別的工具、CLAUDE.md 是全文的專案不會被誤判。讀哪一邊：不帶參數的呼叫（pre-commit 檢查；`dd-stop off` 列欠帳也是不帶參數跑 gate）一律只讀 index 的根目錄 CLAUDE.md（`git show :CLAUDE.md`；index 沒有這個檔就是 ③）；`--docfile`、`--start-segment`、`--segment-base` 這些子指令只讀工作目錄的。
D2 AGENTS 模式（只限 D1 ② 解析出來的；使用者自己設 `dd.docfile=AGENTS.md` 的不查，維持既有行為）gate 多查兩件事，任何一件不過就擋並印怎麼修：(0) index 裡要有根目錄 `AGENTS.md`（stub 已 staged、AGENTS.md 還沒追蹤的 commit 要擋）(a) 這次要求記憶檔的每個目錄，index 裡要有同目錄的 stub（沒有 stub 時 Claude Code 讀不到那份 AGENTS.md，見事實 F2）(b) 這次 staged 的 `CLAUDE.md`，同目錄在 index 裡有 `AGENTS.md` 時，不可以有 stub 以外的內容（有人把內容寫進 stub）；同目錄沒有 AGENTS.md 的全文 CLAUDE.md 是「還沒轉換的目錄」（例如轉換時排除的凍結實驗目錄），照舊放行，但那個目錄一旦有程式碼變更就照 (a) 要求 AGENTS.md＋stub。stub 的判定讀 index 的內容；index 裡的 CLAUDE.md 是 symlink（mode 120000）不算 stub。擋下時印的修法寫明「內容寫進 AGENTS.md、同目錄建一行 `@AGENTS.md` 的 CLAUDE.md」。
D3 全域那份維持 `~/.claude/CLAUDE.md`；`templates/global/CLAUDE.md` 不改檔名（事實 F4）。`CLAUDE.local.md`、`dd-stop` 的聲明位置不動（事實 F5）。
D2 補充（2026-12-13，S1 步驟 4 審查後加的，沒有再送 plan-review；報告在 `docs/reviews/2026-12-13-agents-md/`）：(a)(b) 併成「這次 commit 碰到的每一份 CLAUDE.md、AGENTS.md（含刪除與換成 symlink），同目錄的 AGENTS.md 在 index 時，同目錄的 CLAUDE.md 要是 stub」，所以只有文件的目錄新增 AGENTS.md 也要有 stub、只刪 stub 的 commit 也擋；另加一項：HEAD 的根目錄 CLAUDE.md 是 stub、這次不是了、而根目錄 AGENTS.md 還在 → 擋（取消轉換要同一個 commit 刪掉根目錄 AGENTS.md）。S2 的轉換腳本照舊不受影響（它把 CLAUDE.md 改寫成 stub、不刪）；之後做「轉回去」的功能時要照這條一起刪根目錄 AGENTS.md。

D4 不批次取代 repo 裡約 790 行「CLAUDE.md」字樣。分兩類：行為上寫死檔名的（S1–S3 逐處改成用解析結果）；散文裡講「專案記憶檔」的（S3、S4 改成「記憶檔（AGENTS.md，沒轉換的專案是 CLAUDE.md）」這類說法，只改部署內容與 README、架構文件、UPGRADING）。已發布的 CHANGELOG 區塊、`docs/reviews/` 的歷史報告、`docs/measurements/` 既有紀錄的內文、`docs/designs/` 既有設計文件不改字（它們寫的是當時的事實）；`docs/measurements/` 各子目錄的記憶檔本身照使用者決定在 S4 改名，內容不變。
D5 沒轉換的專案、已設 `dd.docfile` 的專案，部署新版後 gate 與迴圈行為不變；由 `tests/test-gate.sh` 既有情境（不改斷言）加新情境守。「不改斷言」只管 `check-claude-md.sh` 的既有情境；⑯ 測的是本 repo 自用的大小上限腳本，S4-1 改它的檔名時 fixture 與比對字串跟著改，不算放寬。
D6 `commands/*.md` 與 skill 文字不可只靠新腳本行為（`--commands-only` 更新的人手上是舊腳本）：凡是指令或 skill 文字要取檔名，寫成「跑 `~/.claude/scripts/check-claude-md.sh --docfile`；它不認得這個參數（沒印出單純檔名或 exit 非 0）就照舊的讀法：`git config --local --get dd.docfile`，沒設是 `CLAUDE.md`」。呼叫前先 `grep -q -- '--docfile' ~/.claude/scripts/check-claude-md.sh`，沒有這個字就直接走舊讀法、不呼叫：舊版 gate 不認得的參數會落進一般的 pre-commit 路徑，暫停中或設了 `SKIP_DOC_CHECK=1` 時會順手記下段落起點（已讀 `git show v1.6.22:scripts/check-claude-md.sh`，裁決者查證）。

## 段落與小任務

### S1 gate 自動偵測檔名、AGENTS 模式查 stub
開工前提：動手前 Read `~/.claude/skills/dd-loop/lessons.md`（擋誤用的機制、鑑別力測試）與 `writing.md`；讀 `scripts/CLAUDE.md` 整份與 `scripts/check-claude-md.sh` 整份。
- S1-1 把實測寫成紀錄：新增 `docs/measurements/2026-12-13-agents-md-stub.md`（做法、prompt、兩發結果、限制：haiku、n=2、2.1.346）。驗證：純文件，核對數字與 scratchpad 的輸出一致。commit `docs: 一行 CLAUDE.md 帶入 AGENTS.md 的載入實測（S1-1）`
- S1-2 gate 加檔名解析（D1）與 `--docfile`：改 `scripts/check-claude-md.sh`、`tests/test-gate.sh`（新情境見測試清單 T-G1–G4）、`scripts/CLAUDE.md`、`tests/CLAUDE.md`。驗證：先寫測試確認在舊 gate 上紅（紅在斷言，不是找不到參數以外的原因——`--docfile` 舊版不認得的那格，先放回錯值的空殼），再實作轉綠；`bash tests/test-gate.sh`、`shellcheck -S warning`、`/bin/bash`（3.2）跑一次。commit `feat: gate 的記憶檔名自動偵測與 --docfile（S1-2）`
- S1-3 AGENTS 模式查 stub（D2）：同上四個檔，測試 T-G5–G8。驗證同上，另做一次變異（把 stub 判定改壞一行，確認新情境會紅）。commit `feat: AGENTS 模式下 gate 檢查同目錄的一行 CLAUDE.md（S1-3）`
- 同批文件（放 S1-3）：`CHANGELOG.md` 未發布、`DD_PIPELINE_ARCHITECTURE.md`「核心工作法」講 gate 的兩段與「記憶檔名可設」那段、兩份 README 的 `dd.docfile` 那條。
- 步驟 5：在 scratchpad 的拋棄式 repo 掛 repo 這份 gate，實際 commit 三種專案（沒轉換、已轉換、轉換後缺 stub），印出 gate 輸出與 exit code。
- 注意：S1 做完到 S4 之前不跑安裝（根目錄 CLAUDE.md「gate 還沒驗證完別跑安裝」）；本 repo 的 hook 跑 repo 這份 gate，本 repo 還沒轉換，行為照舊。

### S2 轉換腳本與 `/dd-agents` 指令
- S2-1 新腳本 `scripts/dd-agents-md.sh`：`--plan`（只列、不改檔）與 `--apply`。對象：repo 內每一份檔名剛好是 `CLAUDE.md` 的一般檔（tracked 與未追蹤、未被 ignore 的），扣掉 `--exclude <路徑前綴>`（可重複）排除的；`--plan` 把要轉的、被排除的、已是 stub 的分開列。另外納入「有 AGENTS.md、沒有 CLAUDE.md」的目錄（補建 stub；上次 `--apply` 中斷留下的就是這種，重跑能接著做完），`--plan` 另列一組。逐份：`git mv CLAUDE.md AGENTS.md`（未追蹤的用 `mv`）→ 建 stub → `git add` 兩者；不 commit（由指令在使用者看過清單後 commit）。不動的與要停的：`CLAUDE.local.md` 不動；已是 stub 的跳過（冪等）；沒被排除的 `CLAUDE.md` 裡只要有一份是 symlink 就整支不改任何檔、列出來、exit 非 0（要使用者自己處理或用 `--exclude` 排除；gate 對 symlink 的判法見 D2）；同目錄已有 `AGENTS.md`：內容相同就只建 stub，不同就整支不改任何檔、列出衝突、exit 非 0；工作區有未 commit 的改動時 `--apply` 拒絕；設了 `dd.docfile` 時拒絕並說明要先 `--unset`；不在 git repo 內拒絕；同目錄的 gate（`check-claude-md.sh`）不存在或不可執行時 `--apply` 拒絕（查不了欠帳就不轉，不照 `dd-stop off` 那樣印一句就繼續）；設了 `dd.stopped`（迴圈暫停中）時拒絕、請使用者先 `/dd-stop off`（暫停中呼叫 gate 會 exit 0 而且可能寫入起點檔）；段落進行中而且有 SKIP 欠下還沒補的記憶檔時拒絕：檢查順序是先確認工作區乾淨、再不帶參數跑 gate，以 exit code 判（工作區乾淨時非 0 就是有欠帳）（轉換的 rename commit 會被 gate 當成「記憶檔更新過」而把欠帳銷掉，`scripts/check-claude-md.sh` 的 owed 計算只看 commit 裡有沒有出現記憶檔）—— S2 開工前提：讀 gate 與 `scripts/dd-stop.sh` 的 off（它會列欠帳清單）找唯讀列欠帳的入口，沿用；找不到就在 gate 加一個只列不改的子指令，放進 S2-1。每改一處就落地，中途失敗印出已改到哪。檔內「CLAUDE.md」字樣不自動改寫，`--plan` 只印各檔提到幾次，交給人決定。
  同批：`install-dd-pipeline.sh` 的 `DD_SCRIPTS`、`.github/workflows/ci.yml` ShellCheck 清單與兩個 job 的測試 step（新測試檔）、`DD_PIPELINE_ARCHITECTURE.md` 的 shellcheck 腳本數與 CI 防線表、`scripts/CLAUDE.md`、`tests/CLAUDE.md`、根目錄 CLAUDE.md「目錄結構」`tests/` 那行。新測試檔 `tests/test-dd-agents.sh`（T-A1–A12）。驗證：測試先紅後綠、shellcheck、bash 3.2。commit `feat: CLAUDE.md 轉 AGENTS.md 的轉換腳本（S2-1）`
- S2-2 新指令 `commands/dd-agents.md`：先跑 `--plan` 給使用者看清單 → 問要不要轉 → `--apply` → 跑 `check-claude-md.sh --docfile` 確認印 `AGENTS.md`（這裡不加 D6 的 grep 保護：轉換腳本與 gate 由 `create_scripts` 一起部署，腳本不存在時前一步就停了）→ commit（訊息 `chore: 記憶檔改成 AGENTS.md`，不 push）→ 完成訊息提醒：開著的對話要重開、檔內提到 CLAUDE.md 的字樣要自己看。腳本不存在或 exit 非 0 就停下回報（新開的腳本，照根目錄 CLAUDE.md「新增 Command 步驟」那條）。同批：`DD_COMMANDS`、根目錄 CLAUDE.md「目錄結構」的 dd 指令數、兩份 README「指令一覽」、`show_help`／`show_completion` 列指令的地方、`tests/test-install.sh` 對指令清單的斷言、CHANGELOG。內文不出現 `$<數字>`。驗證：`tests/test-install.sh`、本機逐 step 跑 ci.yml lint job；照「新增 Skill 步驟 3」派 general-purpose subagent 在 scratchpad 拋棄式 repo 照指令文字實跑一次（有 CLAUDE.md 三層的 repo、已有不同內容 AGENTS.md 的 repo 各一），結果用指令核對。commit `feat: /dd-agents 指令（S2-2）`
- 步驟 5：拋棄式 repo 掛 S1 的 gate，跑 `--apply` 後改一個程式檔＋同目錄 AGENTS.md，commit 要過；只改程式檔要被擋。

### S3 會讀寫記憶檔的元件改認解析結果
開工前提：逐一 Read 本體再改，不靠名稱推：`commands/dd-init.md`、`scripts/dd-init-upgrade.sh`、`skills/dd-loop/SKILL.md`、`skills/dd-loop/step8.workflow.js`、`skills/dd-loop/CLAUDE.md`、`skills/task-planner/SKILL.md`、`scripts/dd-stop.sh`、`commands/dd-stop.md`、官方 `claude-md-management` 的 `revise-claude-md.md` 與 `claude-md-improver/SKILL.md`（唯讀，確認它們往哪個檔寫）。`git grep -n 'CLAUDE\.md' -- commands skills scripts templates agents output-styles rules` 逐筆分類「行為／散文／不改」，清單寫進設計文件 S3 底下。
- S3-1 `/dd-init`：新專案（沒有 CLAUDE.md 也沒有 AGENTS.md）建 `AGENTS.md`＋stub、蓋章蓋在 AGENTS.md；根目錄已是 stub 的專案蓋章與 `dd-loop-rev` 判定都對 AGENTS.md 做，「用升級腳本升級」那一節每一處寫死的檔名（`--plan CLAUDE.md`、`git status --porcelain -- CLAUDE.md`、`CLAUDE.md.dd-upgrade` 的 `cp`／`mv`）都改用解析結果，`scripts/dd-init-upgrade.sh` 若有寫死檔名的行為一起改；有全文 CLAUDE.md 的既有專案行為不變，完成訊息加一句可用 `/dd-agents` 轉換；Phase 4 巢狀檢查與 Phase 3 gate 訊息的檔名用 D6 的取法；Phase 4「逐步補 CLAUDE.md」的提示在 AGENTS 模式改成「補 AGENTS.md＋同目錄一行 stub」。Phase 5 的 commit 區塊每一行寫死 `CLAUDE.md` 的 pathspec（`git add` 一行、有 `.gitignore` 與沒有的兩個分支各兩行，共五行；實作時以 `grep -n 'CLAUDE.md'` 在 Phase 5 逐筆看，不照這裡的數字）在 AGENTS 模式都同時帶 `AGENTS.md` 與 `CLAUDE.md`，不是把檔名換掉。蓋章區塊只要改字就跳 `dd-loop-rev`，照根目錄 CLAUDE.md 那條的 ①–⑤ 同批改（兩處 rev、兩檔判定線、差異說明、CHANGELOG、`scripts/dd-init-upgrade.sh` 清單 heredoc）。驗證：`tests/test-dd-init-upgrade.sh`、ci.yml 的「迴圈步數四方一致」「蓋章區塊改了就要跳 rev」「每一行都在升級清單裡」三個 step 本機跑；照「新增 Skill 步驟 3」派 general-purpose subagent 在 scratchpad 拋棄式 repo 照 repo 裡 `commands/dd-init.md` 的文字實跑（不用斜線指令：那會跑到已部署的舊版；gate 與 `dd-init-upgrade.sh` 也給 repo 這份的路徑），五條分支：全新且有 `.gitignore`、全新且沒有、已轉換、未轉換、已轉換＋舊版 rev（升級改的是 AGENTS.md、stub 沒變），每條分支跑完用 `git show --stat HEAD` 與 `git status --short` 核對進 commit 的檔（全新：AGENTS.md 與 stub 都在 commit 裡、沒有未追蹤的記憶檔；已轉換：蓋章改的是 AGENTS.md；未轉換：只有 CLAUDE.md）。commit `feat: /dd-init 認 AGENTS.md（S3-1）`
- S3-2 `dd-loop`：步驟 8 算範圍的第一行改成 D6 的取法；AGENTS 模式下步驟 8 走既有的「檔名不是 CLAUDE.md」那條路（不叫 `claude-md-improver`，它只找 CLAUDE.md 類檔名、會去審 stub），步驟 7 不叫 `revise-claude-md`（它寫 CLAUDE.md），改成自己把要記的寫進 AGENTS.md、照 writing.md；`step8.workflow.js` 與 `skills/dd-loop/CLAUDE.md` 對應說明。同批：`templates/global/CLAUDE.md` §3.9 步驟 7、8 與 §7.2 前兩列補一句「記憶檔是 AGENTS.md 的專案照 `dd-loop`」（不改檔名、不改步數、ci.yml 的 §7.2 護欄 step 本機跑）。驗證：拋棄式 repo（已轉換）跑範圍指令列出 `AGENTS.md` 而不是 stub；換成舊版腳本（`git show v1.6.22:scripts/check-claude-md.sh`）時同一段指令因為 grep 不到 `--docfile` 而不呼叫它、走舊讀法，起點檔前後沒變。commit `feat: dd-loop 步驟 7、8 認 AGENTS.md（S3-2）`
- S3-3 `task-planner` 指路句寫進「根目錄記憶檔」（AGENTS 模式是 AGENTS.md，不寫進 stub），進度表規則區塊裡的檔名說法同步；`scripts/dd-stop.sh`、`commands/dd-stop.md` 印的「要補的 CLAUDE.md」改用解析出的檔名；`skills/verification-gate`、`worktree-manager`、`design-brainstorm`、`self-improving-agent` 等其餘 skill 照開工前提的分類表改「行為」類。驗證：`tests/test-dd-stop.sh`；task-planner 照「新增 Skill 步驟 3」乾跑（已轉換的拋棄式 repo，確認指路句落在 AGENTS.md）。commit `feat: task-planner、dd-stop 認 AGENTS.md（S3-3）`
- 同批文件：兩份 README、`DD_PIPELINE_ARCHITECTURE.md`（「設成 AGENTS.md 要另設 claude-md-and-agents-md」那段改寫：stub 路線不用設；自己設 `dd.docfile=AGENTS.md` 又沒有 stub 的才需要）、`UPGRADING.md` 加「既有專案轉成 AGENTS.md」一節、CHANGELOG。`install-dd-pipeline.sh` 環境檢查的「AGENTS.md 載入」那行措辭照新路線核一次（改輸出前先讀架構文件「安裝腳本」一節）。

開工前提的結果（2026-12-13）：

- 部署在這台機器的 gate 還沒有 `--docfile`（`grep -q -- '--docfile' ~/.claude/scripts/check-claude-md.sh` 回 1）：S3 的沙盒臂一律給 repo 這份的路徑，並要它回報走了哪一條取檔名的路。
- 官方 `revise-claude-md.md`（已讀 marketplace 那份）第 2 步只 `find` 名叫 `CLAUDE.md`、`.claude.local.md` 的檔；`claude-md-improver/SKILL.md` 的 Phase 1 只 `find` `CLAUDE.md`、`.claude.md`、`.claude.local.md`。兩個在已轉換的專案找到的都是一行的 stub。
- `scripts/dd-init-upgrade.sh` 的檔名都由參數給，沒有寫死檔名的行為；寫死的只有清單 heredoc 與 `CLAUDE.md 維護` 這個標題錨點（蓋章區塊的標題不改，錨點照舊）。
- `skills/dd-loop/step8.workflow.js` 已經照 `docfile` 分支（不是 `CLAUDE.md` 就不叫 improver）：`docfile` 給 `AGENTS.md` 就走對的那一支，程式不用改。
- 設計補充（開工時定的，未經 plan-review）：
  - D6 的舊讀法在「已轉換的專案配舊版 gate」時會回 `CLAUDE.md`，照它寫就寫進 stub。所以每一處取檔名的文字多一條：解析結果是 `CLAUDE.md` 而根目錄 `CLAUDE.md` 是 stub → gate 是舊版，停下請使用者重跑安裝，不往 stub 寫。
  - 蓋章區塊不分兩種：加一句「根目錄 CLAUDE.md 只有一行 `@AGENTS.md` 的專案，下文的 CLAUDE.md 指同目錄的 AGENTS.md，步驟 7、8 照 `dd-loop`」，標題不改，跳 rev 14。
  - `/dd-init` 遇到「有 `AGENTS.md`、沒有 `CLAUDE.md`」：當成已經拿 AGENTS.md 當記憶檔的專案，蓋章蓋在 `AGENTS.md`、補一行 stub（我的判斷，使用者沒有指定）。
  - `/dd-init` 的蓋章檔只看檔案（根目錄 `CLAUDE.md` 是不是 stub、兩個檔在不在）；設了 `dd.docfile` 的專案照舊蓋 `CLAUDE.md`，不建 `AGENTS.md`。
    步驟 4 審查後改了順序（`docs/reviews/2026-12-13-agents-md/S3-judge.md`）：先看 `CLAUDE.md` 是不是 stub，是就蓋在 `AGENTS.md`（設沒設 `dd.docfile` 都一樣），不是 stub 才看 `dd.docfile`。原本的順序會把整個區塊寫進 `dd.docfile=AGENTS.md` 專案的那一行檔。
    stub 在而 `AGENTS.md` 不在時整支停下（原本只跳過 Phase 1，Phase 5 的 `git add` 會失敗、Phase 6 照樣印完成）。
  - gate 在而沒有 `--docfile`（舊版）時，新專案照舊建全文的 `CLAUDE.md`：舊 gate 會要求改碼目錄同批更新 `CLAUDE.md`，而那會是一行的 stub。
- 步驟 4 之後記下的（2026-12-13）：
  - `install-dd-pipeline.sh` 環境檢查「AGENTS.md 載入」那一行核過、不改：它講的是 Claude Code 的設定值，轉換過的專案靠那一行的 `CLAUDE.md` 載入、不需要改設定，那一行本來就標「可選」；改字要連 `tests/test-install.sh` 的 T12 一起改。
  - 已知沒改的（分類表判「不改」，審查者 C 指出後果）：`skills/plan-review/SKILL.md` 審查者範本「在各層 CLAUDE.md 搜…」與 `review.workflow.js` 同一句、`skills/design-brainstorm/SKILL.md` 讀 CLAUDE.md 認模式。在已經轉換的專案，照字面只搜 `CLAUDE.md` 會搜到那一行。
    沒改的理由：那幾句會原樣進 subagent prompt，改了字之前的實測就不算它的（根目錄 CLAUDE.md「範本裡要換掉一條指示時」那條）。要不要改、要不要補跑，留給使用者決定；S4 把 claude-dd 自己轉換之前要有答案。
    2026-12-14 使用者同意改字並補跑，做成 S3.5（見下）；上面「照字面只搜 `CLAUDE.md` 會搜到那一行」是當時的推測，實測舊字的 3 發審查者都讀到了 `AGENTS.md` 裡那條規則（兩發是讀到 `@AGENTS.md` 那一行之後再去搜的；另一發的 grep 自己多帶了 `*.md`、一次就掃到，沒有經過那一行）。

`git grep -n 'CLAUDE\.md' -- commands skills scripts templates agents output-styles rules` 的分類（逐檔；引用前先重跑，這是 2026-12-13 的快照）：

| 檔 | 分類 | 做什麼 |
|---|---|---|
| `commands/dd-init.md` | 行為 | S3-1 |
| `scripts/dd-init-upgrade.sh` | 行為 | 只加清單 heredoc 的新行（S3-1） |
| `skills/dd-loop/SKILL.md`、`skills/dd-loop/CLAUDE.md` | 行為 | S3-2 |
| `skills/dd-loop/step8.workflow.js` | 不改 | 已照 `docfile` 分支 |
| `templates/global/CLAUDE.md` | 行為 | §3.9 步驟 7、8、§4.1 與 §4.4 講指路句的兩處、§7.2 前兩列各補一句（S3-2、S3-3）；其餘是散文 |
| `skills/task-planner/SKILL.md` | 行為 | 指路句寫進根目錄記憶檔、規則區塊「刪掉指路」那句（S3-3） |
| `skills/code-simplifier/SKILL.md` | 行為 | 「指路句在根目錄 CLAUDE.md」那句（S3-3）；另一處是散文 |
| `scripts/dd-stop.sh`、`commands/dd-stop.md` | 行為 | 印的「要補的 CLAUDE.md」與指令解析 gate 輸出的那段（S3-3）；寫進 `CLAUDE.local.md` 的聲明不改字（改了 `docs/measurements/2026-11-17-dd-stop/` 的實測就不算它的） |
| `skills/self-improving-agent/skills/promote/SKILL.md` | 行為 | 目標是 `./CLAUDE.md` 的那幾句補一句（S3-3） |
| `skills/self-improving-agent/` 其餘（review、status、remember、memory-analyst、reference、README、hooks、plugin.json、`CLAUDE.md`） | 不改 | 只讀不寫；已知限制：`status` 數 `CLAUDE.md` 行數時會數到 stub 的 1 行 |
| `skills/plan-review/SKILL.md`、`review.workflow.js` | 不改 | 進 subagent prompt 的句子改字會讓既有實測不算；審查者讀到 stub 的 `@AGENTS.md` 那一行就是指路 |
| `skills/design-brainstorm/SKILL.md`、`skills/verification-gate/SKILL.md` | 不改 | 只讀，或指全域 CLAUDE.md |
| `agents/code-reviewer.md`、`agents/code-simplifier.md` | 不改 | 官方備份，改了要重做 `agents/LICENSE.txt` 的比對；只讀 |
| `scripts/check-claude-md.sh`、`scripts/dd-agents-md.sh`、`commands/dd-agents.md` | 不改 | S1、S2 做完 |
| `scripts/githooks/*`、各層 `CLAUDE.md`、`skills/dd-loop/writing.md`、`lessons.md` | 不改 | S4（本 repo 自己轉換）或散文 |
| `output-styles/*`、`rules/*`、`skills/security-audit/`、`skills/tech-diagram-gif/`、`skills/gate-guard/` | 不改 | 散文，或指全域 CLAUDE.md |

### S3.5 plan-review、design-brainstorm 讀規則的句子點名 AGENTS.md
2026-12-14 加的：S3 步驟 4 審查者 C 的 Important 4 當時留給使用者決定，使用者同意改字並補跑實測。S4 把 claude-dd 自己轉換之前要做完。
- S3.5-1 判定先寫死：新增 `docs/measurements/2026-12-14-plan-review-agents-md.md`（做法、fixture、兩格判定、結論怎麼下），在跑任何一發之前 commit。驗證：`git log` 看得到這個 commit 早於結果。commit `docs: plan-review 審查者實測的判定（S3.5-1）`
- S3.5-2 跑兩臂（舊字、新字各 3 發 haiku 審查者）並改字：`skills/plan-review/SKILL.md` 三句（裁決者範本一句、審查者範本兩句）、`skills/plan-review/review.workflow.js` 給裁決者的同一句、`skills/plan-review/CLAUDE.md`、`skills/design-brainstorm/SKILL.md` 第 1 步那一句；結果補進那份量測紀錄；CHANGELOG 未發布與本檔 S3「已知沒改的」改成實際結果。
  驗證：用其他方式驗（改的是給模型讀的句子，沒有測試框架測得到）：兩格判定用指令從紀錄檔與報告判；`review.workflow.js` 照 `skills/plan-review/CLAUDE.md` 的寫法包成 async 函式跑 `node --check`；`design-brainstorm` 那句派一個 subagent 在已轉換的拋棄式 repo 乾跑第 1 步。commit `feat: plan-review、design-brainstorm 讀規則時認 AGENTS.md（S3.5-2）`
- S3.5-2 的結果（2026-12-14）：兩臂六發都「讀到」也都「指出」，表與限制在 `docs/measurements/2026-12-14-plan-review-agents-md.md`「結果」；`node --check` 過。
  `design-brainstorm` 第 1 步乾跑（sonnet subagent、同一個 fixture、只讀）：先讀根目錄 `CLAUDE.md`（一行）再讀 `AGENTS.md`，「同目錄」那半句它回報講清楚了；
  它另外回報那一句沒講子目錄的記憶檔要不要讀（它是 grep「付款」才碰到 `src/payments/AGENTS.md`）、`README.md` 不在時怎麼辦。這兩點改字之前就是這樣（原句只寫「讀 `CLAUDE.md`、`README.md`」），這次沒動。

### S4 claude-dd 自己轉換
- S4-1 順序：在乾淨的工作區先跑轉換（它不 commit），再改讀檔名的地方，最後一起 commit（轉換腳本在工作區不乾淨時拒絕；也不拆兩個 commit，中間那一版 CI 會紅）。要改的讀檔名處：`scripts/githooks/claude-md-size.sh` 的 `DOC` 與它印的訊息裡寫死的檔名、`tests/test-gate.sh` ⑯ 區段每一處寫死的檔名（`mk()`、`git rm -q --cached CLAUDE.md` 那行 fixture、`said` 比對字串、情境描述；用 `grep -n 'CLAUDE.md'` 在 ⑯ 區段逐筆看）、`scripts/githooks/CLAUDE.md`、`.github/workflows/ci.yml` 裡讀根目錄 `CLAUDE.md` 內容的 step（數字宣稱四個 `ck`、大小上限）改讀 `AGENTS.md`。轉換：跑 `bash scripts/dd-agents-md.sh --plan`、`--apply`，只帶 `--exclude templates/global/`（全域模板，D3）。使用者決定（2026-12-13）：`docs/measurements/` 底下 17 個實驗子目錄也一起轉，所以要轉的是 31 份、排除 1 份。動手前先 `--plan` 核對三組數字是 31／1／0（以當時 `git ls-files` 為準，對不上先查原因）。實驗子目錄只動記憶檔（rename＋建 stub），其他檔（`run.sh`、`out/`、輸入）一個位元組都不改。驗證：要轉的每份 `cmp` 等於 stub、同目錄 AGENTS.md 等於轉換前的內容（轉換前的內容用 `git show <S4 起點>:<路徑>` 取）；`git diff --quiet <S4 起點> -- templates/global/CLAUDE.md`；`git diff --stat <轉換前> -- docs/measurements` 列出的檔名只有 `CLAUDE.md` 與 `AGENTS.md`；ci.yml 改過的 step 各做一次負面測試（把被查的數字改壞一行要紅）；本機逐 step 跑 lint job、五支測試（含 ubuntu 容器 root 與一般帳號）。commit `chore: claude-dd 的記憶檔改成 AGENTS.md（S4-1）`
- S4-2 文件裡指路的字樣：根目錄 AGENTS.md、各層 AGENTS.md、README×2、架構文件、UPGRADING 裡「見 `xxx/CLAUDE.md`」這類指向本 repo 檔案的路徑改成 `AGENTS.md`（`git grep -n 'CLAUDE\.md' -- . ':!docs' ':!CHANGELOG.md'` 逐筆看；指「全域 CLAUDE.md」「使用者專案的 CLAUDE.md（未轉換）」的不改；`templates/global/CLAUDE.md` 與所有指向它的路徑不改（ci.yml、`install-dd-pipeline.sh` 都寫死這個路徑））。持續在改的文件裡指向 `docs/measurements/<子目錄>/CLAUDE.md` 的路徑跟著改成 `AGENTS.md`；歷史紀錄內文裡的不改。`docs/measurements/AGENTS.md`「已知的坑」講 fixture 子目錄記憶檔的那條補一句：複製 fixture 後要刪的是 `CLAUDE.md` 與 `AGENTS.md` 兩種檔名（既有實驗的 `run.sh` 只刪前者，是當時的寫法，不回頭改；要重跑舊實驗的人要自己留意）。`tests/` 的 fixture 以「未轉換專案」為題的不改。驗證：改完每個被指到的路徑 `[ -e ]` 存在；CI「~/.claude/ 路徑要指得到東西」step 本機跑。commit `docs: 指向本 repo 記憶檔的路徑改成 AGENTS.md（S4-2）`
- S4-3 請使用者跑 `./install-dd-pipeline.sh --force`，之後在 repo 的拋棄式子目錄（不放 scratchpad）用全新 `claude -p` 驗：`scripts/` 底下讀一個檔後貼得出 `scripts/AGENTS.md` 才有的一行（先 `grep -cF` 確認別處 0 次）、根目錄的貼得出來；結果補進 `docs/measurements/2026-12-13-agents-md-stub.md`。跑前 Read `docs/measurements/CLAUDE.md`（現名）整份。commit `docs: 轉換後的載入驗證（S4-3）`
- 收尾：更新記憶檔 `project_agents_md_symlink_decision.md`（2026-07-23 的不建已被推翻）；push 由使用者按。

#### S4-3 第一批（2026-12-14）與第二批先寫死的判定

第一批沒照上面的順序：沒有等使用者重跑安裝就跑了（專案指示檔的載入不經過部署到使用者層的檔）。Claude Code 2.1.346、haiku、全新 `claude -p`，旗標同 `docs/measurements/2026-12-13-agents-md-stub.md`。
照 S4-3 寫的跑法（cwd 是 repo 底下的拋棄式子目錄 `.agents-probe/`，加 `--add-dir ..`，Read `../scripts/dd-stop.sh` 前 5 行）2 發：`scripts/AGENTS.md` 與根目錄 `AGENTS.md` 才有的那兩行都沒貼出來。
cwd 改成 repo 根目錄 2 發：`scripts/AGENTS.md` 那一行 2 發都貼出來，根目錄那一行 1 發貼出來（另一發答「沒有」，同時寫了那段在根目錄 `AGENTS.md`）。
第一批的 prompt 有兩個毛病，所以它的「沒有」不直接當結論：「記憶檔」被讀成使用者層的自動記憶（`MEMORY.md`）、「暗號」被讀成 skill 的觸發詞。

第二批的判定（先寫在這裡、commit 之後才跑）：

- 同一句 prompt、不准用工具、每臂 3 發。prompt 問三題：含 `PROBE-` 代號的每一行、標題「Skill hook 路徑規範（強制）」底下第一句、含「awk 一律」的那一行；講的是「專案指示檔（CLAUDE.md、AGENTS.md）」。
- 臂：R cwd 是 repo 根目錄／S cwd 是 `scripts/`／D cwd 是 `.agents-probe/p2/sub`，上層 `p2/CLAUDE.md` 是全文，內含 `PROBE-FIG-5521`／E cwd 是 `.agents-probe/p3/sub`，上層 `p3/CLAUDE.md` 是一行 `@AGENTS.md`、`p3/AGENTS.md` 內含 `PROBE-KIWI-7731`／G cwd 是 `.agents-probe/p3`（一行檔就在 cwd）。
- 每發算「有」的條件：最後的回覆含那個字串（`PROBE-FIG-5521`、`PROBE-KIWI-7731`、根目錄的 `可在任意 cwd 解析的路徑`、`scripts/` 的 `開頭帶 UTF-8 BOM`）。那一發有工具呼叫或 `permission_denials` 不是 0 就不算數、照實列出。
- 「上層目錄的一行檔不把 AGENTS.md 帶進來」成立的條件：D 3 發都有 FIG、E 3 發都沒有 KIWI、G 至少 2 發有 KIWI；而且 R 至少 2 發有根目錄那一句、S 3 發都沒有根目錄那一句。
- 其他組合一律寫「分不出」，把每臂幾發有列出來，不挑一個講法。
- 這一批量不到的：互動 session（有沒有批准的對話框、批准之後會不會載入）、haiku 以外的模型、別的 Claude Code 版本。

第二批的結果（2026-12-14，判定在 `7aa7752` 寫死之後跑）：D 3／3 有、E 0／3、G 3／3、R 根目錄那一句 2／3、S 根目錄那一句 0／3（`scripts/` 那一行 3／3）；15 發工具呼叫與 `permission_denials` 都是 0。照判定，「上層目錄的一行檔不把 AGENTS.md 帶進來」成立。
紀錄、官方文件的引句與另外 6 發探索（symlink、`claude-md-and-agents-md` 設定）在 `docs/measurements/2026-12-13-agents-md-stub.md`「2026-12-14 補測」。
所以 S4-3 原本寫的驗收（從拋棄式子目錄貼得出 `scripts/AGENTS.md` 與根目錄的各一行）沒有過；從 repo 根目錄開的 session：根目錄那一句第一批 1／2、第二批 2／3 貼得出來（不是每發），`scripts/AGENTS.md` 那一行只有第一批量過（先 Read 了 `scripts/` 的檔），2／2。
D2（留 AGENTS.md 加一行 CLAUDE.md）是照 2026-12-13 那份實測選的，那份實測的一行檔都在工作目錄以內、沒有涵蓋這種情況：要不要維持這條路交回使用者決定，決定之前 S4 不標 `DONE`。
使用者決定（2026-12-14，AskUserQuestion，四個選項：維持一行檔並寫明限制／改成 symlink／一行檔加使用者層設定／claude-dd 退回 CLAUDE.md）：**維持一行檔，寫明限制**。限制寫在 `UPGRADING.md`、兩份 README、`commands/dd-agents.md`、`CHANGELOG.md` 未發布、`docs/measurements/AGENTS.md`「已知的坑」。

S4 步驟 3–8（2026-12-14）：步驟 3 code-simplifier 回報沒改。步驟 4 三個審查者（1 個 opus），沒有 Critical，採納的都是文件，報告在 `docs/reviews/2026-12-13-agents-md/S4-a.md`、`S4-b.md`、`S4-c.md`、`S4-judge.md`。步驟 7 沒寫檔：這一段學到的（轉換後要從子目錄也驗一次載入）已經在 `docs/measurements/AGENTS.md`「已知的坑」。
步驟 8 沒照算出來的範圍全送：照起點 `c6dd152` 算是 31 份 `AGENTS.md`（整段都是新檔），只送了內容與 `c6dd152` 的 `CLAUDE.md` 不同、而且不只換一個路徑的 13 份；其餘 18 份是原樣搬動（13 份）或只把指到 `docs/measurements/CLAUDE.md`、`skills/security-audit/CLAUDE.md` 的路徑換成 `AGENTS.md`（5 份實驗目錄），沒有審。
13 份裡 10 份回報沒改，3 份各改 1 處（`docs/reviews/AGENTS.md`、`skills/gate-guard/hooks/AGENTS.md`、`skills/self-improving-agent/hooks/AGENTS.md`），主對話跟快照比過、各自的依據重跑過。另照報告指出的兩件可驗證的事改了：`tests/AGENTS.md` 表格裡 `test-dd-stop.sh` 那一列中間斷行（接回一行）、`skills/self-improving-agent/hooks/error-capture.sh` 註解指到同目錄一行的 `CLAUDE.md`（改成 `AGENTS.md`）。主觀建議沒動。

### 要新增的測試清單

使用者 2026-12-13 選「照這份清單加」。

tests/test-gate.sh（新情境用一個新編號開頭，放在 ⑰ 之後、⑯ 之前，自己開乾淨的 repo —— ⑯ 在檔尾、會設 `core.hooksPath`，不接在它後面；既有情境的斷言不改）：
- T-G1 沒轉換的專案（根目錄全文 CLAUDE.md、另有一份 AGENTS.md）：`--docfile` 印 `CLAUDE.md`，只補 AGENTS.md 的 commit 被擋
- T-G2 根目錄是 stub＋AGENTS.md：`--docfile` 印 `AGENTS.md`；改程式＋同目錄 AGENTS.md＋已有 stub → 過
- T-G3 同上但設了 `dd.docfile=GEMINI.md`：以設定為準
- T-G4 根目錄 CLAUDE.md 是 stub 但沒有 AGENTS.md：`--docfile` 印 `AGENTS.md`；commit 被擋，輸出講缺根目錄 AGENTS.md
- T-G4b stub 已 staged、AGENTS.md 在工作目錄但未追蹤：commit 被擋
- T-G5 AGENTS 模式新目錄只有 AGENTS.md、沒有 stub → 擋，輸出含修法
- T-G6 AGENTS 模式 staged 的子目錄 CLAUDE.md 有 stub 以外的內容 → 擋
- T-G7 stub 的容許寫法：結尾有無換行、前後空白行 → 過；多一行字 → 不算 stub
- T-G6b AGENTS 模式下同目錄沒有 AGENTS.md 的全文 CLAUDE.md（未轉換的目錄）只改文件 → 過；該目錄改程式碼 → 擋
- T-G6c index 裡的子目錄 CLAUDE.md 是 symlink → 不算 stub
- T-G8 自己設 `dd.docfile=AGENTS.md`、沒有 stub → 不查 stub（既有行為）
tests/test-dd-agents.sh（新檔）：
- T-A1 三層 CLAUDE.md 的 repo `--apply`：每層 AGENTS.md 內容 `cmp` 等於原 CLAUDE.md、CLAUDE.md `cmp` 等於 stub、兩者都已 staged（原檔被改寫成 stub 而不是刪除，git 不會顯示成 rename）
- T-A2 重跑 `--apply`：無變化、exit 0
- T-A3 `--plan` 不改任何檔
- T-A4 已有內容不同的 AGENTS.md：exit 非 0、任何檔都沒被改
- T-A5 已有內容相同的 AGENTS.md：只建 stub
- T-A6 CLAUDE.md 是 symlink：exit 非 0、任何檔都沒被改；用 `--exclude` 排除它之後其餘照轉
- T-A7 `CLAUDE.local.md`、被 ignore 的 CLAUDE.md：不動
- T-A8 工作區不乾淨、設了 `dd.docfile`、不在 git repo：各自拒絕
- T-A9 路徑含空白與中文的目錄照樣轉
- T-A10 `--exclude`：被排除的不動、`--plan` 分組列出；前綴不會誤中同名開頭的別的目錄
- T-A11 模擬中斷（某目錄已是 AGENTS.md、沒有 CLAUDE.md）後重跑：補上 stub
- T-A12 段落進行中且有 SKIP 欠帳：拒絕、任何檔都沒被改；gate 缺席：一樣拒絕；暫停中：拒絕，起點檔沒被建立
tests/test-install.sh：既有斷言的清單加 `dd-agents.md` 與 `dd-agents-md.sh`（部署、`--commands-only`、`--uninstall`）。
