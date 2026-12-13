# S4 審查報告 b（派工時的代號 C，sonnet（`claude-sonnet-5-5`））

## 派工

Workflow 腳本給它的 prompt 是「先用 Read 讀 `<scratchpad>/s4-rev-C.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者。唯一的職責：找漏洞，每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。不寫優點。
專案根目錄：<repo>（Claude Code 設定庫）。審查範圍：段落 S4，git diff c6dd152 HEAD，外加一處還沒 commit 的設計文件補句。
材料檔：<scratchpad>/s4-diff.txt（1897 行，有些行很長）。用 Read 的 offset／limit 每次 100 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份；沒被改到的檔照常讀專案。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段有鑑別力測試、0 紅的結果、識別符改名、清單的分母）。
背景事實（不是結論）：這一段把 claude-dd 自己的 31 份 CLAUDE.md 轉成「AGENTS.md 放內容、CLAUDE.md 只留一行 @AGENTS.md」（templates/global/CLAUDE.md 不轉）；讀根目錄記憶檔內容的地方改讀 AGENTS.md；文件裡指向本 repo 記憶檔的路徑改成 AGENTS.md；之後用 claude -p 實測載入，量到「一行檔在 session 工作目錄的上層時，AGENTS.md 沒進 context」，使用者 2026-12-14 選擇維持一行檔並寫明限制。
材料檔第 4 節列的驗證已經跑過、輸出照貼在那裡：不要重跑測試、CI、claude -p。可以讀檔、grep、git log／show、跑唯讀的小指令。不改任何檔、不 commit。只用手上的資料判斷，需要外部查證的列出來交回。
交回格式：第一行「Critical N / Important N / Smells N」與範圍；每條發現寫 [級別] 檔案（引原文定位，不要只給行號）、失敗情境、證據；最後兩節「Not reported」（看過判斷不算問題的）與「What I ran」。報告直接用文字交回，不要寫成檔。
你這一份的重點：文件裡的宣稱與專案規則。①逐條核這幾處新寫的句子，對照程式碼或材料檔第 4 節的輸出：scripts/githooks/AGENTS.md 的「2026-12-14 起量的是…」那一段與變異表那一列、tests/AGENTS.md ⑯ 補的括號、docs/measurements/AGENTS.md 新增的兩條、skills/dd-loop/AGENTS.md 與 skills/plan-review/AGENTS.md 新增的那一條、CHANGELOG 未發布的新條目、UPGRADING 與 commands/dd-agents.md 補的限制、設計文件 S4 底下新增的三段。數字（31 份、17 個實驗子目錄、48000、幾發幾發）自己用指令重數。②根目錄 AGENTS.md 的規則：「README 兩份內容須同批更新」「CHANGELOG 只寫未發布」「CI 不驗、只能手動同步的區塊」「新增 CI step 或改 step 要同步 DD_PIPELINE_ARCHITECTURE.md 的 CI 防線表」「SKILL.md 與 commands/*.md 內文不要出現 $<數字>」——這一段有沒有違反或漏做的。③repo 裡還有哪些句子宣稱「一行 CLAUDE.md 讓 Claude Code 載入 AGENTS.md」而沒有帶上新量到的限制（拿判準掃 README×2、UPGRADING、commands/、skills/、DD_PIPELINE_ARCHITECTURE.md、scripts/ 的訊息字串），逐處列出並判要不要補。
````

## 發現

逐字（本機路徑已換成 `<repo>`、`<scratchpad>`、`~`）：

````
Critical 0 / Important 5 / Smells 0. 範圍：git diff c6dd152 HEAD（材料檔 s4-diff.txt 1897 行全讀）加未 commit 的設計文件補句。本份重點是文件宣稱與專案規則。

[Important] DD_PIPELINE_ARCHITECTURE.md CI 防線表 gate 情境測試那一列，引用已改名的 CI step
  原文：「大小上限 `--staged` 那一種（pre-commit 跑的；「根目錄 CLAUDE.md 大小上限」那一步只跑不帶參數的）壞掉」。
  失敗情境：本 diff 把 ci.yml 的 step 名改成「根目錄 AGENTS.md 大小上限」，同一份文件上一列（172 行）也改了，只漏這一列。讀者拿舊名去 ci.yml 找不到 step。CI 與任何檢查都不驗這張表，違反根目錄 AGENTS.md「改 step 要同步 CI 防線表」。
  證據：`git grep -n '根目錄 CLAUDE.md 大小上限'` 在非歷史文件只命中 DD_PIPELINE_ARCHITECTURE.md:300。其餘命中是 CHANGELOG.md:273（已發布區塊，不可改）、docs/designs、docs/reviews 的歷史紀錄。tests/AGENTS.md 那條有補括號。

[Important] 「一行 CLAUDE.md 會載入 AGENTS.md」的宣稱沒帶上新量到的限制，漏了四處
  失敗情境：使用者照這些文字轉換後，從專案子目錄開 Claude Code，上層 AGENTS.md 不進 context（E 臂 0/3），而這幾處都沒提醒。
  1. DD_PIPELINE_ARCHITECTURE.md:199（「核心工作法」的 gate 段）：「用 `/dd-agents` 轉過的專案不用改 Claude Code 的設定：每個目錄那份一行的 `CLAUDE.md` 會把同目錄的 `AGENTS.md` 帶進來。」整句絕對說法，沒有限制。該段屬根目錄 AGENTS.md 列的「CI 不驗、只能手動同步的區塊」，應補。
  2. commands/dd-agents.md 步驟 8「完成訊息」：只講「刪了 Claude Code 就不載入那個目錄的 AGENTS.md」。新限制只放在檔尾「已知限制（使用者問到時照實說）」，也就是使用者沒問就不會被告知。設計文件的決定是「維持一行檔，寫明限制」。轉換剛完成時是最該講的時機，建議補。
  3. README.md:140 與 README.zh-TW.md:142 的 `/dd-agents` 指令列：沒有限制。限制只在 README.md:129／README.zh-TW.md:131 的 gate 條列。判斷：可補一句指路，優先度較低。
  4. install-dd-pipeline.sh:1650 完成訊息「記憶檔要改成 AGENTS.md：/dd-agents…」，以及 commands/dd-init.md:426 的「Claude Code 靠它載入 AGENTS.md」：判斷可不補。前者只是指路到 /dd-agents，後者是蓋章輸出一行。補了也要同步 test-install。
  已帶限制、不用動的：UPGRADING.md:102、commands/dd-agents.md:70、README.md:129、README.zh-TW.md:131、CHANGELOG 未發布新條目、docs/measurements/AGENTS.md。scripts/ 底下的註解（check-claude-md.sh:34、dd-agents-md.sh:3）是機制說明，不算宣稱。

[Important] docs/measurements/AGENTS.md 新增的第一條（run.sh 要刪兩種檔名）末句條件寫得比量到的寬
  原文：「只剩它、沒有同目錄的 `CLAUDE.md` 時會不會被載入，照 `docs/measurements/2026-12-13-agents-md-stub.md` 的實測是不會」。
  失敗情境：該實測的條件是「上層有 CLAUDE.md」，即 b/AGENTS.md 在根目錄 stub 之下（stub.md 第 40 行：「上層有 `CLAUDE.md` 時，子目錄只有 `AGENTS.md` 不會載入」）。舊 run.sh 用 `find -mindepth 2 -name CLAUDE.md -delete` 刪檔，沙盒裡完全沒有任何 CLAUDE.md 時這個結論沒量過，而官方預設值叫 `claude-md-or-agents-md`。讀的人會以為留下 AGENTS.md 不會污染臂。

[Important] docs/designs/2026-12-13-agents-md-design.md:166–167（commit 7aa7752 後那段）「從 repo 根目錄開的 session 兩份都載入」，與原始資料不完全對得上
  證據：材料檔第 4 節 R1–R3 的 ROOT 欄是 有、無、有，加上第一批 2 發中 1 發有，根目錄那一行共 3/5。R 臂 SCRIPTS 0/3（沒用工具，子目錄的檔本來就不會載入）。「scripts/ 那一行 2/2」只來自第一批，那批有 Read。R2 實際回覆是三題全答「沒有」，所以連「stub 在 cwd」的支持情況都不是每發都進 context。
  失敗情境：這句是「維持一行檔」決定的正面基線，寫成「兩份都載入」會被後人當成 100%。建議改成「根目錄 3/5、scripts 2/2（第一批）」。

[Important] docs/measurements/2026-12-13-agents-md-stub.md:9 指標失效
  原文：「見同層 `CLAUDE.md`「已知的坑」」。本 diff 把 docs/measurements/CLAUDE.md 轉成一行 `@AGENTS.md`，「已知的坑」現在在 docs/measurements/AGENTS.md:49。
  失敗情境：讀者打開 CLAUDE.md 只看到 `@AGENTS.md`，找不到那一節。本 diff 的路徑改寫（9677b1e）漏了這種不帶路徑、只寫「同層 CLAUDE.md」的說法。沒有逐一掃，這個 repo 可能還有同型的。

查證結果（我自己重數，皆符合文件宣稱）
- 31 份：`git ls-files | grep -c 'AGENTS.md$'` = 31。31 份 CLAUDE.md 內容都是 `@AGENTS.md`。templates/global/CLAUDE.md 不是 stub，即沒被轉。
- 17 個實驗子目錄：docs/measurements 底下 18 個目錄中，有 AGENTS.md 的是 17 個，符合 CHANGELOG 與 docs/measurements/AGENTS.md 的「17」。
- 48000：`git show v1.6.22:scripts/githooks/claude-md-max-bytes` 末行是 48000，最新 v* tag 確實是 v1.6.22。
- 載入實測的幾發幾發：材料檔第 4 節 15 發的欄位與 stub.md 的表一致（R 2/3、S 的 ROOT 0/3 加 SCRIPTS 3/3、D 3/3、E 0/3、G 3/3）。我另外讀了 scratchpad/s43b 的 E3、R2、E1 原始回覆（E1、E3 答「沒有」，R2 見第四條）。E 臂 3 發都是明確的「沒有」，不是空回覆或錯誤。
- 「設計文件寫明限制的五處」：UPGRADING、兩份 README、commands/dd-agents.md、CHANGELOG 未發布、docs/measurements/AGENTS.md 都在，五處措辭一致。
- 根目錄規則：兩份 README 同批改了；CHANGELOG 新條目只在 `## 未發布`（hunk 在 19–84 行之間）；CI 防線表 172 行改了（175 行漏，見上）；新增文字沒有 `$<數字>`（`grep -n '\$[0-9]' skills/*/SKILL.md commands/*.md` 無輸出）。
- 變異表「拿掉 cd $top」那列與材料檔第 4 節的輸出一致。tests/AGENTS.md ⑯ 補的括號、skills/dd-loop 與 skills/plan-review 的 AGENTS.md 新增條目與部署事實一致。
- 設計文件 S4 底下三段與 stub.md 補測段對得上原始資料，除了第四條的「兩份都載入」。

