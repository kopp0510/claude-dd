# S2 審查報告 b（審查者 A，opus）

範圍：`2fbfc2a..0993e34`。2026-12-13，Workflow 平行派出的三個 `code-reviewer` 之一。本機路徑已換成 `<repo>`、`<scratchpad>`。

## 派工

Workflow 給它的 prompt 只有一句：讀派工檔、照做、交回報告全文。派工檔內容：

````
你是 code-reviewer，審 claude-dd 這個 repo（<repo>）的一段改動。職責：找漏洞。每條發現都要附證據（檔名加你引的原文、或你實跑的指令與輸出）；沒證據的不算。只用手上的資料判斷，需要外部查證的另外列出來交回。

材料在 <scratchpad>/s2-diff.md（共 1739 行）。用 Read 的 offset／limit 每次 300 行，讀到最後一行為止（Read 一次讀太多會靜靜截斷、不報錯）。scripts/dd-agents-md.sh、tests/test-dd-agents.sh、commands/dd-agents.md 一律讀材料裡 ③ 那一份；其他檔照常讀工作目錄。材料 ④ 是已經跑過、已確認的驗證，不要重跑整組測試。

審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 有「擋誤用的機制」、鑑別力測試與變異對照）。

背景：這段把專案記憶檔從 CLAUDE.md 轉成「AGENTS.md 放內容、同目錄留一份只寫 @AGENTS.md 的 CLAUDE.md（stub）」。設計在 docs/designs/2026-12-13-agents-md-design.md（S2 與測試清單 T-A1–T-A12）；gate 那一半（scripts/check-claude-md.sh 的 AGENTS 模式）是上一段 S1 做的，這段沒改它。專案規則在根目錄與 scripts/、tests/ 的 CLAUDE.md。

限制：不要改 repo 裡任何檔、不要 commit、不要跑 ./install-dd-pipeline.sh。要實跑就在 <scratchpad>/rv-<你的代號>/ 底下自己開拋棄式 git repo，把腳本複製過去跑（腳本找的是跟自己同目錄的 check-claude-md.sh）；跑完不用清。指令一律設好會結束的範圍，不要用 | head、| tail 接可能不結束的指令。

報告格式：Critical / Important / Smells 三級，每條：位置、問題、證據、具體失敗情境。最後兩節照寫：Not reported（你看過、判斷不算問題的）、What I ran（實跑的指令與結果）。不要把報告寫成檔，直接交回文字。

你的代號 A。重點：tests/test-dd-agents.sh 與它要測的 scripts/dd-agents-md.sh —— 每一則斷言成立時到底證明了什麼；有沒有恆真的、為了錯的理由通過的、快照取在被測指令之後的；變異對照表（scripts/CLAUDE.md 的 dd-agents-md.sh 條目）每一列的「紅在哪」與材料 ④ 的實跑對不對得上；scripts/CLAUDE.md 列的「沒有測試的」之外還有哪些行為沒被釘住；設計文件 T-A1–T-A12 有沒有哪一則沒被測到。
````

## 發現

逐字原文：

````
Critical 0 / Important 5 / Smells 0 — 範圍 2fbfc2a..0993e34，主要看 tests/test-dd-agents.sh 與 scripts/dd-agents-md.sh（讀材料 ③）、scripts/CLAUDE.md 的變異對照表、設計文件 T-A1–T-A12

[Important] tests/test-dd-agents.sh:278-279（A13）`said "z/CLAUDE.md"`、`said "a/CLAUDE.md"` 不管腳本怎麼寫都會過
  問題：`--apply` 一開始就把分類清單印出來（dd-agents-md.sh:143-144 的 `list "$to_convert"`，`--plan` 和 `--apply` 都跑），a/CLAUDE.md、z/CLAUDE.md 兩個路徑在 fail_at 之前就已經在輸出裡了。
  失敗情境：fail_at 改成不印失敗的檔名，或不印 done_list（「已經轉好、已 git add 的」那份清單），這兩則照樣綠。commands/dd-agents.md 步驟 5 要模型轉述的正好是這份清單，結果沒有任何一則斷言釘住它。
  證據：rv-A/h2 實跑 `--apply`（z/ 設 555），rc=5，輸出第 2-4 行就是「  CLAUDE.md / a/CLAUDE.md / z/CLAUDE.md」，然後才是 fail_at 的段落。要改成比對只在那一段出現的字串，例如「轉到 z/CLAUDE.md 時失敗」，或「已經轉好、已 git add 的」加上它下一行的 a/CLAUDE.md。

