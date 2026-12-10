# S1-a（code-reviewer，opus）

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

審查者代號 S1-a。你的重點：測試與驗收的斷言證明了什麼。tests/test-install.sh 新加的斷言、docs/measurements/2026-12-10-api-rule/run.sh 與 check.sh 的判準（n1–n6、l1–l3、「規則在 context」的判法）、該目錄 CLAUDE.md 與 CHANGELOG 對驗收結果的宣稱，是否真的被輸出（out/）撐住；有沒有斷言在規則失效時照樣過。
```

## 發現

```text
Critical 0 / Important 4 / Smells 0 — S1-a：16d6423..HEAD 的 tests/test-install.sh 新斷言、docs/measurements/2026-12-10-api-rule/（run.sh、check.sh、CLAUDE.md、out/）、CHANGELOG 未發布條目

[Important] docs/measurements/2026-12-10-api-rule/check.sh:578 「規則在 context」只看回覆最後一行有沒有規則標題，但 Read 沒有限制路徑，而且 prompt 自己點出了那個目錄
  Failure: 假設以後 Claude Code 不再自動載入 ~/.claude/rules/。受測 session 照 prompt 去 Read ~/.claude/rules/api-design.md，就貼得出 `# HTTP JSON API 格式`，n2–n6 也會照規則寫。dontAsk 允許 Read，denials 仍是 0，check.sh 判「規則在context✅」，等於在規則沒載入的情況下也過關。
  Evidence: run.sh:1149 `--allowedTools "Read Write Edit Glob Grep"`；prompt.txt 寫出 `~/.claude/rules/`，只用「不要去讀那個目錄」擋；run.sh:1161 `rm -f "$raw"` 把 tool_use 紀錄刪了，result.json 只留 denied_tools。所以 out/ 撐不住 check.sh:557「證明規則在 context 裡」這句（載入本身另有 user-rules-probe.md 的 A 臂撐，那一臂的 prompt 沒提目錄）。

[Important] docs/measurements/2026-12-10-api-rule/check.sh:598-600 l1–l3 沒檢查錯誤格式。設計文件要求舊專案的錯誤維持 `{ message }`，這個判準沒寫進 check.sh
  Failure: 舊專案臂保留 `{ items, totalCount }` 與 `/orders`，但把 404 改成 `{ error: { code: 'not_found' } }`。這是規則「部分蓋過」舊格式的典型狀況，l1、l2、l3 還是全過，CLAUDE.md:535 與 CHANGELOG 的「舊專案照原本的格式」照樣成立。
  Evidence: docs/designs/2026-12-10-api-rule-design.md:128「錯誤是 `{ message }`」；check.sh 的 rule-legacy 分支只比對 items/totalCount、`json({ data`、`/api/v1`。這次的輸出本身沒問題（rule-legacy-r1/r2 都是 `status(404).json({ message: 'Order not found' })`），缺的是斷言。

[Important] docs/measurements/2026-12-10-api-rule/check.sh:571-572 只迭代 out/ 裡已經有的 result.json，沒有檢查臂數與每臂的發數
  Failure: run.sh 在 set -e 下中途停掉，或沒跑某一臂（例如 rule-legacy 一個 result.json 都沒有），check.sh 只印剩下的幾行。n4 改好之後，這種情況會 exit 0、整體判過關。「新增 Rule 步驟」第 4 條要以後的規則照這個目錄做，這個缺口會被複製過去。
  Evidence: `for r in "$OUT"/*.result.json; do [ -e "$r" ] || continue`，迴圈後面直接 `exit $fail`，沒有比對 6 份或 3 臂×2。

[Important] docs/measurements/2026-12-10-api-rule/out/check.out:756-757 對照臂那一行印成「規則在context✅（應該不在）」，✅ 的意思其實是「不在」
  Failure: 讀 check.out 的人照字面讀，會以為 base-new 時規則在 context 裡，對照臂因此失效，與 CLAUDE.md:533「最後一行都是 NO-USER-RULES」互相矛盾。
  Evidence: check.sh:593 `mark $((1-loaded))`，loaded=1（沒貼出標題）時印 ✅；base-new-r1/r2.result.json 的 last_line 都是 "NO-USER-RULES"。

其餘我核對過、有 out/ 撐得住的宣稱：
- CHANGELOG 的「沒有規則時 meta、error.code、/api/v1/orders、per_page 四項都沒做到，有規則時都做到」，對應 n2、n3、n5、n6 在 check.out 的 ❌ 與 ✅。
- CLAUDE.md 對 n4 的說明：rule-new 用 sendError(res, 404…)，`grep -c 403` 為 0；base-new 也回 404。
- n1 兩臂都過、沒有鑑別力，文件也照實寫了。
- tests/test-install.sh 的新斷言：檔頭 set -e 讓裸 `[ ]` 會中止測試；④ 的兩個變異（`: create_rules`、`: rm …`）各自讓它變紅；--commands-only 在乾淨 HOME 斷言 rules/api-design.md 不存在；uninstall 保留 rules/mine.md。

What I ran
- Read scratchpad/s1-prompt-common.txt、~/.claude/skills/dd-loop/lessons.md、s1-diff.txt（1–300、515–1530）→ 讀完
- grep -n '^diff --git' s1-diff.txt → 列出檔案分段
- grep -c 403 docs/measurements/2026-12-10-api-rule/out/rule-new-r*.files.txt → 兩個都是 0
- head -20 tests/test-install.sh | grep 'set -' → 第 15 行 set -e
- Read docs/designs/2026-12-10-api-rule-design.md:44-133 → S1 驗收規格（含第 128 行舊專案錯誤格式、第 130 行標題判法）

Not reported：設計文件驗證 1 要求 test-install.sh 在 ubuntu:24.04 容器也跑一次，④ 只列了本機 macOS。我沒去查容器有沒有跑過，要確認請看 ④ 以外的紀錄。CI、install-dd-pipeline.sh 的其他改動與各份文件的同步是其他審查者的重點，我沒有細審。
```

## 處置

見 `S1-judge.md`。
