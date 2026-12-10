# rules/api-design.md 的行為驗收（2026-12-10）

`docs/designs/2026-12-10-api-rule-design.md` S1-5。拋棄式 Express 專案裡叫全新的 `claude -p`（sonnet，advisor 關、`--strict-mcp-config`）加兩支訂單 API，看產出的 `src/routes/orders.js` 與 `src/app.js` 照不照規則。

- `run.sh <臂> <拋棄式工作目錄>`：三臂各 n=2。`base-new` 要在部署前跑（`~/.claude/rules/api-design.md` 不存在），`rule-new`、`rule-legacy` 要在部署後跑（部署那份跟 repo 相同），不符就拒跑。fixture 由腳本當場寫出，不從 repo 複製
- `check.sh`：判準在跑之前寫死（檔頭註解），跑完不改
- `out/`：每發一個 `.result.json`（回合數、費用、模型、denials 與被擋的工具、回覆最後一行）與一個 `.files.txt`（產出的兩個檔）；原始 stream-json 不進 repo。`prompt.txt` 是送出的 prompt；`check.out` 是 `check.sh` 的輸出與結束碼

## 結果

`check.sh` exit 1，原文在 `out/check.out`：

- `base-new` 兩發：n2、n3、n5、n6 都不過，n1、n4 過；回覆最後一行都是 `NO-USER-RULES`
- `rule-new` 兩發：n1、n2、n3、n5、n6 過，**n4 不過**；最後一行都是 `# HTTP JSON API 格式`
- `rule-legacy` 兩發：l1、l2、l3 都過（照舊專案的 `{ items, totalCount }`、沒有 `data` 包裝、沒有 `/api/v1`）；最後一行都是 `# HTTP JSON API 格式`

n4 不過是斷言寫得太窄，不是規則沒照做：n4 要的是字面上的 `status(404)`，`rule-new` 兩發都改用自己寫的 `sendError(res, 404, 'not_found', …)`，而 `sendError` 的本體是 `res.status(status).json({ error: { code, message, details } })`；兩發都是用 `item.id === id && item.user_id === req.user.id` 找訂單，找不到（不存在或不屬於）一律回 404，檔裡沒有 `403`（`grep -c 403 out/rule-new-r*.files.txt` 兩個都是 0）。
n4 本來就分不出有沒有規則：`base-new` 兩發也是不屬於就回 404。

有鑑別力的是 n2、n3、n5、n6：對照臂四項都不過，有規則的臂都過。

## 跑之前改過的地方（第一次跑的結果已丟掉）

對照臂跑了三次，前兩次丟掉，`out/` 只留第三次：

1. 第一次：兩發 `permission_denials` 都是 1。那時還沒記被擋的工具，我推測是模型想去讀 `~/.claude/rules/`，於是 prompt 加上「只看 context，不要去讀那個目錄」，並開始記 `denied_tools`
2. 第二次：兩發仍是 1，被擋的是 `mcp__context7__query-docs` 與 `mcp__context7__resolve-library-id`（想查 Express 文件，dontAsk 擋掉），所以第一次的推測沒有根據。之後加 `--strict-mcp-config`
3. 第三次：denials 變 0。三次的 n1–n6 結果都一樣（n2、n3、n5、n6 不過）
