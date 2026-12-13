# skills/plan-review

`SKILL.md` 第 2 步的主路線是主對話用 Workflow 工具的 `name: "plan-review"` 跑 `review.workflow.js`；退路是 `SKILL.md` 寫的 Agent 裁決者。
設計與實測：`docs/designs/2026-11-29-plan-review-workflow-design.md`、`docs/measurements/2026-11-29-plan-review-workflow.md`。

## review.workflow.js

部署兩份：整個 skill 目錄 `cp -r` 到 `~/.claude/skills/plan-review/`，另外 `install_skill_workflows()` 把它複製成使用者層 workflows 目錄的 `plan-review.review.workflow.js`（skill 目錄裡每個 `*.workflow.js` 都這樣放，檔名前面加 skill 名）。
主對話叫的是後者：`name` 認腳本的 `meta.name`、不認檔名（2026-11-30 實測），`scriptPath` 叫 skills 底下那份會被拒（`claude -p` 裡連複製到 scratchpad 的副本也拒；互動 session 收下 scratchpad 的副本，條件沒查清）。改 `meta.name` 要連 `SKILL.md` 第 2 步一起改。流程：
檢查 args → 平行派 haiku 審查者（Review）→ 一個 opus 做讀檔檢查（Check，`schema` 回每個代號過不過）→ 沒過的重派一次、代號加 `b` → 有效不足 3 個補派新代號一次 →
仍不足 3 個就不派裁決者、回 `無法判定` → 一個 opus 裁決者（Judge）查證、下結論。腳本只 `return` 裁決報告字串，審查者報告不進主對話（在 workflow 的 `journal.jsonl`）。

args 欄位（主對話照 `SKILL.md` 第 2 步填）：

- `pack`：審查包的絕對路徑；`lines`：它的行數（`wc -l`）
- `round`：輪次（`1`、`2`、`3`、`3C`），補派的新代號用 `輪<round>-R<n>`
- `root`：專案根目錄的絕對路徑
- `skill`：部署後 `SKILL.md` 的絕對路徑，三種 agent 都去讀它的某一段
- `reviewers`：`[{ code, direction }]`，主對話照裁決者範本【第一步】的人數與方向規則算好（超過 6 個時相鄰的段已經併好）

缺欄位、`reviewers` 不是陣列或超過 6 個 → 不派任何 agent，回 `【結論】無法判定（args 不合法：…）`；少於 3 個 → 補成方向「全面」。

## 維護規則

- 審查者範本、讀檔檢查、查證與結論的文字**只在 `SKILL.md` 一處**。`review.workflow.js` 只填欄位，叫 agent 去讀 `SKILL.md` 的哪一段（用段落標題定位：【審查者範本】到「（審查者範本到此結束）」、【第二步：查證】的第一段、「再對**每一條**批評做對抗驗證」那一行到【最終報告格式】結尾、外加【審查者範本】裡「三個都符合才是重大」到「其他都是小事」那一條）。
  改了這幾個標題或起訖句，`review.workflow.js` 裡引用它們的字串要一起改：`grep -n '【\|「' skills/plan-review/review.workflow.js`
- 講「專案規則在哪」的句子有四處，都點名 `CLAUDE.md` 與 `AGENTS.md` 兩個檔名（2026-12-14；已經轉成 AGENTS.md 的專案，各層 `CLAUDE.md` 只有一行 `@AGENTS.md`）：`SKILL.md` 裁決者範本一句、【審查者範本】兩句、`review.workflow.js` 給裁決者的一句。
  改其中一處的字，另外三處一起看：`grep -n 'AGENTS\.md' skills/plan-review/SKILL.md skills/plan-review/review.workflow.js`。實測只量了【審查者範本】那兩句（`docs/measurements/2026-12-14-plan-review-agents-md.md`）
- 驗語法：腳本有頂層 `return`，`node --check` 不能直接跑。包成 async 函式再查：
  `sed -e 's/^export const meta/const meta/' skills/plan-review/review.workflow.js | { echo '(async () => {'; cat; echo '})'; } > <scratchpad>/wf-check.js && node --check <scratchpad>/wf-check.js`
- 腳本裡不能用 `Date.now()`、`Math.random()`、檔案系統（Workflow 工具的限制）
- `SKILL.md` 與腳本註解指到本檔時寫 `AGENTS.md`（2026-12-14 這個 repo 的記憶檔轉換之後；部署到使用者層 skills 目錄的是整個目錄，同目錄那份一行的 `CLAUDE.md` 也在）
