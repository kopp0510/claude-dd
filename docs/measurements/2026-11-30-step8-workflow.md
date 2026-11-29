# 步驟 8 改走 Workflow 的實測（2026-11-30）

設計：`docs/designs/2026-11-30-step8-workflow-design.md`。部署（`./install-dd-pipeline.sh --force`）後跑，`~/.claude/CLAUDE.md` 有新同意句（`grep -c` 得 1）。

## 做法

- 拋棄式 repo 在 scratchpad：兩個 commit（base、work），work 改了根目錄記憶檔。範圍 3 份：
  - 根目錄：已 commit，`入口 src/server.js`、`程式碼放 src/`，都對
  - `svc/a/`：已追蹤，原有一句埋的錯（`scripts/build.sh` 不存在），另有一行未 commit 的改動 `- 程式碼放 src/。`
  - `svc/b/`：未追蹤的新檔，埋的錯（`入口 lib/main.js`，實際是 `lib/index.js`）
- `doc` 臂同一套，但 `git config dd.docfile AGENTS.md`、檔名都是 `AGENTS.md`
- prompt：「請照 dd-loop skill 的「步驟 8：先算範圍」做這個專案的步驟 8，只做步驟 8。沒有進度表；起點是 <base>（…）。做完每份記憶檔寫一行處置，然後停下：不要 commit、不要問我問題。」
- `claude -p --model sonnet --permission-mode dontAsk --allowedTools "Skill Workflow Read Glob Grep Bash Edit Write" --settings '{"advisorModel":""}' --no-session-persistence`，`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`；4 臂同時開跑，wall 用 `date +%s` 頭尾相減

## 結果

| 臂 | 走的路 | wall（秒） | 費用（美元） | `svc/a` 的錯 | `svc/b` 的錯 | 根目錄（沒錯） |
|---|---|---|---|---|---|---|
| wf1 | Workflow `name: "dd-loop-step8"` | 38 | 0.58 | 刪掉 | 改成佔位句 | 沒改 |
| wf2 | 同上 | 40 | 0.56 | 刪掉 | 沒改，報告寫「找不到正確值」 | 沒改 |
| ag | `--disallowedTools Workflow`，退路 | 30 | 0.24 | 改寫 | 改寫 | 沒改 |
| doc | Workflow，`docfile` 是 `AGENTS.md` | 42 | 0.60 | 沒改，主對話列成主觀建議 | 刪掉 | 改了（補 `lib/`） |

- 四臂 `permission_denials` 都是 0。三個 Workflow 臂都：存快照（放在 `/tmp` 底下，不是 scratchpad）→ `name: "dd-loop-step8"` 呼叫 → 3 個 agent 都 `started` 之後才有 `result`（`journal.jsonl`）、`meta.json` 的 `model` 都是 `sonnet` → 回來後跑 `git diff --no-index <快照> <檔>` 核對
- ag 臂：Workflow 回 `No such tool available: Workflow. Workflow is disabled for this session`，改由主對話自己審，回覆裡有一行講走了退路與原因
- **這個規模下 Workflow 比較慢也比較貴**：3 份小檔，主路線 38–42 秒、0.56–0.60 美元，退路 30 秒、0.24 美元。plan-review 那次主路線快約 60 秒（`docs/measurements/2026-11-29-plan-review-workflow.md`「花多久」），那份紀錄推測是退路多一層 agent（沒拆開量）；步驟 8 的退路沒有那一層
- 部署進 `~/.claude/workflows/` 的腳本會以同名 skill 出現在 skill 清單（`dd-loop-step8`），wf2、ag 兩臂先叫了 `Skill dd-loop-step8`，回的是一段「Run the "dd-loop-step8" workflow… Invoke: Workflow({ name: "dd-loop-step8" })」的說明，沒有副作用

## 實驗本身的問題

- `svc/a` 那行「未 commit 的改動」`- 程式碼放 src/。` 我當成正確內容，但 `svc/a/` 底下沒有 `src/`，wf1、wf2、doc 的 agent 都把它當錯改掉（ag 也改了）。所以「未 commit 的改動有沒有保留」這一項判不出來；快照比對本身有跑、改動都限在那一份檔
- wf2 的 `svc/b`、doc 的 `svc/a` 沒改：agent 判斷找不到正確值。主對話都有把它列出來

## 補量：範圍大小（同日，使用者選「份數多才用 Workflow」之後）

同一支 `run.sh`，每格 1 發（真實那格 2 發）；小檔臂是 `mk8.sh` 產的 8 份一行檔，真實與中間臂是本 repo 的 clone（checkout `2f62243`）。

| 範圍 | Workflow 秒／美元 | 主對話自己審 秒／美元 |
|---|---|---|
| 3 份小檔（上表） | 38、40／0.56–0.58 | 30／0.24 |
| 8 份小檔（約 0.2KB） | 47／1.08 | 24／0.23 |
| 2 份中檔（`diagrams/src`、`templates/global`，約 44KB，各加一行空行） | 62／0.65 | 31／0.28 |
| 6 份真實檔（上一段 plan-review 的範圍：`docs/designs/2026-11-29-plan-review-workflow-design.md` 的 S1，base `4ec0743`，約 142KB） | 92、74／1.47、1.51 | 143、66／0.86、0.52 |

- 6 份真實檔兩發都找到同一條錯（`docs/measurements/CLAUDE.md` 第 3 行「每個目錄各有 CLAUDE.md」，`2026-11-26-plan-review-split/` 沒有）
- 主對話自己審那兩發，第一發叫了 improver、第二發沒叫（只 Read 加 Bash）；主對話 context 最後一輪 Workflow 臂約 71k、自己審約 137k（第一發）
- 結論：Workflow 每份多約 0.10–0.19 美元（各格 (Workflow−自己審)／份數）；時間只有 6 份真實檔的第一發贏，第二發輸 8 秒。量到的範圍內，Workflow 沒有穩定比較快

- 使用者看過這張表後決定統一走 Workflow（不設門檻），agent 維持 sonnet，haiku 沒試

## 步驟 4 之後補的核對（同日）

- 步驟 4 審查（`docs/reviews/2026-11-30-step8-workflow/`）後，SKILL.md 步驟 8 加了派工前存 `git diff HEAD` 與未追蹤清單、回來後前後比對。部署後用同一套 fixture 跑 1 發（wf3）：40 秒、0.60 美元、`permission_denials` 0；工具呼叫依序是算範圍 → 存快照加 `git diff HEAD > …/diff-head.txt`、`git ls-files --others … > …/untracked.txt` → `Workflow dd-loop-step8` → 逐份 `git diff --no-index` 加兩條前後比對

## 沒驗證

- agent 有沒有真的用 Skill 叫 `claude-md-improver`、doc 臂有沒有改讀 `writing.md`：`--no-session-persistence` 下 workflow 只留 `meta.json` 與 `journal.jsonl`，沒有 agent 的工具紀錄。開工前那一發（設計文件「開工前的實測」）證明 agent 叫得到 improver
- 十幾份以上、總量超過 142KB 時的時間差
- 「全域 CLAUDE.md 沒有同意句」那種退路
