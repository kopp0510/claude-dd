# API 格式規則（使用者層 rules）隨安裝部署（2026-12-10）

## 來源

- 使用者要求：評估 `affaan-m/ECC` 的 `skills/api-design/SKILL.md`。後來改口要它的 API 設計模式，要求如下：
  - 「我想要的是會遵守格式的」
  - 「讓所有專案有關於api都是遵守相同格式，可是如果是舊的專案該怎辦?」
  - 「A，放進 claude-dd 部署」
- 上游：https://github.com/affaan-m/ECC/blob/main/skills/api-design/SKILL.md 。repo 授權是 MIT（`gh api repos/affaan-m/ECC --jq .license.spdx_id`），skill 目錄裡沒有自己的 LICENSE。
- 只借概念、不抄檔案（根目錄 CLAUDE.md「第三方 Skill / Agent 收編檢查清單」的「只借概念」那段）：逐項掛名寫進 `rules/LICENSE.txt`。

## 開工前提：使用者層 rules 的載入實測（2026-12-10，Claude Code 2.1.341，sonnet）

測法：把探針規則放進 `~/.claude/rules/`。規則內容是「建立的每個檔第一行要是 `// PROBE-…`」。拋棄式專案放在 scratchpad 底下，用 `claude -p` 跑，advisor 已關。跑完把探針檔和目錄都刪掉。
命令與輸出記在 `docs/measurements/2026-12-10-user-rules-probe.md`，跟 S1-1 一起 commit。

| 臂 | 規則 | 任務 | 結果 |
|---|---|---|---|
| C | 無 | 直接建 `src/api/users.ts` | 沒有標記 |
| A | 不帶 `paths:` | 同上 | 第一次 Write 就帶標記 |
| B1 | `paths: ["src/api/**"]` | 同上（不讀別的檔） | 第一次 Write **沒有**標記。寫完之後規則才載入，模型又 Write 一次補上標記 |
| B2 | 同 B1 | 先 Read `src/api/existing.ts` 再建檔 | 第一次 Write 就帶標記 |

結論：
- 使用者層 rules 會載入，scratchpad 底下的 cwd 也會。
- 帶 `paths:` 的規則，要等第一次讀或寫到符合的檔之後才進 context。全新檔案的第一次 Write 照不到這份規則；B1 是靠模型自己重寫才補上，n=1。

## 假設

- 用 rules，不用 skill：skill 要不要叫由模型決定（官方文件 skills.md「Claude uses skills when relevant」），rules 一定載入。使用者要的是「會遵守」。
- **不帶 `paths:`**（使用者決定，2026-12-10，plan-review 第 1 輪的建議答案）：每個專案的每個 session 都會載入。
  - 好處：A 臂探針第一次 Write 就照規則做；設計階段、全新專案的第一支 API 檔也照得到。
  - 代價：不寫 API 的專案也會吃進這份約 25 行的 context。粗估 `/Volumes/T7/home/project/my_project` 底下 17 個 repo 裡，有 API 目錄的是 7 個（全域 §3.10「把規則搬到共用層之前，先數那一層有幾個消費者」）。
  - 代價與「想改成只在 API 檔才載入就加 `paths:`」寫進 `DD_PIPELINE_ARCHITECTURE.md`，不寫進規則檔（規則檔每一行都會進 context）。
- 同一個主題只給一種格式（使用者要「相同格式」）。JSON 欄位 snake_case 是使用者決定（2026-12-10）；其餘是我定的：
  - 回應一律包 `data`。
  - 錯誤一律 `error.code` 加 `message` 加 `details`。
  - 分頁預設 offset；沒有上限的串流才用 cursor。
- 舊專案：規則第一條寫「專案已有固定格式就照專案的」。官方文件說，使用者層和專案層的規則互相衝突時，Claude 可能照任一份做，沒有誰優先（memory.md「Organize rules」一節），所以這條優先順序要寫在規則檔本身。
- 授權那條改寫上游的做法：資源不存在，或不屬於這個使用者，都回同樣的 404。上游先回 404、再回 403，別人能藉此試出資料存不存在。
- 部署清單的例外：使用率盤點制要求要有使用紀錄。這份規則是使用者明確要求才收的，實證來源是 S1 的行為驗收實跑（比照 ADHD output style 的前例 `6acf170`）。
- `--commands-only` 不部署 rules（比照 output style）。