[Important] tests/test-dd-agents.sh:245（A12）`said "a/CLAUDE.md"` 也不管腳本怎麼寫都會過
  問題：原意是確認 gate 印的欠帳清單有被轉印出來，但 a/CLAUDE.md 本來就在「要轉的」清單裡。
  證據：材料 ④ 的 C8（不查欠帳）明細裡紅的是 exit、untouched、「先補完」，`said "a/CLAUDE.md"` 沒有出現在 ❌ 裡，也就是變異版照樣綠。拿掉 `printf '%s\n' "$owed_out" | sed …` 那行（dd-agents-md.sh:206），整組沒有一則會紅。要改成比對 gate 輸出才有的字（例如 gate 欠帳訊息的開頭句），或比對「gate 的欠帳檢查（這次沒有 commit 被擋）」。

[Important] tests/test-dd-agents.sh:159-171（A7）「CLAUDE.local.md 沒變」「沒有多出 AGENTS.local.md」通過的理由不是它們要測的東西
  問題：測試的 .gitignore 裡寫了 `CLAUDE.local.md`，所以 `ls-files --exclude-standard` 本來就列不出這個檔。真正擋住它的是 dd-agents-md.sh:99 的檔名過濾 `CLAUDE.md|*/CLAUDE.md`，但這個過濾在測試裡從頭到尾沒被用到。
  失敗情境：有人把過濾放寬（例如也收 `CLAUDE.local.md`），A7 照樣全綠。這種專案很常見：CLAUDE.local.md 沒進版控、也沒被 ignore。
  證據：表上「連被 ignore 的也列 → A7 四則」，配合 ④ C14 的 ❌=4 推算，紅的是 exit 碼（未追蹤的 ignored 路徑 `git add` 失敗，回 5）、ig/ 兩則、根目錄 stub 一則，CLAUDE.local.md 那兩則沒紅。rv-A/h5（未追蹤、沒被 ignore 的 CLAUDE.local.md）跑現行腳本是對的（rc=0、內容不變），只是沒有測試守著。建議補一個不寫 .gitignore 的對照。

[Important] scripts/CLAUDE.md 的 dd-agents-md.sh 變異對照表有兩列列的紅燈比 ④ 實跑少
  - 「不 git add」那列寫的是「A1、A9、A11 的『已 staged』」。A1 的 8 則裡，AGENTS.md 那 3 則由 `git mv` 先 stage 了，會綠，所以最多紅 5+1+1=7，但 ④ C11 是 ❌=8。漏掉的是 A13「a/CLAUDE.md 已 staged」：rv-A/h1 實跑同一個變異，`git diff --cached --name-status` 只有 `R100 a/CLAUDE.md a/AGENTS.md`，a/CLAUDE.md 不在 index。
  - 「轉完自己 commit」那列寫的是「A1 的『已 staged』與『沒有自己 commit』」，最多 9 則，但 ④ C15 是 ❌=16。各個「commit 過得了 gate」那幾則（A1/A5/A9/A10/A11/A13）都會因為沒東西可 commit 回 1，表上沒列。
  失敗情境：之後有人拿這張表判斷「多紅了幾則算不算回歸」，會把這些本來就該紅的誤判成新問題。

[Important] 下面幾個行為沒有任何一則斷言釘住，scripts/CLAUDE.md「⚠️ 沒有測試的」也沒列
  ①內文提到 CLAUDE.md 的行數：mentions()、--plan 印的那段、--apply 的 `sed 's|CLAUDE\.md：|AGENTS.md：|'`。A3 的根目錄內容特地寫了「提到 CLAUDE.md 一次」，卻沒有 said 去比對。commands/dd-agents.md 步驟 8 靠的就是這段輸出。
  ②`--exclude` 擋住「缺 stub」那一組（dd-agents-md.sh:123 `excluded "${d}CLAUDE.md" && continue`）：A10 沒有只放 AGENTS.md 的目錄，A11 沒帶 --exclude，拿掉這行 0 紅。rv-A/h3 實跑現行版是對的（`--plan --exclude k` 沒列 k/CLAUDE.md）。
  ③工作區只有 staged、沒有 unstaged 的改動：A8 只改了沒 stage 的 x.sh，拿掉 `gitq diff --cached --name-only` 那一半 0 紅。rv-A/h4 實跑現行版 rc=3，行為正確。
  ④A5 的「只補 stub」沒驗 a/CLAUDE.md 有 staged，也沒驗輸出列在「只補 stub 的」那一組。

