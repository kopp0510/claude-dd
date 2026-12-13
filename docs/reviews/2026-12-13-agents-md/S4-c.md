# S4 審查報告 c（派工時的代號 B，sonnet（`claude-sonnet-5-5`））

## 派工

Workflow 腳本給它的 prompt 是「先用 Read 讀 `<scratchpad>/s4-rev-B.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者。唯一的職責：找漏洞，每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。不寫優點。
專案根目錄：<repo>（Claude Code 設定庫）。審查範圍：段落 S4，git diff c6dd152 HEAD，外加一處還沒 commit 的設計文件補句。
材料檔：<scratchpad>/s4-diff.txt（1897 行，有些行很長）。用 Read 的 offset／limit 每次 100 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份；沒被改到的檔照常讀專案。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段有鑑別力測試、0 紅的結果、識別符改名、清單的分母）。
背景事實（不是結論）：這一段把 claude-dd 自己的 31 份 CLAUDE.md 轉成「AGENTS.md 放內容、CLAUDE.md 只留一行 @AGENTS.md」（templates/global/CLAUDE.md 不轉）；讀根目錄記憶檔內容的地方改讀 AGENTS.md；文件裡指向本 repo 記憶檔的路徑改成 AGENTS.md；之後用 claude -p 實測載入，量到「一行檔在 session 工作目錄的上層時，AGENTS.md 沒進 context」，使用者 2026-12-14 選擇維持一行檔並寫明限制。
材料檔第 4 節列的驗證已經跑過、輸出照貼在那裡：不要重跑測試、CI、claude -p。可以讀檔、grep、git log／show、跑唯讀的小指令。不改任何檔、不 commit。只用手上的資料判斷，需要外部查證的列出來交回。
交回格式：第一行「Critical N / Important N / Smells N」與範圍；每條發現寫 [級別] 檔案（引原文定位，不要只給行號）、失敗情境、證據；最後兩節「Not reported」（看過判斷不算問題的）與「What I ran」。報告直接用文字交回，不要寫成檔。
你這一份的重點：改得全不全、有沒有改錯。①repo 裡還有沒有「讀本 repo 根目錄或子目錄 CLAUDE.md 內容」的程式、CI step、腳本沒跟著改（轉換後那些檔只剩一行）：拿判準掃（誰 grep／cat／wc／awk 一個叫 CLAUDE.md 的 repo 檔），不要只看 diff。②指標改寫：有沒有把測試 fixture 的路徑、講使用者專案的句子、講歷史（「從根目錄 CLAUDE.md 搬來」）的句子誤改成 AGENTS.md；有沒有該改而沒改、現在指到一行檔的指標（部署內容 skills/、commands/、scripts/、templates/ 裡叫模型去讀本 repo 某份 CLAUDE.md 的句子尤其要看）。③改過的每個 <路徑>/AGENTS.md 指標指的那份檔裡，真的有引用句說的那一節或那個條目嗎（抽查至少 8 處，引原文）。④ci.yml：改名的 step 與 ck 標籤，別處（根目錄 AGENTS.md、DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md）引用它們的字有沒有對上。
````

## 發現

逐字（本機路徑已換成 `<repo>`、`<scratchpad>`、`~`）：

````
Critical 0 / Important 6 / Smells 0 — 段落 S4，git diff c6dd152 HEAD 加上未 commit 的設計文件補句，審的是「改得全不全、有沒有改錯」

沒有讀本 repo 根目錄或子目錄 CLAUDE.md 內容的程式、CI step 或腳本漏改（掃描方法在 What I ran）。下面六條都是文件指標或描述沒跟上。

[Important] <repo>/skills/security-audit/AGENTS.md 的「從上游更新」步驟 3 會刪掉本檔
  Failure: 照第 3 步做，「刪掉本目錄裡 `LICENSE.txt`、`CLAUDE.md` 以外的檔」會把這份 AGENTS.md（現在放內容的檔）連同其他檔一起刪掉，只留那行 stub。第 4 步的 `diff -r` 預期也錯：現在 `Only in` 會多出 AGENTS.md。
  Evidence: 第 11 行「只剩上面兩處插入與 `Only in` 的 `LICENSE.txt`、`CLAUDE.md`」，第 20 行「刪掉本目錄裡 `LICENSE.txt`、`CLAUDE.md` 以外的檔」，第 22 行同第 11 行。這份檔在 diff 裡只被改了一行（「根目錄 AGENTS.md」）。

[Important] <repo>/AGENTS.md:120 引用的 CI `ck` 標籤已改名
  Failure: 照這句 grep CI 輸出或 ci.yml 找 `CLAUDE.md dd 指令總數`，找不到，因為這次 diff 已把標籤改成 `AGENTS.md dd 指令總數`。
  Evidence: AGENTS.md 第 120 行「（`CLAUDE.md dd 指令總數`、`CLAUDE.md NS command 總數` 兩個 `ck`）」。ci.yml 現在是 `ck "AGENTS.md dd 指令總數"`、`ck "AGENTS.md NS command 總數"`。

[Important] <repo>/DD_PIPELINE_ARCHITECTURE.md:300 引用的 CI step 名稱已改名
  Failure: 這一格前半寫「根目錄 AGENTS.md 大小上限」，括號裡又寫「「根目錄 CLAUDE.md 大小上限」那一步只跑不帶參數的」，指向一個已不存在的 step 名。
  Evidence: ci.yml 現在是 `- name: 根目錄 AGENTS.md 大小上限（以最新 v* tag 那一版的上限為準）`。

[Important] 指到現在只剩一行的 `CLAUDE.md` 的指標，在這次被改到內容的活文件裡
  Failure: 跟著指標讀只會讀到 `@AGENTS.md` 一行（Read 工具不展開 import），拿不到「已知的坑」「Hooks 段」之類的內容。
  Evidence（每處都是 HEAD 原文）:
  - AGENTS.md:49「`measurements/` …… 它的 `CLAUDE.md` 是跑 `claude -p` 實驗的做法與已知的坑」。這份檔的 hunk 只改到第 34、42、72…行，沒改到這行。
  - skills/self-improving-agent/AGENTS.md:74 和 :79「(see `hooks/CLAUDE.md`)」。
  - skills/self-improving-agent/hooks/AGENTS.md:61「`../CLAUDE.md`（Hooks 段）」（:69 的「已從 `../CLAUDE.md` 拿掉」是歷史敘述）。

[Important] 實驗目錄與量測紀錄裡「先 Read `docs/measurements/CLAUDE.md` 整份」這類指令式指標沒改
  Failure: CHANGELOG 說「17 個實驗目錄的內文沒改」是刻意的，但這幾處是給下一個跑實驗的人的做法指示，不是歷史報告。照做讀到的是一行檔，會漏掉「已知的坑」，那一節正是這段新增了子目錄限制的地方（docs/measurements/AGENTS.md 新增的那條）。
  Evidence:
  - docs/measurements/2026-11-17-dd-stop/AGENTS.md:60「先 Read `docs/measurements/CLAUDE.md` 整份（「已知的坑」每一條）」，同檔 :50 也有。
  - docs/measurements/2026-10-29-adhd-style/AGENTS.md:16。
  - docs/measurements/2026-10-30-dd-loop-trigger/AGENTS.md:8。
  - docs/measurements/2026-11-14-security-audit-trial/AGENTS.md:23 和 …-trigger/AGENTS.md:22 的 `skills/security-audit/CLAUDE.md` 分支清單。
  - 不在那 17 個目錄裡的兩份頂層量測文件：docs/measurements/2026-11-19-global-6.2-retry.md:17「見 `docs/measurements/CLAUDE.md`「已知的坑」」；docs/measurements/2026-12-13-agents-md-stub.md:9「見同層 `CLAUDE.md`「已知的坑」」（這份在本段 diff 裡新增了內容，這行沒改）。

[Important] <repo>/DD_PIPELINE_ARCHITECTURE.md:199 的無條件宣稱沒補上本段的已知限制
  Failure: 讀的人會以為轉過的專案從任何子目錄開 Claude Code 都載得到上層 AGENTS.md。使用者 2026-12-14 的決定列了五處要寫限制（UPGRADING、兩份 README、commands/dd-agents.md、CHANGELOG、docs/measurements/AGENTS.md），架構文件講「不用改 Claude Code 的設定」的就是這一句，卻不在名單裡。
  Evidence: 「用 `/dd-agents` 轉過的專案不用改 Claude Code 的設定：每個目錄那份一行的 `CLAUDE.md` 會把同目錄的 `AGENTS.md` 帶進來。」同文件沒有限制那句。commands/dd-agents.md:9 與 UPGRADING.md:101 的類似無條件句，同檔另有限制句緊跟著，所以沒列。

Not reported:
- 轉換本身（31 份、stub 內容、內容逐位元組相同、templates/global/CLAUDE.md 沒動）採用材料檔第 0 節與第 4 節的結果，沒重核。
- 抽查 ③ 改過的指標，指到的節或條目都在，共查 13 處：scripts/AGENTS.md「此層慣例」「暫停旗標」「根目錄的 stub 不可以靜靜變回全文」「已知的繞過路徑」④「退化政策」「記憶檔名自動偵測與 AGENTS 模式」、tests/AGENTS.md「T2 守的輸入類別」「恆真」、docs/measurements/AGENTS.md「測 skill 會不會自己叫」「已知的坑」「量 agent 指令本體」、根目錄 AGENTS.md「開發本 repo」「Skill hook 路徑規範」「新增 Skill 步驟」「第三方 Skill / Agent 收編檢查清單」「觸發時機」、skills/gate-guard/hooks/AGENTS.md「與上層的關係」、skills/tech-diagram-gif/scripts/AGENTS.md 字級那條、scripts/githooks/AGENTS.md「情境與變異對照」「繞得過的路」「改這三個檔之前」。
- 部署內容沒有指到一行檔的指標：skills/dd-loop 與 plan-review 的 SKILL.md、兩支 workflow.js 都改成「本目錄的 AGENTS.md」，安裝腳本整個 skill 目錄 `cp -r`，所以部署後 AGENTS.md 在。其餘 commands/、scripts/、templates/、agents/、rules/ 提到 CLAUDE.md 的句子都在講使用者專案或全域檔，不是指本 repo 的檔。
- 沒有誤改：test-gate.sh ⑯ 裡 fixture 的 `scripts/CLAUDE.md`、`scripts/githooks/CLAUDE.md` 保留 CLAUDE.md 是對的（測試 repo 沒轉換，scripts/githooks/AGENTS.md 的對照表也這樣寫）。「從根目錄 CLAUDE.md 搬來」這類歷史句、docs/designs、docs/reviews 沒被誤改。
- docs/measurements/2026-10-24-s4-inputs/prepare.py 與 s5-inputs/prepare.py 寫死 `!= "CLAUDE.md"`：歷史實驗腳本，不報。
- ci.yml 的箭頭掃描用 `git ls-files '*.md'`，AGENTS.md 自動納入，不需改。
- 沒驗：docs/measurements/AGENTS.md:969 說「既有實驗的 run.sh 只刪 CLAUDE.md」，我 grep `name CLAUDE.md` 在 docs/measurements/*/*.sh 沒命中，不確定那句指哪支 run.sh，需要回頭確認。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 讀完
- Read s4-rev-B.txt 與 s4-diff.txt（1897 行，每次 100 行讀到最後）→ 讀完
- git ls-files 篩 AGENTS.md／CLAUDE.md 成對檔 → 31 對加 templates/global/CLAUDE.md
- grep 掃 tests/*.sh、scripts/*.sh、install-dd-pipeline.sh、ci.yml、scripts/githooks 中讀 repo CLAUDE.md 的 cat/grep/wc/awk → 只有 templates/global/CLAUDE.md（install 與 ci.yml 第 283、323、511 行）和 fixture 用法，沒有讀 repo 根目錄或子目錄 CLAUDE.md 內容的程式
- git grep 掃 skills、commands、scripts、templates、agents、tests、README、UPGRADING、DD_PIPELINE_ARCHITECTURE 與全部 AGENTS.md 中「路徑/CLAUDE.md」「同目錄/根目錄 CLAUDE.md」寫法 → 上列六條
- git grep 掃 `根目錄 CLAUDE.md 大小上限`、`CLAUDE.md … 總數`、`數字宣稱一致性（` → ARCH:300、AGENTS.md:120 兩處過期，ci.yml:108 與 CHANGELOG 已對上新名
- 對 13 個被引用的節標題與條目跑 grep -cF 與 sed 抽讀 → 全部 ≥1
- sed 讀 skills/security-audit/AGENTS.md 第 9–23 行 → 確認第 11、20、22 行原文
- git grep 掃 `帶進|載入同目錄|靠它載入` → 只有 ARCH:199 缺限制句
- 沒跑任何測試、CI、claude -p，沒改任何檔
````

## 處置

- [Important] `skills/security-audit/AGENTS.md`「從上游更新」會刪掉本檔：採納，三處清單都加上 `AGENTS.md`。
- [Important] 根目錄 `AGENTS.md` 引的兩個 `ck` 標籤：採納，已改。
- [Important] 架構文件的舊 step 名：採納，已改。
- [Important] 指到一行檔的指標（根目錄 `AGENTS.md` 講 `measurements/` 那句、`skills/self-improving-agent/AGENTS.md` 兩處、它的 `hooks/AGENTS.md` 一處）：採納，已改；`hooks/AGENTS.md` 另一處「已從 `../CLAUDE.md` 拿掉」是講當時的事，沒改。
- [Important] 實驗目錄與量測紀錄裡的指令式指標：採納。`docs/measurements/` 底下各實驗目錄的 `AGENTS.md` 與第一層的量測紀錄，指到 `docs/measurements/CLAUDE.md` 的路徑改成 `AGENTS.md`；兩個 security-audit 實驗目錄的 `AGENTS.md` 指到 `skills/security-audit/CLAUDE.md` 的也改。沒改的：`2026-11-30-step8-workflow.md`、`2026-11-14-session-cost.md`（講當時那份檔的內容或行數）、實驗目錄裡的 `README.md`、`check.sh`、`results.txt`、`reports/`（當時的輸出與判定）。`CHANGELOG.md` 那句「17 個實驗目錄的內文沒改」跟著改寫。
- [Important] 架構文件那句無條件宣稱：採納，補了限制。
- 沒驗的那一條（「既有實驗的 run.sh 只刪 CLAUDE.md」指哪支）：主對話查了，`git grep -n "mindepth 2" -- docs/measurements` 只命中 `docs/measurements/AGENTS.md` 自己，repo 裡沒有那樣寫的 `run.sh`；那句改成照實寫。
