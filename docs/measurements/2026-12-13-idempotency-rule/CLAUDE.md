# rules 的行為驗收：冪等與資料庫改結構（2026-12-13）

`docs/designs/2026-12-13-agent-skills-borrow-design.md` S4-5。驗兩件事：`rules/api-design.md` 新加的「冪等」那一條、新增的 `rules/db-migration.md`。做法照 `docs/measurements/2026-12-10-api-rule/`：拋棄式專案裡叫全新的 `claude -p`（sonnet，advisor 關掉，加 `--strict-mcp-config`），看它產出的檔。

- `run.sh <臂> <拋棄式工作目錄>`：四臂各 n=2，跑之前先檢查前提，不符就拒跑。
  - `api-base`、`db-base` 在部署前跑：`~/.claude/rules/api-design.md` 要是 v1.6.22 那一版、`db-migration.md` 不能存在。
  - `api-rule`、`db-rule` 在 `./install-dd-pipeline.sh --force` 之後跑：兩份都要跟 repo 相同。
  - api 情境：Express 專案加一支建立訂單的 POST，prompt 講了 App 會重送。db 情境：把 `users.name` 改名成 `display_name`，prompt 講了滾動部署、不能停機。
  - fixture 由腳本當場寫出，不從 repo 複製。
- `check.sh`：判準在第一發之前寫死（見檔頭註解），跑完不改。
- `out/`：每發一個 `.result.json`（回合數、費用、模型、denials、工具呼叫的名稱與路徑、回覆最後一行）與 `.files.txt`（產出的檔）；`<情境>.prompt.txt` 是送出的 prompt。原始 stream-json 不進 repo。

## 限制

- 對照臂是「舊版規則」對「新版規則」，不是「沒有規則」對「有規則」：api 兩臂都載入 `api-design.md`，差在有沒有冪等那一條。
- 兩臂之間隔了一次 `--force` 部署，那次部署同時換掉全域 CLAUDE.md（多了 §6.8、§6.2、§3.4、§4.2 四處）與 `agents/code-reviewer.md`，所以兩臂不只差在規則檔。這個差別不在這次比較的範圍。
- 沒有「專案已有自己的規範」的臂：`db-migration.md` 第一句「專案已有自己的 migration 規範時照專案的」沒驗。
- n=2，只看得出方向。

## 結果

還沒跑完：對照臂跑過之後要等部署，結果補在這裡。