Not reported
- T-A1–T-A12 每一則在 A1–A12 都找得到對應的斷言，沒有漏測的編號。
- `staged()` 看的是 `diff --cached --name-only`，不是檔案內容。查過：有 rename 偵測時舊路徑不會出現，h1 已驗證，這個判法有效。
- 「不查 gate 在不在」只紅 1 則，而且紅在 shell 錯誤偵測：拿掉這個檢查後，跑不存在的 gate 回 127，照樣走 refuse、exit 3，什麼都沒改，行為一樣，所以不算缺陷。
- 「不擋 symlink」(6)、「內容不同也當相同」(5)、「不查暫停」(4)、「不查 docfile」(5)、「不查欠帳」(7) 照讀碼推算都對得上 ④。
- ④ 第 1729 行 C19 印的是「實際 exit 」，後面沒有數字。照 run() 的寫法 got 一定是數字，我判斷是材料擷取時被截斷了，沒去查。
- is_stub 和 gate 的那份逐字比對過，目前一樣。

What I ran
- 在 rv-A/ 開拋棄式 repo，複製現行的 dd-agents-md.sh 和 gate，另做一份「convert_one 的 git add 換成 :」的變異副本（`grep -c '^    :$'` → 1，確認變異有改進去）
- h1 變異版 --apply → rc=0；diff --cached 只有 R100 CLAUDE.md→AGENTS.md、a/CLAUDE.md→a/AGENTS.md；`git show :a/CLAUDE.md` → 不在索引中
- h2 現行版 --apply，z/ 設 555 → rc=5；分類清單（含 a/CLAUDE.md、z/CLAUDE.md）在 fail_at 之前就印了
- h3 現行版 --plan --exclude k（k/ 只有 AGENTS.md）→ rc=0，沒列出 k/CLAUDE.md
- h4 現行版 --apply，只有 staged 的 x.sh → rc=3
- h5 現行版 --apply，有未追蹤、沒被 ignore 的 CLAUDE.local.md → rc=0，檔案內容沒變，也沒有多出 AGENTS.local.md
- 沒有重跑整組測試，也沒有改 repo。
````

## 處置

查證與重疊項在 `S2-judge.md`。

- A1（A13 兩則 `said` 恆真）：採納（Important）。改成 `said "轉到 z/CLAUDE.md 時失敗"` 與「失敗訊息列出已經轉好的那一份」（只看「已經轉好、已 git add 的」之後的輸出）。變異「失敗時不印已經轉好的清單」只紅後者。
- A2（A12 的 `said "a/CLAUDE.md"` 恆真）：採納（Important）。改成 `said "gate 的欠帳檢查（這次沒有 commit 被擋）"` 與 `said "未同步更新"`（gate 自己印的字）。變異「不印 gate 的欠帳清單」只紅後者。
- A3（A7 的 CLAUDE.local.md 被 .gitignore 擋在清單外）：採納（Important）。加一個沒有 .gitignore 的對照 repo（a7b），另放一份 `n/MY-CLAUDE.md`。變異「檔名比對放寬」紅三則。
- A4（變異表兩列少列）：採納（Important）。整張表照修正後重跑的輸出重寫，不再只列第一版看到的那幾則。
- A5（四個沒釘住的行為）：採納（Important）。①A3 加 `said "  CLAUDE.md：1 行"`、`--apply` 後 `said "  AGENTS.md：1 行"` ②A11 加 `--plan --exclude k` 的 `not_said` ③A8 加「改動已經 staged」——第一版 staged 的是程式碼，變異 0 紅（gate 在欠帳那一關照樣擋），改成 staged 文件才有紅 ④A5 加「已 staged」與組名的 `said`。
