# S2 查證（主對話）

範圍：`9c79934..1320600`（S2-1 `094d56c` 把 README 的幾節搬進 `DD_PIPELINE_ARCHITECTURE.md`；S2-2 `1320600` 重寫兩份 README、同步根目錄 CLAUDE.md、UPGRADING.md、CHANGELOG）。進度表：`docs/designs/2026-11-30-readme-adhd-design.md`。

## 派工

- Workflow 工具 `parallel()` 派 4 個 `code-reviewer`：1 個 opus（新 README 每句改寫的宣稱對照舊版與來源）、3 個 sonnet（警告有沒有丟、同批同步點與引用處、CI step 與錨點）。diff 876 行、四個方向各自獨立，所以比下限多派一個
- 實際 model（`agent-*.meta.json`）：S2-a opus-claims `opus`；S2-b sonnet-lost、S2-c sonnet-sync、S2-d sonnet-ci `claude-sonnet-5-5`。字母照 Workflow 回傳陣列的順序
- 派工 prompt 要審查者先讀 `~/.claude/skills/dd-loop/lessons.md`（這段動到清單的分母：搬走的段落、手動同步清單、警告對照）
- 步驟 3 沒跑：diff 沒有程式碼

## 發現

- 讀檔檢查：4 份都引了 repo 的行（install-dd-pipeline.sh:1114-1117、DD_PIPELINE_ARCHITECTURE.md:190-194、CLAUDE.md:147、ci.yml:252），抽查對得上
- 採納（Important，S2-a）：gate 條列掉了「就算沒改程式碼」—— 舊版這句在 `git show 9c79934:README.zh-TW.md` 的 gate 節
- 採納（Important，S2-a）：步驟 5「不在磁碟上或讀不到版本時跳過，並印出該跑的指令」—— install-dd-pipeline.sh:1114-1117 不在磁碟上時只印「Plugin 檔案不存在」就 `continue`，不印指令
- 採納（Important，S2-a）：繁中那條掉了「專案另有規定則從之」—— templates/global/CLAUDE.md §1.1 表格
- 採納（Important，S2-a）：`--uninstall`「留下各專案的 gate」講錯，留下的是蓋章區塊與 hook，gate 腳本被移除
- 採納（Important，S2-a）：CLAUDE.md 手動同步清單結尾括號對新插的那項不成立；ci.yml:252 註解過期（降成順手改，不是行為問題）
- 採納（Important，S2-b、S2-c、S2-d）：語言移植警告丟了。主對話在 diff 檔 ④ 把它判成「改寫後找得到」，判錯：架構文件沒有那段
- 採納（Important，S2-b）：dd.docfile 的「每個 clone 各自設、`-c` 不生效」「AGENTS.md 時步驟 8 不用 improver」與 `claude-md-and-agents-md` 值，README 與架構文件都沒有
- 採納（Important，S2-b）：暫停那條掉了「Claude 那一半靠它照聲明做」
- 採納（Important，S2-c；S2-b 標小事）：CLAUDE.md「新增 Output Style 步驟」指向架構文件「開頭那句」，實際寫死 `adhd.md` 的是「不編號的附加步驟」那段
- 駁回：無
- 不改：「第 7 步選 k」在全新機器沒有 k（S2-a、S2-b 都標成不報；舊版「互動比對時選 k」同樣）；README worktree 縮短版沒有 subagent 例外（S2-a、S2-d 不報；照設計完整版在架構文件）
- 需使用者決定：無

## 處置

- 上面採納的 9 項全改了（兩份 README、DD_PIPELINE_ARCHITECTURE.md「核心工作法」、CLAUDE.md 兩處、ci.yml 註解）
- 改完重跑：錨點 16 個、壞 0；`ruby -ryaml` 載入 ci.yml 成功；lint job `fails=0`；根目錄 CLAUDE.md 45237 bytes（上限 48000）
- 更正 diff 檔 ④ 的人工核結論：第 1 條（語言移植）原本判「找得到」是錯的，現在補回 README；第 24、25 條（dd.docfile）原本判「改寫後保留」也漏了 `-c` 不生效與每個 clone 各自設，現在補回

## 重疊與獨有項

- 重疊：語言移植警告丟了（S2-b、S2-c、S2-d 三份）；CLAUDE.md:147 指錯句（S2-b、S2-c）
- 獨有：S2-a（opus）的 5 條全是獨有 —— 縮短時掉的條件（就算沒改程式碼、專案另有規定）、兩種情況合成一句（plugin 跳過）、用詞講錯（各專案的 gate）、改一半的句子（同步清單括號）
- 獨有：S2-b 的 dd.docfile 三條限制與暫停的「靠聲明」
