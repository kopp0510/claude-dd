# 迴圈步驟 8 改用 Workflow 工具派 agent

一段（S1）：沒有 task 工具，照全域 §4.4 用進度表記進度。

## 來源

使用者的話（2026-11-30）：

- 問「還有一個地方能改 worktree?」（指 Workflow），我列了步驟 8 與新增 skill 的乾跑，建議步驟 8
- 「但省下的是時間對吧?」→ 量了 plan-review 兩條路各 2 發：Workflow 86、89 秒，Agent 退路 145、148 秒（`docs/measurements/2026-11-29-plan-review-workflow.md`「花多久」）
- 「那步驟 8 也改成 Workflow」
- 實測後（`docs/measurements/2026-11-30-step8-workflow.md`）Workflow 沒有穩定比較快、每份多約 0.10–0.19 美元，主對話 context 少一半（只量到 1 發：71k 對 137k）。使用者問了 context 污染、速度、時間、量大這幾項後，決定統一走 Workflow，agent 維持 sonnet（使用者決定，2026-11-30）

## 開工前的實測（2026-11-30，`claude -p`，sonnet，1 發）

- Workflow 派的 general-purpose agent 能用 Skill 工具叫 `claude-md-management:claude-md-improver`，只審指定的那一份、照指示把可驗證的錯直接改掉（埋的 `src/app.js` 改回 `src/server.js`）、主觀建議只列出。整發 26 秒
- 拋棄式目錄：scratchpad 的 `s8probe/`（demo 專案加一條埋的錯）

## 計畫

計畫經 plan-review（Workflow 主路線）審 2 輪：第 1 輪不通過（1 條重大：`git diff` 核對對未 commit 的檔失準，改成快照比對），第 2 輪通過；兩輪的小事都已併進下面。

目標：步驟 8 的審查從主對話移到平行的 agent，一份 CLAUDE.md 一個，省時間、審查過程不進主對話。
預估 1 個功能段落（一圈 8 步迴圈）。

## 做法

1. 新增 `skills/dd-loop/step8.workflow.js`（`meta.name: 'dd-loop-step8'`；`install_skill_workflows()` 已經會掃每個 skill 的 `*.workflow.js`，部署成 `~/.claude/workflows/dd-loop.step8.workflow.js`，不改安裝腳本）
   - args：`{ root, files: [相對路徑…], docfile }`。缺欄位、`files` 不是非空陣列 → 不派 agent，回 `【步驟 8】無法執行（args 不合法：…）`
   - `parallel()` 每份一個 `agent()`，`agentType: 'general-purpose'`、`model: 'sonnet'`（開工前實測就是 sonnet；不寫的話主 session 是 opus 時就是 N 個 opus）
   - prompt：`docfile` 是 `CLAUDE.md` 時，用 Skill 工具叫 `claude-md-management:claude-md-improver`、只審這一份、不要 find 全部；Phase 4 的確認改成「實跑驗證得出來的錯（指令、檔名、數量、路徑與實際不符）直接改這一份，主觀建議不改、只列出」；只准改這一份。`docfile` 不是 `CLAUDE.md` 時，不叫 improver，先 Read `~/.claude/skills/dd-loop/writing.md` 照那些判準逐份審，同樣的改法
   - 交回格式：第一行「改了 N 處／沒改」，接著每處改了什麼與驗證用的指令輸出，再列主觀建議
   - `return` 把每份的報告用 `<<<路徑>>>` 分隔接起來；某份回 `null` 或空字串就寫「沒交回」
   - 同批新增 `skills/dd-loop/CLAUDE.md`（.js 在 gate 的 CODE_EXT 裡）：腳本用途、args、驗語法的做法
2. 改 `skills/dd-loop/SKILL.md`「步驟 8：先算範圍」：算出範圍後，先把每份複製到 scratchpad 當快照（範圍常含步驟 7 剛寫、還沒 commit 的檔，`git diff` 對未追蹤檔回空、對已改未 commit 的檔會混進步驟 7 的改動），再走主路線：Workflow 工具 `name: "dd-loop-step8"`、args 照上面填；等完成通知，不自己先審
   - 回來後主對話逐份跑 `git diff --no-index <快照> <檔>` 核對 agent 的改動（agent 自述不算），錯的那處改回快照裡的內容。判準：每處改動都在那一份檔裡、而且主對話重跑 agent 交回的驗證指令對得上；對不上、或改到別的檔，整處改回；有「沒交回」的那份由主對話自己照舊法審
   - 主觀建議照現行「提一次就好，不動手」
   - 退路（照步驟 4 那四種情況，外加 `Workflow "dd-loop-step8" not found`）→ 照現行做法主對話自己用 improver 審，最後一則訊息一行告知走了退路與原因
   - 「記憶檔名不是 CLAUDE.md 時不要用它」那句保留給退路，主路線由腳本的 `docfile` 分支處理
