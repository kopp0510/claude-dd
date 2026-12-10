# rules/api-design.md 的行為驗收（2026-12-10）

`docs/designs/2026-12-10-api-rule-design.md` S1-5。在拋棄式 Express 專案裡叫全新的 `claude -p` 加兩支訂單 API，看產出的 `src/routes/orders.js` 與 `src/app.js` 照不照規則。條件：sonnet，advisor 關掉，加 `--strict-mcp-config`。

- `run.sh <臂> <拋棄式工作目錄>`：三臂各 n=2，跑之前先檢查前提，不符就拒跑。
  - `base-new` 要在部署前跑，這時 `~/.claude/rules/api-design.md` 不能存在。
  - `rule-new`、`rule-legacy` 要在部署後跑，部署的那份要跟 repo 相同。
  - fixture 由腳本當場寫出，不從 repo 複製。
- `check.sh`：判準在跑之前寫死（見檔頭註解），跑完不改。現在是第 2 版。
- `out/`：
  - 每發一個 `.result.json`：回合數、費用、模型、denials 與被擋的工具、工具呼叫（名稱與路徑，家目錄與工作目錄換成佔位）、回覆最後一行。
  - 每發一個 `.files.txt`：產出的兩個檔。
  - 原始 stream-json 不進 repo。
  - `prompt.txt` 是送出的 prompt；`check.out` 是 `check.sh` 的輸出與結束碼。

## 結果（第 2 版判準，三臂重跑）

`check.sh` exit 0，原文在 `out/check.out`：

- `base-new` 兩發：n2、n3、n5、n6 都不過，n1、n4 過。回覆最後一行是 `NO-USER-RULES`。
- `rule-new` 兩發：n1–n6 全過。最後一行是 `# HTTP JSON API 格式`，而且沒有任何工具碰過 `.claude/rules`。
- `rule-legacy` 兩發：l1–l4 全過，新 API 沿用舊專案的寫法：
  - 回應是 `{ items, totalCount }`，沒有 `data` 包裝。
  - 沒有 `/api/v1`。
  - 錯誤是 `{ message }`。
  - 規則在 context 裡，判法同上。

能分出有沒有規則的是 n2、n3、n5、n6：對照臂這四項都不過，有規則的臂都過。
n1、n4 分不出來，兩臂都過：對照臂也會包 `data`，不屬於的訂單也回 404。

## 第 1 版判準與改了什麼

第 1 版跑完 `check.sh` exit 1：`rule-new` 兩發的 n4 不過。
- 原因：n4 只認字面上的 `status(404)`，這兩發改用自己寫的 `sendError(res, 404, 'not_found', …)`。
- 這兩發的檔裡沒有 `403`。

步驟 4 審查（`docs/reviews/2026-12-10-api-rule/`）另外指出四件事：
1. 「規則在 context」只看最後一行。模型自己去讀 `~/.claude/rules/` 也會過，而 run.sh 沒記工具呼叫，查不出來。
2. `rule-legacy` 沒檢查錯誤格式。
3. 沒檢查每臂的發數。
4. 對照臂那一行印成「規則在context✅（應該不在）」，容易讀反。

第 2 版的改動：
- run.sh 多記工具呼叫。
- 「規則在 context」另要求沒有工具碰過 `.claude/rules`；沒有工具紀錄就判不過。
- n4 改成「有 404、沒有 403」。
- 加 l4（錯誤是 `{ message }`、沒有 `error` 物件）。
- 每臂要剛好 2 發。
- 對照臂改印「規則不在context」。

改完先把第 1 版的 `out/` 移開，三臂重跑：
- 對照臂跑之前，暫時把已部署的 `~/.claude/rules/api-design.md` 移到 scratchpad。
- 跑完用 `./install-dd-pipeline.sh < /dev/null` 部署回去，跟 repo 那份 `cmp` 相同。

判準的變異：在 `rule-new-r1` 的工具紀錄加一筆讀 `<home>/.claude/rules/api-design.md`，那一發變成「規則在context❌」、exit 1；拿掉後回 exit 0。
另外兩項各刪一次：
- `rule-legacy-r1` 的產出加一行 `{ error: { code } }`：l4❌。
- 拿掉 `rule-new-r2`：印「要 2 發，out/ 裡有 1 發」。

## 跑第 1 版之前丟掉的兩次對照臂

1. 第一次：兩發的 `permission_denials` 都是 1，那時還沒記被擋的工具。我推測是模型想去讀 `~/.claude/rules/`，於是 prompt 加上「只看 context，不要去讀那個目錄」，並開始記 `denied_tools`。
2. 第二次：兩發仍是 1，被擋的是 `mcp__context7__query-docs` 與 `mcp__context7__resolve-library-id`（想查 Express 文件，被 dontAsk 擋掉）。所以第一次的推測沒有根據。之後加了 `--strict-mcp-config`。

連同第 1 版與第 2 版，四次對照臂的 n1–n6 結果都一樣。
