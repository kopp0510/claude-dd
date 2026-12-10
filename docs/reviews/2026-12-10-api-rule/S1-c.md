# S1-c（code-reviewer，sonnet）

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

審查者代號 S1-c。你的重點：文件與規則內容的宣稱。rules/api-design.md 的內容是否自洽、能照做；rules/LICENSE.txt 的逐條來源是否對得上上游（上游原文不在 repo，對不上的列外部查證）；根目錄 CLAUDE.md、DD_PIPELINE_ARCHITECTURE.md、兩份 README、CHANGELOG、tests/CLAUDE.md、docs/measurements/2026-12-10-user-rules-probe.md 的每句新宣稱在 HEAD 是否成立；專案文件規定「新增部署類別要同批改」的地方有沒有漏。
```

## 發現

```text
Critical 0 / Important 1 / Smells 0 — S1-c：16d6423..HEAD 的文件與規則內容宣稱（rules/api-design.md、rules/LICENSE.txt、CLAUDE.md、DD_PIPELINE_ARCHITECTURE.md、兩份 README、CHANGELOG、tests/CLAUDE.md、probe 與 api-rule 量測文件）

[Important] /Volumes/T7/home/project/my_project/claude-dd/CLAUDE.md:159（新增的「新增 Rule 步驟」第 2 點）同批清單比本次實際改的少，而且漏的幾處 CI 都不驗
  Failure: 下一個人照這 4 步加第二條規則，README「安裝會改到什麼」那條警告（「約 20 行」、只提 api-design）、兩份 README 的「是什麼」那句、兩份 README 與 DD_PIPELINE_ARCHITECTURE.md 的授權表、安裝腳本的 `--help` 安裝內容行都沒人改。這幾處過期後沒有任何檢查會擋。
  Evidence: diff 裡這次自己改了 README.md:61、README.zh-TW.md:61、兩份 README 的第 7 行與授權表、架構文件授權清單，以及 install-dd-pipeline.sh:307-309 的 `--help` 行（這幾處都是 HEAD 上的內容）。步驟 2 只列 `show_completion()`、架構文件的部署清單與「安裝會改到什麼」、CHANGELOG。同一份 CLAUDE.md 的「CI 不驗、只能手動同步」那段已把「安裝會改到什麼那幾條警告」和「授權段的 vendored 清單」列為手動區塊。「新增 Output Style 步驟」第 2 點把 README 逐項列出來，Rule 這步沒有。

已核對、成立的宣稱（HEAD 讀過或 grep 過）：
- rules/api-design.md 是 19 行，各處寫的「約 20 行」成立。規則內部自洽：開頭三條優先於後面各條；403（角色不能做這類操作）和擁有權 404 不衝突；offset 與 cursor 的 `meta` 各自定義了。
- LICENSE.txt 逐條來源的「這裡加的／改寫」與規則檔對得上：403 用法是這裡加的、擁有權改寫、snake_case 與 ISO 8601 是使用者決定、開頭三條不是來自上游。
- 根目錄 CLAUDE.md 是 46399 bytes，在 48000 上限內。「七組」成立：PROMOTED_SKILLS、PROMOTED_AGENTS、DD_COMMANDS、NS_COMMANDS、DD_SCRIPTS、DD_OUTPUT_STYLES、DD_RULES，各處一致。
- 設計文件 S1-4 清單的各項都有對應 diff。
- CI 的 `rules/` 掃描範圍、case 分支、step 名稱和註解與 CLAUDE.md、架構文件 CI 防線表兩列一致。
- 沒有死指標：tests 裡的 `.claude/rules/…` 用 `$SANDBOX`，不會被 CI 的 regex（要 `~` 或 `$HOME` 開頭）掃到。
- docs/measurements/2026-12-10-api-rule/CLAUDE.md 與 CHANGELOG 的結果句和 out/check.out 逐項吻合：base-new 的 n2、n3、n5、n6 不過，rule-new 只有 n4 不過，rule-legacy 的 l1–l3 都過，`grep -c 403` 兩臂是 0，rule-new 的 404 都經過 `sendError(res, 404, 'not_found', …)`。
- probe 文件引的 `docs/measurements/CLAUDE.md`「scratchpad 底下 cwd 的 CLAUDE.md 不載入」在該檔第 83 行。
- 安裝腳本的完成訊息、`--help`、uninstall 說明、`create_rules` 備份（line 1432）與架構文件「同名會換掉先備份」「`--uninstall` 不動自己的規則」的說法對得上。
- tests/CLAUDE.md 說的 `--commands-only` 不部署、uninstall 留下 `mine.md` 在 tests/test-install.sh:89、101-107 都有。

