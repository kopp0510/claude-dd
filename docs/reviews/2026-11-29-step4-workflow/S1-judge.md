# S1-judge：步驟 4 改用 Workflow 派審查者（主對話查證）

段落：S1（沒有進度表）。範圍 `git diff ab96376 HEAD`，HEAD = `826c841`。

## 派工

- 用 Workflow 派，這一段自己就是新步驟 4 的第一次實跑（run `wf_6e8f99ae-9eb`）。派 3 個，是設定的下限：diff 只有一條 skill 規則加三處文件同步，3 個方向就能涵蓋。
  - a：opus，查宣稱與證據、null 規則
  - b：sonnet，查跟其他規則檔有沒有矛盾
  - c：sonnet，查中英 README、CHANGELOG、同步規則
- 實際跑的 model：a 是 `claude-opus-5-5`；b、c 是 `claude-sonnet-5-5`（讀各自紀錄檔的 `message.model`）。三份都回來了，沒有 null、沒有補派。
- 派工 prompt 寫了：「diff 動到識別符與設定鍵」，所以要先讀 lessons.md；diff 檔每次讀 300 行；第 ④ 節已經確認過，不要重跑。

## 發現與處置

採納（都是 Important）：

- **A1**：SKILL.md 寫「使用者 2026-11-29 決定步驟 4 由 Workflow 派」，會跟著部署到別人的機器，變成替別的使用者表示同意。
  - 改法：刪掉這半句，只留「這一條指示你呼叫 Workflow 工具」。要不要呼叫，交給模型照 Workflow 工具自己的規則判斷。
- **A2**：退路條件缺了一種情況：模型照工具的同意規則判斷不該呼叫。
  - 改法：SKILL.md 的退路條件加上這一種。兩份 README 改成「unavailable or not called／沒有 Workflow 或沒呼叫它時」，CHANGELOG 同步。
- **A3／B1（重複）**：全域模板 §7.2 寫 code-reviewer「用 Agent 工具派」，§7.4 又說這一列在步驟 4 照樣適用，跟 dd-loop 互相矛盾。已讀 `templates/global/CLAUDE.md` 的 §7.2 表格列與 §7.4 第一條，確認屬實。
  - 改法：§7.4 那條補「用哪個工具派照 `dd-loop`（步驟 4 先用 Workflow）」。步驟 8 再改成「步驟 4 用哪個工具派照 `dd-loop`(先用 Workflow)」，因為 dd-loop 沒有規定步驟 3 用什麼工具派，原本那句講步驟 3 的部分沒有依據。
  - CI 對 §7.2 表格的檢查只取表格欄位，這次沒動表格。
- **A4**：使用者自己略過審查者、而且講了出來時，規則寫「不補」，報告就少於 3 份，結果卡在「不續行」。
  - 改法：先問使用者要補派還是停在這裡，照答案做，並寫進 `-judge.md`。
- **A5**：「Workflow 不指定 model 跑 sonnet」只引了 run ID，repo 裡沒有能核對的檔。「journal.jsonl 有全文」也沒有證據。
  - 改法：新增 `docs/measurements/2026-11-29-step4-workflow.md`，記探針結果、這一次實跑的 model、開跑時間，以及 journal 的 `result` 欄位長度。
  - 已實查：journal 每個 agent 一行 `type: result`，三份長度 1894、2267、3291，就是全文。SKILL.md 改成指向這份檔。

駁回：

- **C1**：`install-dd-pipeline.sh` 的版本警告寫「pipeline 預設流程不受影響」。版本太舊時沒有 Workflow，步驟 4 會走 Agent 退路照常跑完，所以這句還是成立。
- **B 外部查證：agentType 要不要寫成 `code-reviewer:code-reviewer`**：探針與這次實跑都寫 `code-reviewer`，也都解析到 agent 定義的 sonnet，不需要改。
- **A 外部查證 ①：Workflow 呼叫會不會擋住主對話**：工具結果寫「Workflow launched in background」，主對話在等待期間有跑 grep。不會擋。
- **A 外部查證 ②：parallel 裡有 null 時會不會丟例外**：workflow-authoring 原文寫「the call itself never rejects」，會回一個含 null 的陣列。
- **A 外部查證 ③：完成通知有沒有列 journal 路徑**：通知的 diagnostics 有列。

需使用者決定：無。

## 重疊與獨有項

- 重疊：§7.2/§7.4 跟 dd-loop 矛盾，a（A3）和 b（B1）各自獨立抓到。
- a 獨有：A1 替別人表示同意、A2 退路漏了「不該呼叫」、A4 略過後卡住、A5 證據不可查。這幾條都是「宣稱與證據」方向的問題，只有被派去查這個方向的 opus 抓到。
- c 獨有：C1 安裝腳本的版本警告（駁回）。

## 還沒做

- 部署後用全新的 `claude -p` 實跑：看模型自己叫 dd-loop 時，會不會呼叫 Workflow。要覆蓋 `~/.claude/`，先等使用者同意。
- 步驟 5 重跑了 null 分支的乾跑，抓到兩處：
  - 沒回來的審查者佔不佔字母
  - 「一律」跟下一句的例外互相矛盾
  - 兩處都已經改了，但改完沒有再乾跑。
