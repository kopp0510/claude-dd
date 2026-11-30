# README 精簡與 worktree 補文件（2026-11-30）

## 來源

- 使用者原話：「補 CLAUDE.md README.md, 補完後 把全部的README.md 用 ADHD方式整理精簡」
- 前文：全域模板 §5.2 剛加了「自己開的 worktree 做完自己清」（`74f160a`、`ba2c35a`、`baddb4f`），兩份 README 與根目錄 CLAUDE.md 還沒提
- 段落草稿經 `plan-review` 兩輪：第 1 輪通過（採納 4 條小事）；使用者在決策題選了非建議答案「激進：只留上手必要」，S2 重寫後送第 2 輪，通過（採納 3 條小事，都已改進下面）

## 假設

- 「全部的 README.md」= 兩份頂層 README（`README.md`、`README.zh-TW.md`）；`skills/self-improving-agent/README.md`（vendored）、`docs/measurements/*/README.md`（量測紀錄）不動
- 「ADHD 方式」= `output-styles/adhd.md` 的原則（先結論、短句、條列一組最多 5 項、不重複）；README 是文件，不套「一則 10 行」上限
- 精簡程度：使用者選「激進：只留上手必要」—— README 只留安裝、升級、迴圈、gate 怎麼用、指令、清單；其餘搬去 `DD_PIPELINE_ARCHITECTURE.md`（使用者決定）
- 搬去架構文件的內容只有繁中一份；英文 README 連過去時標 *(Traditional Chinese)*（照根目錄 CLAUDE.md 對 CHANGELOG／UPGRADING 的慣例）
- 不新增測試（使用者選「照這份清單（不加測試）」）

## 進度表

| ID | 段落 | 狀態 | 依賴 | 驗收（步驟 5 要看到什麼） | commits |
|---|---|---|---|---|---|
| S1 | README 與 CLAUDE.md 補 worktree 自己清 | DONE | — | 四處逐項 grep 斷言（兩份 README 各 1 條、CLAUDE.md 注意事項 1 條、CHANGELOG 補句 1 處）；本機逐 step 跑 ci.yml lint job 全綠 | cb5b2b4..90d5768 |
| S2 | 兩份 README 精簡成只留上手必要，細節搬到架構文件 | IN_PROGRESS | S1 | lint job 全綠；CI 驗字串保留清單逐項 grep 全過；README 與架構文件的頁內錨點都對得到標題；舊版每條警告／限制在新 README 或架構文件找得到；`wc -l` 前後照實報告 | 9c79934.. |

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

步驟 4 的報告放 `docs/reviews/2026-11-30-readme-adhd/`。

## 段落與小任務

### S1 README 與 CLAUDE.md 補 worktree 自己清

- **S1-1 補 worktree 文件**
  - `README.zh-TW.md`、`README.md`「安裝會改到什麼／What installing changes」各加一條：模板寫入後，Claude 會自己刪它開的 git worktree 目錄（§5.2，算使用者對 §4.2「刪除檔案/目錄」的預先同意，只限這種目錄）；遇到「還沒 commit 的改動」（§5.2 原話；英文 uncommitted changes）與只存在那裡的被 ignore 檔會先問；分支不刪
  - 根目錄 `CLAUDE.md`「注意事項」加一條同步點：§5.2 那條的清法指向 `skills/worktree-manager/SKILL.md`「收尾」，改其中一邊的指令或「先問」條件時另一邊一起改；兩份 README 那條是改寫過的說法，也要看
  - `CHANGELOG.md` `## 未發布` 既有那條補一句「兩份 README 也寫了」
  - 驗證：逐處 grep 斷言（每處命中 1 條，指令與輸出附進報告）；本機逐 step 跑 ci.yml lint job 全綠
  - commit：`docs: README 與 CLAUDE.md 補 worktree 做完自己清（S1-1）`

### S2 兩份 README 精簡成只留上手必要

