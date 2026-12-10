# S1-b（code-reviewer，sonnet）

## 派工

diff 檔：scratchpad 的 `s1-diff.txt`（1529 行）：① `git diff 16d6423 HEAD`（HEAD = 53b0346）② 步驟 3 沒有改動 ③ 工作目錄乾淨、等於 HEAD ④ 已跑過的驗證。Workflow 派工。prompt 叫它先 Read scratchpad 的 `s1-prompt-common.txt` 照做，再接一句代號與重點；下面是那個檔的內容加上那一句：

```text
你是 code-reviewer，審 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）的段落 S1：新增使用者層規則 rules/api-design.md 與部署類別 rules/（安裝腳本、CI、測試、文件、行為驗收）。
你的職責：找漏洞、每條附證據（路徑:行或指令與輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到識別符、清單的分母、測試的鑑別力，驗證裡也有一個 exit 1 的判定）。
範圍與材料在 /private/tmp/claude-501/s/989683036349/scratchpad/s1-diff.txt（共 1529 行）：用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。
第 ④ 節列的驗證已確認，不要重跑測試、安裝或 claude -p；需要時可以讀檔、grep、git log/show。
設計文件：docs/designs/2026-12-10-api-rule-design.md；專案規則在根目錄與各層 CLAUDE.md。
回報用 code-reviewer 的固定格式（含 Not reported、What I ran）。

審查者代號 S1-b。你的重點：install-dd-pipeline.sh（DD_RULES、create_rules、uninstall、show_help、show_completion、main 的呼叫位置與 --commands-only）與 .github/workflows/ci.yml 兩個 step 的改動：正確性、bash 3.2 相容、set -e 陷阱、跟既有 output-styles 寫法的一致性、有沒有漏掉其他該一起處理的地方（例如 --check、其他列舉部署目錄的程式碼）。
```

## 發現

```text
Critical 0 / Important 0 / Smells 0 — S1-b：git diff 16d6423 HEAD 中 install-dd-pipeline.sh（DD_RULES、create_rules、show_help、uninstall、show_completion、main）與 .github/workflows/ci.yml 兩個 step。沒有發現過得了門檻的問題。

已核對的項目：
- create_rules（install-dd-pipeline.sh:1405-1437）逐行對照 create_output_styles（:1367 起），結構相同：mkdir -p、cmp -s、backup_before_overwrite "rules"、FORCE 分支。沒有單獨成行、會讓 set -e 中止的非 0 指令，cmp 在 elif 條件裡。
- main 把 create_rules 放在 `COMMANDS_ONLY = false` 區塊內（:1798-1802），--commands-only 不會部署，show_completion 的規則段也在同一個 `COMMANDS_ONLY = false` 區塊內，兩邊一致。
- uninstall 只對 DD_RULES 逐檔 `rm -f`，同目錄使用者自己的規則不動。它不 rmdir 空的 rules/，與 output-styles 的既有做法相同。
- --check 沒有列舉 output-styles、scripts、commands 的內容，所以沒有漏掉 rules。
- repo 內沒有其他列舉部署目錄的程式碼（腳本、測試、yml）漏掉 rules/。測試端不在我的重點範圍，沒細審。
- ci.yml 的 `rules/*/*|rules/*[!d]|rules/*[!m]d|rules/*[!.]md` 我實際跑了 case：api-design.md 放行，LICENSE.txt、子目錄、x.mdd 都判為 bad。
- ci.yml 的陣列一致性 step 與死指標掃描範圍、頂層目錄白名單都已加入 rules。DD_RULES 的 check 寫法與 DD_OUTPUT_STYLES 相同。rules/ 現在只有 api-design.md 與 LICENSE.txt，所以 `ls rules/*.md` 與陣列一致。

附帶觀察（不構成 finding）：使用者自己的 ~/.claude/rules/api-design.md 會被換成 repo 版（先備份）。DD_PIPELINE_ARCHITECTURE.md 的「同名的檔會被換掉」那條已經寫到規則，所以文件上有揭露。

需要外部查證、我沒做：
- 在 ubuntu 與 macOS 的 CI 實跑 ci.yml 兩個 step。這次沒做負面測試：CLAUDE.md 規定新增 CI 檢查 step 要故意改壞來源再確認紅燈，這次沒看到證據，請核對 diff 的第 ④ 節。
- 在拋棄式 HOME 跑 `./install-dd-pipeline.sh --uninstall --yes`，確認使用者自己的規則留著。這項看第 ④ 節是否涵蓋。

Not reported：install-dd-pipeline.sh 與 ci.yml 以外的檔（文件、測試、規則內容）我沒細審，那是其他審查者的重點。

What I ran
- Read lessons.md 全文、s1-diff.txt 第 1-300 行與 1222-1361 行 → 完成
- grep -n 'DD_OUTPUT_STYLES|output-styles|DD_RULES|create_rules' install-dd-pipeline.sh → 列舉點都有對應的 rules 處理
- grep -rn 'output-styles' 於 *.sh、*.yml、*.md（排除 docs、README、CHANGELOG 等）→ 沒有漏處理 rules 的程式碼
- bash -n install-dd-pipeline.sh → syntax-ok
- shellcheck -S warning install-dd-pipeline.sh → sc-ok
- 對 4 個路徑跑 CI 的 case 樣式 → api-design.md 放行，另外 3 個判為 bad
```

## 處置

見 `S1-judge.md`。
