# S4 查證（主對話）

## 派工

- 範圍：`git diff c6dd152 HEAD`（派工當下 HEAD 是 `a587bbb`），加一處還沒 commit 的設計文件補句。材料檔 `<scratchpad>/s4-diff.txt` 1897 行：轉換本身（31 份搬動）只附核對結果，記憶檔只附「舊 `CLAUDE.md` 對新 `AGENTS.md`」的內容差異，另附四份整檔與已跑過的驗證輸出。
- 用 Workflow 工具平行派三個 `code-reviewer`，數量照下限 3：這一段的人工判斷分三塊（實驗與測試證明了什麼、改得全不全、文件宣稱與專案規則），一塊一個。
- 字母照回來的順序：a 是派工代號 A（指定 opus，負責實驗與測試那一塊），b 是代號 C、c 是代號 B（兩個都沒指定 model，`agent-*.meta.json` 記的是 `claude-sonnet-5-5`）。三份都完整交回，沒有補派。
- 步驟 3（code-simplifier）與步驟 4 同時跑，回報「沒改」，工作區在它前後沒有程式檔的差異。

## 發現

- 沒有 Critical。Important：a 3 條、b 5 條、c 6 條。
- 三份都指到的：`DD_PIPELINE_ARCHITECTURE.md` CI 防線表右欄還寫舊的 step 名。
- b、c 都指到的：架構文件「核心工作法」那句載入宣稱沒帶限制；量測紀錄裡指到同層一行檔的指標。
- a 獨有的：限制句把 `claude -p` 的結果寫成所有 session（而官方文件說拒絕批准之後不再問）；根目錄 `CLAUDE.md` 的大小在 gate 沒跑的 commit 上沒有東西量。
- b 獨有的：`commands/dd-agents.md` 完成訊息沒講限制；`docs/measurements/AGENTS.md` 一句條件寫寬了；設計文件「兩份都載入」與 R 臂 2／3 對不上。
- c 獨有的：`skills/security-audit/AGENTS.md` 的更新步驟會刪掉自己；根目錄 `AGENTS.md` 引的 `ck` 標籤；`self-improving-agent` 兩份檔與實驗目錄裡的指標。
- 主對話自己掃的：誰在讀名叫 `CLAUDE.md` 的 repo 檔內容（`.github`、`scripts`、安裝腳本），只有 gate 的 `git cat-file blob HEAD:CLAUDE.md | is_stub`，那是判 stub 用的，不用改。

## 處置

- 採納 13 條裡的全部或一部分，逐條寫在 `S4-a.md`、`S4-b.md`、`S4-c.md` 的「處置」；駁回的是 b 第 2 條裡的第 3、4 處。改的都是文件，程式沒動。
- 查證時讀的原文：`skills/security-audit/AGENTS.md`「從上游更新」那幾行、根目錄 `AGENTS.md` 那兩句、架構文件那兩句、`grep -n 'CLAUDE\.md' skills/self-improving-agent/AGENTS.md skills/self-improving-agent/hooks/AGENTS.md`、`git grep` 掃 `docs/measurements` 的指標。
- 改完再掃：`git grep -nE '(measurements|security-audit|hooks)/CLAUDE\.md|同層 `CLAUDE'`（排掉 `docs/reviews`、`docs/designs`、`CHANGELOG.md`、實驗目錄的輸出檔）只剩 `docs/measurements/2026-11-15-reviewer-effort/judge.txt`（當時的判定輸出）與 `tests/test-gate.sh` 的 fixture。
- 沒做的：不另外量根目錄 `CLAUDE.md` 的大小（新功能）；互動 session 的批准對話框沒實測；`commands/dd-agents.md` 新加的那一條沒乾跑。
- 需使用者決定：沒有新的。使用者 2026-12-14 已選「維持一行檔，寫明限制」。
