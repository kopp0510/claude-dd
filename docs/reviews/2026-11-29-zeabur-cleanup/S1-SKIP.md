# S1 跳過步驟 3、4（code-simplifier、code-review）

## 範圍

`7919981..`：Zeabur 廠商倒閉後的清理。`install-dd-pipeline.sh` 的 `OPTIONAL_MCP` 拿掉 `"zeabur"`，兩份 README 的 MCP 可選表各拿掉 zeabur 那一列，CHANGELOG `## 未發布` 加一則，CLAUDE.md 可選 MCP 盤點規則補一個例子。

## 理由

- diff 是一個陣列元素、兩列表格與兩段文件，沒有人工寫的程式邏輯（dd-loop「這一段沒有人工寫的程式碼就不要派 agent」）
- 這次清理跨 8 個 repo，計畫先過了 plan-review（3 輪，第 3 輪通過）；使用者選「只清還在生效或會被照著做的」

## 自己核對的項目

- `git diff 7919981 -- install-dd-pipeline.sh` 只少 `"zeabur"` 一行；`OPTIONAL_MCP` 只在 `install-dd-pipeline.sh` 的環境檢查迴圈裡用來顯示狀態（`for mcp in "${OPTIONAL_MCP[@]}"`），項目數是動態算的
- CHANGELOG 那則說「已經裝在機器上的 zeabur MCP 不會被動到」：`grep -n -E 'mcp (remove|add)' install-dd-pipeline.sh` 沒有命中，安裝與解除安裝都不增刪 MCP
- `git diff 7919981 -- README.md README.zh-TW.md` 各只少 zeabur 那一列
- `git grep -n -i -E 'zeabur|zbpack' -- . ':!docs/reviews' ':!docs/designs'` 剩 CHANGELOG 新加的那則與 CLAUDE.md 盤點規則的例子，都是這次寫的紀錄
- `bash -n install-dd-pipeline.sh` 通過；`bash tests/test-install.sh` exit 0，沒有 ❌