需外部查證（repo 內無上游原文，我沒去抓）：
1. `gh api repos/affaan-m/ECC/contents/skills/api-design/SKILL.md`：確認 LICENSE.txt 寫的各節名稱（Resource Design、Status Code Reference、Common Mistakes、Authorization Patterns、Response Format Option A、Versioning Strategy 第 2、4、5 點、API Design Checklist 等）真的存在，編號對得上。
2. 同一份上游：確認 Authorization Patterns 的範例確實是不存在回 404、不屬於回 403（CHANGELOG 與 LICENSE 都以此為改寫理由）。
3. `git -C <ECC clone> log -1 --format=%h -- skills/api-design/SKILL.md` 與 main HEAD：確認「main 4adeee6、SKILL.md 最後變動於 c70874f」。
4. 上游根目錄 LICENSE 的 `Copyright (c) 2026 Affaan Mustafa` 與 MIT 全文逐字相同。
5. 規則檔每一句與上游 SKILL.md 比對，驗證「沒有逐字複製句子或程式碼」。尤其是 `2025-01-15T10:30:00Z` 這個範例時間字串、狀態碼表裡的 `Retry-After`、`price[gte]`、`sort=-created_at`。
6. Claude Code 官方 memory.md「Organize rules」：確認使用者層與專案層規則衝突時沒有規定誰優先（架構文件、設計文件都以此為前提）。
7. probe 文件的原始 jsonl 不在 repo，B1 兩次 Write 的細節只能信文件自述。

Not reported：
- docs/designs/2026-12-10-api-rule-design.md 的假設段寫「約 25 行」，現況 19 行，是設計文件的歷史紀錄，不算宣稱失效。
- tests/CLAUDE.md 的 test-install.sh 那格裡，2026-12-10 的句子插在 2026-11-17 之前，只是順序問題。
- 沒審安裝腳本、CI、tests 的邏輯與 diff 第 600 行之後的 run.sh、test-install.sh 實作，那是其他審查者的重點。

What I ran
- Read lessons.md，Read s1-diff.txt 第 1–600 行 → 完成
- `cat rules/api-design.md rules/LICENSE.txt docs/measurements/2026-12-10-user-rules-probe.md`、`git diff 16d6423 HEAD -- tests/CLAUDE.md`、`wc -c CLAUDE.md` → 19 行、46399 bytes
- `git grep` output-style 與 rules 在 README、架構文件、UPGRADING、安裝腳本、tests/CLAUDE.md 的出現處 → 沒有漏掉的同批位置，只有上述 Important 一項
- `cat docs/measurements/2026-12-10-api-rule/out/check.out`、`jq` 讀 `*.result.json`、`grep -c 403`、`grep sendError` → 與文件宣稱一致
- `git grep -E '\.claude/rules'`（掃 scripts tests commands skills agents output-styles rules templates）→ tests 只用 `$SANDBOX/.claude/rules`，不觸發死指標檢查
- `grep rules install-dd-pipeline.sh`、讀 1676–1695 與 296–312 行 → 完成訊息、`--help` 行與備份路徑都存在
```

## 處置

見 `S1-judge.md`。
