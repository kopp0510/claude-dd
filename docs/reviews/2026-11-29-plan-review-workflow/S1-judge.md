# S1 查證

## 派工

- 主對話用 Workflow 工具平行派 3 個 `code-reviewer`（全域 §7.4 有同意句）：A 是 opus（測試斷言、腳本的重派補派分支），B、C 不指定 model、跑 agent 定義的 sonnet（B 偏文件宣稱、C 偏安裝與移除）。3 個是下限，這段的程式碼只有一支 workflow 腳本與安裝腳本一個函式，三個方向已經涵蓋
- 材料檔：整段 diff（`git diff 4ec0743 HEAD`，GIF 不列）、步驟 3 的改動、被改到的三份 skill 檔整檔、安裝腳本 765–835 行、已跑過的驗證
- 3 份都回來（Workflow 回傳沒有 null）

## 發現

- 三人重疊：部署目標清單沒寫 `~/.claude/workflows/`（A3、B3、C1、C2）
- A 獨有：讀檔檢查看不到「只引審查包不算」（A1）；裁決者讀不到三個條件（A2）。兩條都讀 SKILL.md 確認：三個條件在第 213–218 行，裁決者讀的範圍從第 238 行起；「只引用它的行，不算讀過專案的檔」只在第 75 行那段
- B 獨有：scriptPath 宣稱過寬（B1）；同意句實測宣稱超出紀錄（B2）
- C 獨有：`--check` 不比 workflows/（Smell）

## 處置

- 採納並修掉：A1、A2、A3／B3／C1／C2、B1、B2；C 的 Smell 寫進文件當已知限制
- 駁回：B 的 Smell（理由見 S1-b.md）
- 外部查證：A 列的 `log()` 與 `agent()` 失敗行為，照 workflow-authoring 參考原文查完、不成立
- 修完重驗：`node --check` 過；`shellcheck -S warning` 無輸出；`tests/test-install.sh` rc=0、77 個 ✅；重新部署後 `claude -p` 再跑一發主路線（wfE）：呼叫 `name: "plan-review"`、結論「不通過（1 條重大）」、抓到故意漏的 `docs/api.md`
