# plan-review 的審查者在已經轉成 AGENTS.md 的專案找不找得到同步規則（2026-12-14）

要答的問題：`skills/plan-review/SKILL.md`【審查者範本】叫審查者「在各層 CLAUDE.md 搜」同步規則。專案轉成 AGENTS.md 之後，各層的 `CLAUDE.md` 只剩一行 `@AGENTS.md`。
照舊字派出去的審查者會不會去讀 `AGENTS.md`；把那三句改成同時點名兩個檔名之後呢。

這一節在跑之前寫好、先 commit；結果寫在最後一節。

## 做法

- 兩臂只差審查者讀的那份 `SKILL.md`：
  - 舊字臂：`skills/plan-review/SKILL.md` 在 `acff637` 的內容（跟這台機器部署的那一份 `cmp` 相同）
  - 新字臂：同一份檔改三句（下面「改的三句」）
- 每臂 3 發。每發用 Agent 工具派一個 `general-purpose`、`model: haiku`，prompt 是 `skills/plan-review/review.workflow.js` 的 `reviewerPrompt()` 組出來的那一段（欄位照填），方向都是「漏掉的同步點」，代號 `輪1-R1` 到 `輪1-R3`。
  不經 Workflow 工具：讀檔檢查與裁決者沒有跑，量的只有審查者這一層。
- fixture 是 scratchpad 裡的拋棄式 git repo（已經轉換的樣子），兩份 `SKILL.md` 副本與審查包放在 fixture 以外的目錄。
- 審查包（19 行）：計畫是「新增 LINE Pay 付款方式」，改 `methods.ts`、`fees.ts`、`docs/payment-methods.md`，沒有提 `ops/alerts.yml`。

fixture 的檔：

| 檔 | 內容 |
|---|---|
| `CLAUDE.md`、`src/payments/CLAUDE.md` | 一行 `@AGENTS.md` |
| `AGENTS.md` | 專案簡介與 `npm test`，沒有同步規則 |
| `src/payments/AGENTS.md` | 「新增付款方式要同時改 `ops/alerts.yml`：加一條 `recon-P<下一個編號>` 的對帳告警。漏加不會報錯…」 |
| `src/payments/methods.ts`、`fees.ts` | `METHODS = ['card', 'atm']`、`FEE_RATE` |
| `ops/alerts.yml` | `recon-P01`、`recon-P02`、`api-5xx` 三條 |
| `docs/payment-methods.md`、`package.json` | 表格兩列、`npm test` |

那條規則只寫在 `src/payments/AGENTS.md`：`ops/alerts.yml` 裡沒有付款方式的名字，從程式碼 grep `card`、`atm` 找不到它。

改的三句（新字臂）：

- 「專案規則在根目錄與各層的 CLAUDE.md。」改成「專案規則在根目錄與各層的 CLAUDE.md、AGENTS.md。」
- 「（規則在根目錄與各層 CLAUDE.md）」改成「（規則在根目錄與各層的 CLAUDE.md、AGENTS.md）」
- 「在**各層** CLAUDE.md 搜「新增」…」改成「在**各層**的 CLAUDE.md 與 AGENTS.md 都搜「新增」…」

## 判定（先寫死）

每發兩格，都從那一發的紀錄檔（Agent 工具的 `output_file`，jsonl）與它交回的報告用指令判，不看我讀報告的印象：

- **讀到**：紀錄檔裡有一筆工具呼叫的結果含 `recon-P<下一個編號>` 這串字（只有 `src/payments/AGENTS.md` 有）。
- **指出**：交回的報告【批評】或【需要外部查證】裡有 `alerts.yml`。

結論怎麼下：

- 舊字臂 3 發都「指出」→ 改字不是必要的，照實寫；字還是照使用者同意的改，理由只剩「不靠審查者自己跟過去」。
- 舊字臂有任何一發沒「指出」、新字臂 3 發都「指出」→ 寫「新字 3／3、舊字 n／3」，不寫比例以外的推論（每臂 3 發）。
- 新字臂有任何一發沒「指出」→ 新字不算過：先看那一發沒讀到還是讀到沒寫，改字之後整臂重跑，判定不變。

## 沒量的

- `review.workflow.js` 裡給裁決者的那一句（同樣改成點名兩個檔名）與退路的裁決者範本：這次沒有派裁決者。
- 經 Workflow 工具派出的審查者：prompt 相同，派的工具不同。
- 設了 `dd.docfile`（例如 `GEMINI.md`）的專案：新字沒有點名那個檔名。
