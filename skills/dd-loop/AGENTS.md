# skills/dd-loop

`SKILL.md` 是 8 步迴圈各步的做法細則；`lessons.md`、`writing.md` 是全域 §3.9、§3.10 指路要讀的兩份判準。

## step8.workflow.js

步驟 8 的主路線：`SKILL.md`「步驟 8：先算範圍」叫主對話用 Workflow 工具的 `name: "dd-loop-step8"` 跑它；退路是主對話自己用 improver 審。
部署兩份：整個 skill 目錄 `cp -r` 到 `~/.claude/skills/dd-loop/`，另外 `install_skill_workflows()` 複製成使用者層 workflows 目錄的 `dd-loop.step8.workflow.js`。
`name` 認的是腳本的 `meta.name`，改它要連 `SKILL.md` 一起改。設計與實測：`docs/designs/2026-11-30-step8-workflow-design.md`。

args 欄位（主對話照 `SKILL.md` 步驟 8 填）：

- `root`：專案根目錄的絕對路徑
- `files`：步驟 8 算出來的範圍，相對於 `root` 的路徑陣列
- `docfile`：記憶檔名（gate 的 `--docfile` 印的那個：設了 `dd.docfile` 就是它，已經轉成 AGENTS.md 的專案是 `AGENTS.md`，其餘是 `CLAUDE.md`；取法在 `SKILL.md`「步驟 8：先算範圍」）。是 `CLAUDE.md` 時 agent 叫 improver；不是時改讀 `writing.md` 照判準審

缺欄位、`files` 不是非空陣列 → 不派 agent，回 `【步驟 8】無法執行（args 不合法：…）`。每份一個 sonnet agent，只准改自己那一份；某份回 `null` 時那一段寫「沒交回」。

## 維護規則

- 驗語法：腳本有頂層 `return`，`node --check` 不能直接跑。包成 async 函式再查：
  `sed -e 's/^export const meta/const meta/' skills/dd-loop/step8.workflow.js | { echo '(async () => {'; cat; echo '})'; } > <scratchpad>/wf-check.js && node --check <scratchpad>/wf-check.js`
- 腳本裡不能用 `Date.now()`、`Math.random()`、檔案系統（Workflow 工具的限制）
- `SKILL.md` 與腳本註解指到本檔時寫 `AGENTS.md`（2026-12-14 這個 repo 的記憶檔轉換之後；部署到使用者層 skills 目錄的是整個目錄，同目錄那份一行的 `CLAUDE.md` 也在）