- **S2-1 先把要搬的內容寫進 `DD_PIPELINE_ARCHITECTURE.md`**（只加、不刪 README，這個 commit 內容會重複一份）
  - 新增 `## 為什麼要巢狀 CLAUDE.md`：從 `README.zh-TW.md` 同名節搬（機制、為什麼值得、代價／對策／殘餘、不想要 gate 怎麼辦）
  - 新增 `## 要花多少`：README「審查那一步要花多少」「主對話那一塊要花多少」兩節，可縮短，數字、日期與量測檔路徑照留
  - 「安裝腳本」一節後加 `### 安裝會改到什麼`（README 同名節完整版）、`### --uninstall 留下什麼`（README 那三條）、`### 可選的前置需求`（README 前置需求的可選項；security-audit 的 OS 層沙盒那條原文搬、含「沒驗證」那句；ffmpeg、自動壓縮視窗、AGENTS.md、jq／python3 在架構文件已有的不重複）、`### MCP 檢查`（README「MCP」節的 scope 說明、退化狀態表、project scope 限制、建議 user scope 的指令）。「行為保證」已寫過的（`--check` 內容比對、備份位置）不重複
  - 新增 `## 清理外部殘留（手動）`：README 同名節原文（表格、兩條排查指令、最後一句）
  - 搬來的文字以繁中版為準；不含「個 promoted Skills」「個 promoted Agents」「個編號步驟」「支腳本」字樣（CI 對架構文件用不帶 `head -1` 的 grep 抓這幾個數字，多一處就紅），不含 3 個以上箭頭、又同時有 commit 與 review 的一行
  - 驗證：lint job 全綠；新節標題 grep 得到
  - commit：`docs: README 的細節搬進架構文件（S2-1）`
- **S2-2 改寫兩份 README（同一個 commit）並同步引用處**
  - README 只留：是什麼／強制程度／適不適合（各 1–2 行）；安裝（前置需求只留硬性需求、plugin 要先裝的限制、一行「可選項見架構文件」；首次安裝指令；7 步清單，保留「13 個 promoted Skills」「4 個 promoted Agents」字樣；安裝會改到什麼縮成最要緊的幾條警告＋連到架構文件）；安裝選項（7 個 flag 範例照留）；升級（`--force` 覆蓋警告照留）；核心工作法（`## 核心工作法`／`## The core loop` 標題與第一個圍欄的 8 個編號項照留、幾行說明、4 張 GIF；不寫 3 個以上箭頭又同時有 commit 與 review 的一行，要寫就寫完整 8 段）；gate 怎麼用（每個含程式碼的目錄要 CLAUDE.md、`SKIP_DOC_CHECK=1`、`--no-verify` 會被 gate-guard 擋、`/dd-stop`、`dd.docfile`，細節連架構文件）；指令一覽（含 `/output-style` 全域預設那句，安裝腳本印的「全域預設見 README」靠它）；Promoted Skills 標題與表格；官方 Plugins；推薦第三方 Plugin；MCP（必要表、可選表、一行「檢查方式與限制見架構文件」）；授權表；貢獻
  - 刪掉（S2-1 已搬到架構文件）：為什麼要巢狀、兩節花費、MCP 細節與退化狀態表、清理外部殘留、`--uninstall` 留下什麼、安裝會改到什麼的細節、前置需求的可選項
  - 英文 README 同結構
  - 頁內錨點：`#升級`／`#upgrading` 標題沒改就照留；`#主對話那一塊要花多少`／`#what-the-main-session-costs` 那一節搬走了，改連架構文件
  - 根目錄 CLAUDE.md 同步：①「CI 不驗、只能手動同步的區塊」清單裡已搬走的項（MCP 退化狀態表、清理外部殘留那一節、「為什麼要巢狀」底下的 gate 對策段）改指架構文件，刪「英文版是另外寫的翻譯」那句 ②收編清單 #6 引的 `README.zh-TW.md`「清理外部殘留（手動）」改成架構文件同名節 ③其他點名 README 區塊的句子（`grep -n 'README' CLAUDE.md` 逐筆）核一次，指的區塊還在就不改
  - 其他引用 README 區塊的地方逐筆核（`git grep -n 'README' -- . ':!docs' ':!CHANGELOG.md' ':!skills/self-improving-agent'`），區塊搬走的改指架構文件
  - `CHANGELOG.md` `## 未發布` 加一條
  - 驗證：
    1. lint job 全綠
    2. CI 驗字串保留清單：從 ci.yml 所有對兩份 README 驗字串的 step 抽（數字宣稱一致性、Promoted Skills 表格、安裝 flag 三方對照、迴圈步數四方的 `count_fence`、第五方），逐項 `grep -F` 兩份；清單與結果附進步驟 4 報告
    3. 兩份 README 與架構文件的 `](#…)` 錨點都有對應標題
    4. 舊版警告對照表：S2 開工時的 HEAD 逐節抽出警告／限制／沒驗證句，逐條在新 README 或架構文件找到，找不到的補回；結果（抽幾條、找到幾條、補了哪幾條）附進步驟 4 報告
    5. `wc -l` 前後照實報告，不設門檻
  - commit：`docs: 兩份 README 精簡成只留上手必要（S2-2）`
- 範圍外：vendored 與量測紀錄的 README、`docs/reviews` 底下的報告、已發布的 CHANGELOG 區塊、`docs/designs` 舊設計文件裡的歷史敘述

### 測試清單

- 無（純文件；使用者選「照這份清單（不加測試）」）。驗證用既有 CI 與 scratchpad 的一次性檢查