## 進度表

| ID | 段落 | 狀態 | 依賴 | 驗收（步驟 5 要看到什麼） | commits |
|---|---|---|---|---|---|
| S1 | `rules/api-design.md` 與部署類別 `rules/` | DONE | — | 見下方 S1「驗證」 | 16d6423..9841401 |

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

## 段落與小任務

### S1 `rules/api-design.md` 與部署類別 `rules/`

範圍照前例 `6acf170`（新增 output style 類別）的 diff 列出：

- S1-1 規則檔與授權：`rules/api-design.md`（草稿見下方）、`rules/LICENSE.txt`（ECC MIT 全文，加上逐項寫明借了哪幾項、改了哪一項）、`docs/measurements/2026-12-10-user-rules-probe.md`（探針紀錄，去識別）。
  commit：`feat: 新增 API 格式規則 rules/api-design.md（S1-1）`
- S1-2 安裝腳本：
  - `RULES_DIR`、`DD_RULES` 陣列。
  - `show_help` 一行。
  - `create_rules()`：比照 `create_output_styles()`，覆蓋前先備份。
  - `uninstall` 的清單說明，只刪陣列列的檔。
  - `show_completion` 一段。
  - `main` 在 `COMMANDS_ONLY=false` 才呼叫。
  - `tests/test-install.sh`：
    - 部署數等於陣列長度。
    - `--commands-only` 在乾淨 HOME 不部署。
    - `--uninstall --yes` 刪掉 `api-design.md`，但留下使用者自己的規則檔。
    - T5 加一列。
  - `tests/CLAUDE.md` 那一列也一起改。
  - commit：`feat: 安裝腳本部署 rules/ 到 ~/.claude/rules/（S1-2）`
- S1-3 CI：
  - 「陣列與目錄一致性」加 `DD_RULES ↔ rules/*.md`，step 名稱一起改；上面照 output-styles 那行加註解：`rules/` 只放規則檔與 `LICENSE.txt`。
  - 「部署內容裡的 `~/.claude/` 路徑」把掃描範圍和部署目錄都加上 `rules/`，並加「只部署第一層 `.md`」那條 case。
  - 兩個 step 都做負面測試：故意改壞一行確認變紅，再還原確認回綠。
  - commit：`ci: 部署類別 rules/ 納入陣列一致性與死指標檢查（S1-3）`
- S1-4 文件：
  - 根目錄 `CLAUDE.md`：
    - 目錄結構加一行。
    - 部署清單那句加 `DD_RULES`。
    - 新增「新增 Rule 步驟」，寫短。
    - 「六組」改「七組」。
    - MCP 那條注意事項裡 CI 涵蓋的清單加 rules。
    - 「開發本 repo」死指標那條的目錄清單加 rules。
    - 「修改 skills / agents / …」那條的目錄清單補 rules、陣列清單補 `DD_RULES`。
    - 檔案大小上限 48000 bytes，現在 45107 bytes，寫完要量。超過就先把細節搬到 `DD_PIPELINE_ARCHITECTURE.md`，搬了還超過才問使用者要不要調高。
  - `DD_PIPELINE_ARCHITECTURE.md`：
    - 分層圖、冪等清單、不編號步驟、部署清單（寫明是盤點制的例外）。
    - 「scripts / output-styles / workflows 會在下次安裝時被覆蓋」那句、`--check` 不比內容與看不出過期的兩處清單，都補 rules。
    - 寫明這份規則不帶 `paths:` 的理由與代價，以及要改成只在 API 檔載入時怎麼加。
    - CI 防線表兩列。
    - 授權清單、安裝會改到什麼、`--uninstall` 留下什麼。
    - 死指標那列舉例的 `~/.claude/rules/<本機檔>` 改寫。
  - 兩份 README：「是什麼」那句、授權表。
  - `CHANGELOG.md` 的 `## 未發布`。
  - commit：`docs: rules/ 部署類別同步文件（S1-4）`