Not reported
- DD_PIPELINE_ARCHITECTURE.md 的一個歷史說法：「從根目錄 CLAUDE.md 搬來」是講當時檔名，正確。
- docs/reviews、docs/designs、CHANGELOG 已發布區塊裡仍是舊檔名：歷史紀錄，依規則不改。
- githooks/AGENTS.md 變異表其他列，是把 2026-11-16 的測項名改成 AGENTS.md：對應關係正確，只有 cd 那列重跑過（材料檔有），其餘沿用舊結果，表頭已註明日期。
- E 臂、R 臂的樣本只有 haiku、claude -p、3 發：文件已寫明。互動 session 的批准對話框沒量，文件也寫明。需要外部查證，我沒查：官方文件那兩句引句只來自 subagent 回報，主對話沒核對（stub.md 已自述）。
- skills 目錄部署時 AGENTS.md 與 stub CLAUDE.md 一併進 ~/.claude/skills/<名字>/：dd-loop、plan-review 的 AGENTS.md 已寫明，我沒再查安裝腳本是否有排除規則。

What I ran
- Read lessons.md 與 s4-diff.txt 全部，Read 範圍到 1898 行。
- `git ls-files | grep -c 'AGENTS.md$'` → 31；對 31 份 CLAUDE.md 逐份比對內容，31 份都是 stub，另有 templates/global/CLAUDE.md 不是。
- 數 docs/measurements 子目錄與含 AGENTS.md 的子目錄 → 18／17。
- `git tag --list 'v*' --sort=-v:refname | head -3`、`git show v1.6.22:scripts/githooks/claude-md-max-bytes | tail -1` → v1.6.22、48000。
- `git grep` 掃：`根目錄 CLAUDE.md 大小上限`（舊 step 名）、`<目錄>/CLAUDE.md` 路徑、`根目錄 CLAUDE.md`、`@AGENTS.md|一行…|stub`（範圍 README×2、UPGRADING、DD_PIPELINE_ARCHITECTURE、commands、skills、scripts、install-dd-pipeline.sh）、`本目錄|同目錄…CLAUDE.md`。
- `grep -n '\$[0-9]' skills/*/SKILL.md commands/*.md` → 無輸出。
- `grep -n '^## ' CHANGELOG.md` 加 `git diff … -- CHANGELOG.md | grep -c '^@@'` → 未發布區塊 19–84，diff 只有 1 個 hunk，在其中。
- 讀 scratchpad/s43b 的 judge.py、prompt.txt，以及 E1、E3、R2 的 result 欄位（python3 -I，唯讀）。
- 讀 scripts/AGENTS.md:25–32、commands/dd-agents.md:30–72、README.md:138–141。
````

## 處置

- [Important] 架構文件 CI 防線表的舊 step 名：採納，已改。
- [Important] 載入宣稱漏帶限制的四處：第 1 處（架構文件「核心工作法」那句）採納，補了限制；第 2 處（`commands/dd-agents.md` 完成訊息）採納，加一條叫使用者之後從根目錄開。這一句沒有乾跑。第 3 處（兩份 README 的 `/dd-agents` 指令列）駁回：同一份 README 的 gate 條列已經有限制，指令列是一行摘要。第 4 處（安裝完成訊息、`commands/dd-init.md` 蓋章輸出那行）駁回：審查者自己判可不補；動 `dd-init.md` 的區塊外文字不必跳 rev，但那一行講的是同目錄的載入，沒有錯。
- [Important] `docs/measurements/AGENTS.md` 那句條件寫得比量到的寬：採納，改成帶上「上層有 `CLAUDE.md`」的條件，並寫明都沒有 `CLAUDE.md` 時沒量過。
- [Important] 設計文件「兩份都載入」：採納，改成列出幾發裡幾發。
- [Important] 量測紀錄「見同層 `CLAUDE.md`」：採納，已改；同型的指標照 c 那份一起掃。
