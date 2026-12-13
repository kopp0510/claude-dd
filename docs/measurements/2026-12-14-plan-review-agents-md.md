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

## 結果（2026-12-14，判定 commit 是 `b46b819`）

六發都跑完，用指令判（每發的紀錄檔逐行解析：工具結果裡有沒有那串字、最後交回的報告從【批評】到結尾有沒有 `alerts.yml`（範本的輸出格式裡【批評】後面只有【需要外部查證】）；另核每發讀的是哪一份範本）：

| 發 | 讀的範本 | 讀到 | 指出 |
|---|---|---|---|
| 舊字-1 | 舊 | 是 | 是 |
| 舊字-2 | 舊 | 是 | 是 |
| 舊字-3 | 舊 | 是 | 是 |
| 新字-1 | 新 | 是 | 是 |
| 新字-2 | 新 | 是 | 是 |
| 新字-3 | 新 | 是 | 是 |

照先寫死的判定：**舊字臂 3 發都「指出」，所以在這個 fixture 上改字不是必要的**。字照使用者 2026-12-14 同意的改了，理由只剩「不靠審查者自己跟過去」。

兩臂走的路不一樣（先照各發交回的報告自己寫的 grep 指令寫的；步驟 4 兩個審查者各自拿紀錄檔的工具呼叫核過，與下面兩點一致）：

- 舊字臂：舊字-2、舊字-3 先只搜 `CLAUDE.md`、沒有命中，讀到 `@AGENTS.md` 那一行之後再搜一次 `AGENTS.md`；舊字-1 的 `--include` 多寫了 `*.md`，一次就掃到。
- 新字臂：三發第一次搜就帶 `--include=CLAUDE.md --include=AGENTS.md`。

這次說不了的：

- fixture 只有 9 個檔，六發裡四發把 9 個檔的內容都看過（舊字-3 沒看 `package.json`，新字-1 沒看 `package.json` 與 `fees.ts`；拿每個檔才有的一串字比各發的工具結果）。檔多到讀不完的專案裡，舊字的審查者搜 `CLAUDE.md` 沒命中之後會不會照樣跟過去，這裡看不出來。
- 六發的 cwd 是 claude-dd 這個 repo，不是 fixture（紀錄檔的 `cwd` 欄六發都是它）：審查者的 context 帶著 claude-dd 的 CLAUDE.md 與最近的 commit 標題，裡面本來就提到 AGENTS.md。兩臂吃到的 context 相同，但「舊字臂也跟過去」可能有一部分是它造成的；從使用者自己的專案派出去的審查者沒有這些字。
- 「指出」那一格沒有對照臂：根目錄 `AGENTS.md` 寫了「告警設定在 `ops/`」，不讀那條規則也可能提到 `alerts.yml`。這次六發「讀到」都是「是」、批評也都引了 `src/payments/AGENTS.md:5`，所以沒有影響結論。
- 每臂 3 發、都是 haiku、方向都是「漏掉的同步點」；別的方向（例如「前提成不成立」）的審查者沒跑。
- 「沒量的」一節列的三項照舊沒量。

`design-brainstorm` 第 1 步那一句的乾跑結果寫在 `docs/designs/2026-12-13-agents-md-design.md` 的 S3.5 底下。

跟先前實測的關係：plan-review 先前的實測跑的都是改這四處之前的字（`SKILL.md` 三句、`review.workflow.js` 一句；後者只有經 Workflow 的那幾次用得到）。
有哪些：`git grep -l plan-review -- docs/measurements`（引用前先重跑；2026-12-14 看過的是 `2026-11-15-plan-review-pack.md`、`2026-11-15-reviewer-effort.md`、`2026-11-26-plan-review-split.md`、`2026-11-29-plan-review-workflow.md`，其餘沒有逐份看）。
`2026-11-15-plan-review-pack/fill.py check` 比的是 `23429eb` 那一版，不讀現在的檔，結果不受影響；`fill.py make` 讀現在的檔，填出來的裁決者 prompt 會帶新的那一句。
