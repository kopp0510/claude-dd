# S1-judge（主對話查證）

## 派工

- 範圍：`git diff 2f62243 HEAD`（HEAD = 909fa62，工作目錄乾淨）；步驟 3 的 code-simplifier 沒改任何檔
- Workflow 工具（腳本 `s1-step8-review`），3 個 `code-reviewer`：rev-opus（opus，腳本邏輯、SKILL.md 分支、斷言證明了什麼）、rev-sync（sonnet，同步點）、rev-claims（sonnet，文件事實宣稱）。3 個是下限；這段的人工程式碼只有 46 行腳本與 2 行測試，其餘是文件，分三個方向就夠
- 3 個都交回完整報告，沒有 null、沒有補派。字母照回來的順序：a = rev-sync、b = rev-claims、c = rev-opus

## 發現

重疊：「context 穩定少一半」撐不住（b、c 都抓到）。其餘各自獨有。

| 來源 | 級別 | 內容 | 查證 | 分類 |
|---|---|---|---|---|
| c-1 | Important | 步驟 8 核對只比範圍內的檔，agent 改到範圍外的檔看不到、快照也沒有它；退路在報錯後沒先比 | 讀 `skills/dd-loop/SKILL.md` 步驟 8 第 1、3、4 點：確實只有 `git diff --no-index <快照> <檔>` | 採納 |
| b-2、c-2 | Important | 設計文件「context 穩定少一半」只有 1 發 | 量測紀錄 context 只有一筆（標「第一發」） | 採納 |
| a-1 | Important | 兩份 README 說設了 `dd.docfile` 時步驟 8「自己逐份審」，主路線其實是 agent 讀 `writing.md` | `sed -n` README.md、README.zh-TW.md 那一句屬實；`step8.workflow.js` 的 docfile 分支 | 採納 |
| b-1 | Important | 量測紀錄把「退路多一層 agent」寫成原因，來源標的是推測 | `docs/measurements/2026-11-29-plan-review-workflow.md`「花多久」那段寫「這是推測」 | 採納 |
| b-3 | Important | 「每份多約 0.11 美元」跟表格對不上 | 自己算：3 份 0.11、8 份 0.11、2 份 0.19、6 份 0.10／0.17 | 採納 |
| b-4 | Important | 「6 份真實檔（S1 的範圍）」會被讀成本段 S1 | 那 6 份是 `git diff --name-only 4ec0743 2f62243`，即上一段 plan-review 的 S1 | 採納 |

需要外部查證（沒做）：退路寫的錯誤字串 `Workflow "dd-loop-step8" not found` 沒有實測（b）；同一條退路也涵蓋「呼叫被拒或報錯」的所有情況，字串只是舉例，不影響走不走退路。

## 處置

- c-1：步驟 8 第 1 點加存 `git diff HEAD` 與 `git ls-files --others --exclude-standard` 的輸出；第 3 點加前後比對，範圍外的已追蹤檔把 agent 加的改回、新冒出的未追蹤檔列給使用者不自己刪；退路加「報錯時先比過再審」
- b-2、c-2：設計文件改成「少一半（只量到 1 發：71k 對 137k）」
- a-1：兩份 README 改成「不用 improver，照 `skills/dd-loop/writing.md` 的判準逐份審」
- b-1、b-3、b-4：量測紀錄照改（推測、0.10–0.19、附上一段的設計文件路徑）
