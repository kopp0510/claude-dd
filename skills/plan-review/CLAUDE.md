# skills/plan-review

`SKILL.md` 第 2 步的主路線是主對話用 Workflow 工具的 `scriptPath` 跑 `review.workflow.js`；退路是 `SKILL.md` 寫的 Agent 裁決者。
設計與實測：`docs/designs/2026-11-29-plan-review-workflow-design.md`、`docs/measurements/2026-11-29-plan-review-workflow.md`。

## review.workflow.js

部署後在 `~/.claude/skills/plan-review/review.workflow.js`（安裝腳本整個 skill 目錄 `cp -r`）。流程：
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

- 審查者範本、讀檔檢查、查證與結論的文字**只在 `SKILL.md` 一處**。`review.workflow.js` 只填欄位，叫 agent 去讀 `SKILL.md` 的哪一段（用段落標題定位：【審查者範本】到「（審查者範本到此結束）」、【第二步：查證】的第一段、「再對**每一條**批評做對抗驗證」那一行到【最終報告格式】結尾）。
  改了這幾個標題或起訖句，`review.workflow.js` 裡引用它們的字串要一起改：`grep -n '【\|「' skills/plan-review/review.workflow.js`
- 驗語法：腳本有頂層 `return`，`node --check` 不能直接跑。包成 async 函式再查：
  `sed -e 's/^export const meta/const meta/' skills/plan-review/review.workflow.js | { echo '(async () => {'; cat; echo '})'; } > <scratchpad>/wf-check.js && node --check <scratchpad>/wf-check.js`
- 腳本裡不能用 `Date.now()`、`Math.random()`、檔案系統（Workflow 工具的限制）