3. 同意句擴大（行號不寫，以 grep 為準）：全域模板 §7.4「使用者同意步驟 4 與 plan-review 用 Workflow 工具派審查者」改成「使用者同意步驟 4、8 與 plan-review 用 Workflow 工具派 agent」（使用者這輪要求步驟 8 改用 Workflow）。照根目錄 CLAUDE.md「安裝 / 更新」那段，`git grep -n '使用者同意步驟 4 與 plan-review 用 Workflow' -- . ':!docs'` 列出的每一處一起改（CHANGELOG 已發布區塊不動、未發布那條照新句改），兩份 README 的改寫說法另外看（README.md:126 等）；根目錄 CLAUDE.md 那段的 grep 指令也改成新句
4. 測試：`tests/test-install.sh` 加一條 `cmp -s skills/dd-loop/step8.workflow.js "$SANDBOX/.claude/workflows/dd-loop.step8.workflow.js"`，uninstall 那段加一條它被刪掉；`tests/CLAUDE.md` 同步
5. 其他同步：CHANGELOG `## 未發布` 加一條；兩份 README 的「不編號步驟」那句改成「每個 skill 附帶的 Workflow 腳本（plan-review、dd-loop）」；README 迴圈第 8 步那行、`diagrams/src/gen_loop.py` 的「improver 審那幾份」、`templates/global/CLAUDE.md` §3.9 步驟 8、`commands/dd-init.md` 蓋章區塊與 `scripts/dd-init-upgrade.sh` 的「用 claude-md-improver」都仍成立（主路線也是 improver 在審），不改；蓋章區塊沒動，不跳 `dd-loop-rev`。根目錄 CLAUDE.md「觸發時機」要巡的兩份 README「核心工作法」迴圈段與 task-planner 段、`DD_PIPELINE_ARCHITECTURE.md`「核心工作法」已巡過：都沒寫步驟 8 由誰派，仍成立。CHANGELOG 那條補一句：沒更新全域模板的人，步驟 8 會走退路並收到告知，把 §7.4 改成新句才會走 Workflow

## 驗證

1. `node --check`（照 `skills/plan-review/CLAUDE.md` 的包法）；`shellcheck`；`tests/test-install.sh` 全綠
2. 部署後在拋棄式 repo（3 份 CLAUDE.md：1 份未追蹤的新檔埋 1 條錯、1 份已追蹤且帶未 commit 改動的檔埋 1 條錯、1 份已 commit 沒錯）用 `claude -p` 叫主對話照 dd-loop 步驟 8 做，2 發：判定 Workflow 用 `name: "dd-loop-step8"` 呼叫、3 個 agent 都起跑後才有結果（`journal.jsonl`）、兩條錯都被改掉、沒錯那份跟快照比無差異、帶未 commit 改動那份原有的改動還在、主對話有跑 `git diff --no-index` 核對
3. 同一個 repo 用 `--disallowedTools Workflow` 跑 1 發退路：照舊法審完、有一行告知；記 wall 時間跟主路線比
4. `docfile` 分支：設 `git config dd.docfile AGENTS.md` 的 repo 跑 1 發主路線，確認 agent 沒叫 improver、改到埋的錯
5. 照根目錄 CLAUDE.md「新增 Skill 步驟」3 乾跑改寫後的 dd-loop 步驟 8 那段
6. 既有 `tests/` 四支全跑

## 進度表

| ID | 段落 | 狀態 | 依賴 | 驗收（步驟 5 要看到什麼） | commits |
|---|---|---|---|---|---|
| S1 | 步驟 8 改走 Workflow | DONE | — | 計畫「驗證」1–6 都過 | 2f62243..5fce835 |

- 狀態只有 `TODO`、`IN_PROGRESS`、`BLOCKED`、`DONE`；同一時間最多一段 `IN_PROGRESS`
- 標 `DONE`：步驟 3–8 全部跑完才標；commits 欄補上終點，跟步驟 7、8 的 commit 一起送，7、8 都沒改檔就單獨開一個 docs commit。標到表上每段都 `DONE` 的那個 commit，刪掉根目錄 CLAUDE.md 的指路那段
- 接手：`IN_PROGRESS` 那段就是目前這段。拿「段落與小任務」的清單對 `git log --oneline <表上這段的起點>..HEAD` 裡結尾帶 `（S1-` 的 commit
- 每列一行，細節寫進 commit 訊息

## 段落與小任務

### S1

- S1-1：`skills/dd-loop/step8.workflow.js` 與 `skills/dd-loop/CLAUDE.md`；驗 `node --check`；`feat: 步驟 8 的 Workflow 腳本（S1-1）`
- S1-2：`skills/dd-loop/SKILL.md` 步驟 8 改主路線與退路；`feat: 步驟 8 改用 Workflow 派 agent（S1-2）`
- S1-3：同意句擴大與引用處、README、CHANGELOG；`docs: 同意句涵蓋步驟 8（S1-3）`
- S1-4：`tests/test-install.sh`、`tests/CLAUDE.md`；跑測試；`test: 驗 dd-loop 的 workflow 部署與移除（S1-4）`
- S1-5：先 Read `docs/measurements/CLAUDE.md` 整份；`claude -p` 用 `--permission-mode dontAsk --allowedTools "Skill Workflow Read Glob Grep Bash Edit Write"`、`--settings '{"advisorModel":""}'`，跑完確認 `permission_denials` 是空的；部署時更新全域 CLAUDE.md（`--force`），`grep` `~/.claude/CLAUDE.md` 確認新同意句在了，再跑驗證 2–5，結果寫進 `docs/measurements/2026-11-30-step8-workflow.md`；`docs: 記步驟 8 Workflow 實測（S1-5）`

步驟 3：code-simplifier 沒改。步驟 4：Workflow 派 3 個 code-reviewer（1 opus），採納 7 條 Important，修在 a1c7ce9，報告在 `docs/reviews/2026-11-30-step8-workflow/`。步驟 5：四支測試重跑全綠，新加的前後比對用 `claude -p` 實跑 1 發照做。步驟 7：5fce835。步驟 8：用新的 `dd-loop-step8` 審 5 份，都沒改，跟快照與派工前的 `git diff HEAD`、未追蹤清單比過都沒有差異
