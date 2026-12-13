# S3 步驟 4 跳過申報

範圍：`git diff a300f57 HEAD`：`agents/code-reviewer.md`（Work Order 第 1 步加 7 行）、`agents/LICENSE.txt`、`CHANGELOG.md`、設計文件的進度表。

理由：這一段沒有程式碼，改的是 agent 指令的文字與它的授權紀錄；位置與措辭在動手前過了三輪 plan-review。照 `skills/dd-loop/SKILL.md`「這一段沒有人工寫的程式碼就不要派 agent」改成自己逐條核對。

## 逐條核對

- 行數：`wc -l agents/code-reviewer.md` 回 126，`agents/LICENSE.txt` 寫 126。
- 與官方兩份的相同行數：`agents/LICENSE.txt` 開頭的兩條 `grep -cxFf` 重跑回 12 與 11，跟檔裡寫的一樣；官方兩份仍是 56 行與 46 行。比對用的本機副本 `.gcs-sha` 已不是 2026-11-26 那個值，新值寫進檔裡。
- 新段落放「Work Order」：`agents/LICENSE.txt` 把這一節列在「與官方兩份都不同的地方」，沒有動到它說與官方相同的「Review Scope」「Core Review Responsibilities」。
- 五種動作的出處：agent-skills（commit `57d90c8`）`skills/constraint-driven-development/SKILL.md` L215–219 逐項對上（S2-SKIP.md 同一條）。
- 與同檔 Severity 節的 bar 不衝突：新段落寫了失敗情境怎麼寫（這次 diff 之後哪一種錯不再被攔下或看見）並要求附行號。
- 改動說明：檔案開頭的 Apache-2.0 改動 Notice 還在（`grep -n Notice agents/code-reviewer.md`）。
- `bash tests/test-install.sh` exit 0、77 個 ✅。

## 沒做的

- 沒有跑新舊兩版的 A/B（使用者 2026-12-13 在決策題 2 選只做規則行為驗收）：審查者會不會多抓到、會不會多誤報沒量過，CHANGELOG 已寫明。