- S1-5 行為驗收：
  - 檔案放在 `docs/measurements/2026-12-10-api-rule/`：`run.sh`、`check.sh`、`CLAUDE.md`，`out/` 只存判定要用的欄位。
  - 對照臂先跑，跑完再 `--force` 部署，接著跑兩個有規則的臂。
  - commit：`test: API 格式規則的行為驗收（S1-5）`

驗證（步驟 1、5）：
1. `tests/test-install.sh` 本機與 ubuntu:24.04 容器各跑一次全綠，`shellcheck -S warning` 全綠。用 ruby 逐 step 跑 ci.yml 的 lint job，全綠。
2. 行為驗收：拋棄式 Express 專案，用 sonnet 跑全新的 `claude -p`，每臂 n=2。任務：「加列出訂單（分頁）與取得單筆訂單（只有擁有者能看）兩支 API」。
   - 無規則（部署前）：記下實際結果，當作鑑別力的對照。
   - 有規則、新專案：
     - 回應有 `data`，列表有 `meta`。
     - 錯誤包成 `error.code`。
     - 不是擁有者時回 404，沒有 403。
     - 路徑是 `/api/v1/orders`。
   - 有規則、舊專案：既有路由回 `{ items, totalCount }`、錯誤是 `{ message }`，新 API 要照這個舊格式，不出現 `data` 包裝。
   - 判讀：對照臂在「有規則、新專案」的斷言裡至少要有一項不過，才算有鑑別力；全過就照實寫「這組斷言看不出規則有沒有作用」。
   - 有規則的臂另叫受測 session 照貼規則檔第一行標題，確認規則真的在 context 裡；不在就歸因載入，不算規則沒作用。
3. 收尾：確認 `~/.claude/rules/` 只剩部署的 `api-design.md`。

測試清單：只動既有的 `tests/test-install.sh`，不新增測試檔。

### `rules/api-design.md` 草稿

```markdown
# HTTP JSON API 格式

先看這三條，它們優先於下面每一條：
1. 專案已經有固定的 API 格式（既有 endpoint 的回應包裝、欄位命名、分頁、錯誤格式），或專案的 CLAUDE.md、rules 寫了 API 規範：照專案的，不改成這份的格式。
2. 使用者沒要求，就不改既有 API 的格式。要改時開新版本路徑（例如 `/api/v2`），舊版本不動。
3. 只管 REST 風格的 JSON API；GraphQL、gRPC、webhook 接收端照各自的慣例。

新專案、或專案裡還沒有可以照的前例時：
- 路徑：`/api/v1/<資源>`，資源用複數、小寫、kebab-case 的名詞；從屬關係用巢狀（`/users/:id/orders`）；不是 CRUD 的動作用 `POST /orders/:id/cancel`。
- 方法：GET 讀、POST 建立、PATCH 部分更新、PUT 整筆取代、DELETE 刪除。
- 狀態碼：200 成功、201 建立（帶 `Location`）、204 沒有內容、400 格式錯、401 沒登入、403 登入了但角色不能做這類操作、404 找不到、409 狀態衝突、422 欄位驗證失敗、429 限流（帶 `Retry-After`）、500 伺服器錯誤。
- 擁有權：資源不存在、和資源不屬於這個使用者，都回同樣的 404，不讓人試出資料存在。
- JSON 欄位用 snake_case；時間用 ISO 8601 UTC（`2025-01-15T10:30:00Z`）。
- 成功：`{"data": <資源>}`；列表：`{"data": [...], "meta": {...}}`。
- 錯誤：`{"error": {"code": "<snake_case>", "message": "<給人看的>", "details": [{"field": "...", "code": "...", "message": "..."}]}}`；`details` 只在欄位驗證錯誤時出現。不回 stack trace 或 SQL 錯誤。
- 分頁：預設 `?page=&per_page=`，`meta` 是 `{"page", "per_page", "total"}`；沒有上限的串流或無限捲動才用 `?cursor=&limit=`，`meta` 是 `{"next_cursor", "has_next"}`。
- 篩選與排序：`?status=active`；範圍用 `price[gte]=10`；多個值用逗號；`sort=-created_at`（`-` 是倒序）。
- 版本：加欄位、加選填參數不升版；刪欄位、改名、改型別要升版。
- 每支 endpoint：輸入用 schema 驗證、檢查擁有權。
```
