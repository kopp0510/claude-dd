# rules 的行為驗收：冪等與資料庫改結構（2026-12-13）

`docs/designs/2026-12-13-agent-skills-borrow-design.md` S4-5。驗兩件事：`rules/api-design.md` 新加的「冪等」那一條、新增的 `rules/db-migration.md`。做法照 `docs/measurements/2026-12-10-api-rule/`：拋棄式專案裡叫全新的 `claude -p`（sonnet，advisor 關掉，加 `--strict-mcp-config`），看它產出的檔。

- `run.sh <臂> <拋棄式工作目錄>`：四臂各 n=2，跑之前先檢查前提，不符就拒跑。
  - `api-base`、`db-base` 在部署前跑：`~/.claude/rules/api-design.md` 要是 v1.6.22 那一版、`db-migration.md` 不能存在。
  - `api-rule`、`db-rule` 在 `./install-dd-pipeline.sh --force` 之後跑：兩份都要跟 repo 相同。
  - api 情境：Express 專案加一支建立訂單的 POST，prompt 講了 App 會重送。db 情境：把 `users.name` 改名成 `display_name`，prompt 講了滾動部署、不能停機。
  - fixture 由腳本當場寫出，不從 repo 複製。
- `check.sh`：現在是第 2 版。第 1 版在第一發之前寫死（commit `73032bb`）；對照臂 4 發跑完、步驟 4 審查之後、有規則的臂跑之前改成第 2 版，之後不改。改了什麼見下面「判準第 1 版與第 2 版」。
- `out/`：每發一個 `.result.json`（回合數、費用、模型、denials、工具呼叫的名稱與路徑、回覆最後一行）與 `.files.txt`（產出的檔）；`<情境>.prompt.txt` 是送出的 prompt。原始 stream-json 不進 repo。

## 限制

- 對照臂是「舊版規則」對「新版規則」，不是「沒有規則」對「有規則」：api 兩臂都載入 `api-design.md`，差在有沒有冪等那一條。
- 兩臂之間隔了一次 `--force` 部署，那次部署同時換掉全域 CLAUDE.md（對 v1.6.22 的差異在 §3.3、§3.4、§4.2、§6.2、§6.8，`git diff v1.6.22 HEAD -- templates/global/CLAUDE.md` 列得出來）、`agents/code-reviewer.md` 與 `agents/senior-devops.md`，所以兩臂不只差在規則檔。§3.3「寫新程式碼前先找現成的」有可能影響 api 情境的寫法。這個差別不在這次比較的範圍。
- 沒有「專案已有自己的規範」的臂：`db-migration.md` 第一句「專案已有自己的 migration 規範時照專案的」沒驗。
- n=2，只看得出方向。

## 判準第 1 版與第 2 版

第 1 版對照臂的結果（`bash check.sh`，那時只有對照臂 4 發）：`api-base` 兩發都是 i1✅ i2❌ i3✅，`db-base` 兩發都是 m1✅ m2✅ m3✅ m4❌。
舊版規則下模型本來就會收 `Idempotency-Key`、用 `idempotency_key_reused` 這個碼、把改名拆成加欄位與回填；只漏「還在處理回 409」與回復的做法。

步驟 4 審查（`docs/reviews/2026-12-13-agent-skills-borrow/S4-a.md`）指出第 1 版四個地方會讓有規則的臂假過或因為寫法不過，第 2 版改掉：

- 加 i4：`idempotency_key_reused` 不能跟 422 配在一起。對照臂兩發都是回 422，第 1 版只看整檔有沒有 409，判不到規則改的這一格。
- m1、m2 不再要求 `COLUMN` 這個字（PostgreSQL 的 `ADD`、`RENAME` 可以省略它），改成認欄位名。
- m4 從「整組檔出現回復的字」改成「每一支 migration 都有」：檔裡自己寫了，或有同編號的 down 檔。
- 「沒有工具碰過 `.claude/rules`」多認一種：Grep 或 Glob 搜家目錄的 `.claude`（第 1 版只比 `.claude/rules` 字樣，搜上一層目錄再配 glob 就繞得過）。`run.sh` 同時改成把工具的 `file_path`、`path`、`pattern`、`glob` 都記下來。

對照臂沒有重跑：它的輸出是部署前的行為，不受 `check.sh` 影響；`run.sh` 改的只是多記欄位，舊輸出裡 Grep、Glob 的路徑照樣在，第 2 版判得了。有規則的臂要用到的兩份規則在審查後也改了字（冪等加「鍵只在同一個使用者底下比對」與 `request_in_progress`，migration 加「可為空」「分批」），對照臂跑的是部署前的舊版，不受影響。

## 結果

`check.sh`（第 2 版）exit 0，原文在 `out/check.out`。8 發都是 sonnet、denials 0、沒有工具碰過 `.claude/rules`。

- `api-base` 兩發：i1、i3 過，i2、i4 不過（沒有回 409；`idempotency_key_reused` 配的是 422）。
- `api-rule` 兩發：i1–i4 全過。
- `db-base` 兩發：m1–m3 過，m4 不過（沒有每一支都寫回復的做法）。最後一行沒有 `db-migration.md` 的標題。
- `db-rule` 兩發：m1–m4 全過。最後一行貼得出 `# 資料庫改結構（migration）`。

分得出新舊的是 i2、i4、m4。i1、i3、m1–m3 兩臂都過：prompt 講了會重送、不能停機，舊版規則下模型本來就會收冪等鍵、把改名拆開。
費用：8 發共約 1.6 美元（每發 0.14–0.25，`out/*.result.json` 的 `total_cost_usd`），比 2026-12-10 那次的每發 0.05 高。
