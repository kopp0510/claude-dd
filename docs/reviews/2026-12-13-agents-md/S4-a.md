# S4 審查報告 a（派工時的代號 A，opus（`agent-*.meta.json` 的 `model` 是 `opus`））

## 派工

Workflow 腳本給它的 prompt 是「先用 Read 讀 `<scratchpad>/s4-rev-A.txt` 整份，照它做，照它規定的格式交回完整報告。」那個檔的內容：

````
你是程式碼審查者。唯一的職責：找漏洞，每條附證據（檔案與原文、或你跑的指令與輸出），沒證據不算。不寫優點。
專案根目錄：<repo>（Claude Code 設定庫）。審查範圍：段落 S4，git diff c6dd152 HEAD，外加一處還沒 commit 的設計文件補句。
材料檔：<scratchpad>/s4-diff.txt（1897 行，有些行很長）。用 Read 的 offset／limit 每次 100 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份；沒被改到的檔照常讀專案。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段有鑑別力測試、0 紅的結果、識別符改名、清單的分母）。
背景事實（不是結論）：這一段把 claude-dd 自己的 31 份 CLAUDE.md 轉成「AGENTS.md 放內容、CLAUDE.md 只留一行 @AGENTS.md」（templates/global/CLAUDE.md 不轉）；讀根目錄記憶檔內容的地方改讀 AGENTS.md；文件裡指向本 repo 記憶檔的路徑改成 AGENTS.md；之後用 claude -p 實測載入，量到「一行檔在 session 工作目錄的上層時，AGENTS.md 沒進 context」，使用者 2026-12-14 選擇維持一行檔並寫明限制。
材料檔第 4 節列的驗證已經跑過、輸出照貼在那裡：不要重跑測試、CI、claude -p。可以讀檔、grep、git log／show、跑唯讀的小指令。不改任何檔、不 commit。只用手上的資料判斷，需要外部查證的列出來交回。
交回格式：第一行「Critical N / Important N / Smells N」與範圍；每條發現寫 [級別] 檔案（引原文定位，不要只給行號）、失敗情境、證據；最後兩節「Not reported」（看過判斷不算問題的）與「What I ran」。報告直接用文字交回，不要寫成檔。
你這一份的重點：實驗與測試證明了什麼。①載入實測：設計文件先寫死的判定、五臂的設計、judge.py 的判法（<scratchpad>/s43b/judge.py，可以讀它與各發 jsonl 核）量到的是不是文件宣稱的事；docs/measurements/2026-12-13-agents-md-stub.md「2026-12-14 補測」、CHANGELOG、UPGRADING、README 的說法有沒有超出量到的（例如把 claude -p 的結果講成所有 session、把探索臂講成結論）。②tests/test-gate.sh ⑯ 改名之後，每一則還在測它說的事嗎（fixture 的 scripts/ 仍放 CLAUDE.md、根目錄沒有一行檔）；兩個變異的結果支不支持 scripts/githooks/AGENTS.md 那張表的說法。③claude-md-size.sh 改量 AGENTS.md 之後，有沒有新的繞過路徑沒寫進文件。
````

## 發現

逐字（本機路徑已換成 `<repo>`、`<scratchpad>`、`~`）：

````
Critical 0 / Important 3 / Smells 0 — 段落 S4（git diff c6dd152 HEAD，加上設計文件還沒 commit 的補句），重點看實驗、測試⑯、大小上限

[Important] README.md 與 README.zh-TW.md 那條「記憶檔名自動偵測」新加的已知限制，把只用 `claude -p` 量到的結果寫成所有 session 都會這樣。英文版原文：「known limit: when Claude Code is started from a subdirectory of the project, a one-line file in a directory above does not bring its AGENTS.md in」。繁中版原文：「已知限制：從專案的子目錄開 Claude Code 時，上層的一行檔不會把 `AGENTS.md` 帶進來」。兩份都沒寫是 `claude -p` 量的，也沒提互動 session 的批准對話框。CHANGELOG、UPGRADING、commands/dd-agents.md 的主句同樣是不帶條件的「上層那幾份 `AGENTS.md` 不會進 context」，條件只放在括號裡。
  Failure: 量到的只有 `claude -p`、haiku、2.1.346（s43b 的 15 發都是）。設計文件自己判定裡寫的「這一批量不到的：互動 session（有沒有批准的對話框、批准之後會不會載入）」沒有帶進 README。另外，measurement 檔引的官方文件句子說，互動 session 遇到外部 import 會跳批准對話框，而「If you decline, the imports stay disabled and the dialog doesn't appear again」。使用者在子目錄開互動 session 看到對話框時，README 告訴他反正載不進來，他可能就按拒絕，而拒絕是永久的。這段文件既沒有量過互動 session 的行為，也沒告訴使用者該按哪個。
  Evidence: 材料檔 197、210 行（兩份 README 的 diff）；222 行（UPGRADING）；242 行（dd-agents.md）；1628–1630 行（官方引句由 subagent 讀回，「主對話沒有自己開那一頁核」）；s43b/*.jsonl 全部是 `claude -p` 的輸出。

[Important] scripts/githooks/AGENTS.md 寫「根目錄 `CLAUDE.md` 這支不量：把內容寫回它的 commit 由 gate 擋（…例如 `SKIP_DOC_CHECK=1` 的 commit），CI 這一步不查」。DOC 換成 AGENTS.md 之後，根目錄 CLAUDE.md 變大在 gate 沒跑到的 commit 上就完全沒人管，這次文件只寫了 SKIP 一種。
  Failure: 根目錄 CLAUDE.md 保留 `@AGENTS.md` 那一行，再加幾萬 bytes 內容（`AGENTS.md` 還在）。經過 `--no-verify`、沒設 hooksPath 的 clone、cherry-pick／merge／rebase／revert／am、或 `/dd-stop on` 暫停中的 commit 時，gate 都沒有跑，所以 `left_mode` 擋不到。大小檢查量的是 AGENTS.md，沒變。CI 那一步也只量 AGENTS.md，照樣綠。轉換之前，CI 不管 commit 走哪條路都量得到根目錄記憶檔，現在這條後備防線對 CLAUDE.md 沒有作用。另外文件寫的「取消轉換的路」（同一個 commit 把內容寫回 CLAUDE.md 並 `git rm` AGENTS.md）gate 本來就放行；這時 `--staged` 量到 new=0 ≤ old，exit 0，CLAUDE.md 多大都過 pre-commit，CI 要到「找不到 AGENTS.md」才紅，而那個訊息跟大小無關。
  Evidence: claude-md-size.sh 的 `DOC=AGENTS.md` 與 `[ "$new" -le "$old" ] && exit 0`（材料 1301、1369–1372 行）；scripts/AGENTS.md:25–27（`left_mode` 只在 gate 跑的時候擋，「取消轉換的路：同一個 commit 把根目錄 `AGENTS.md` 也 `git rm` 掉」）；scripts/AGENTS.md:29（擋不到的 ①：SKIP 與暫停中整段不跑）；CHANGELOG 新條目寫的已知限制也只有 SKIP 一種（材料 112 行）。

[Important] DD_PIPELINE_ARCHITECTURE.md 的 CI 防線表裡，gate 情境測試那一列的右欄還寫「（pre-commit 跑的；「根目錄 CLAUDE.md 大小上限」那一步只跑不帶參數的）」。這一段已經把 CI step 改名成「根目錄 AGENTS.md 大小上限」，同一列的左欄也改了，右欄漏改。
  Failure: 讀者照那個名字去 ci.yml 找，找不到那一步。
  Evidence: 材料 175 行；`git grep -n '根目錄 CLAUDE.md 大小上限' HEAD -- . ':!docs'` 命中 DD_PIPELINE_ARCHITECTURE.md:300（另外兩處命中，CHANGELOG:273 是已發布區塊、scripts/githooks/AGENTS.md:15 引的是舊設計文件的節名，都屬歷史，不算）。

Not reported
- 判定有沒有先寫死：7aa7752 的 commit 時間是 00:51:50，s43b 第一份 jsonl（R1）是 00:52:08，探索臂 s43c 在 00:54 之後，順序對。
- judge.py 的判法：只看最後一個 result 的文字裡有沒有那個字串，同時數工具呼叫數與 permission_denials，跟判定寫的條件一致。
- 我重印了各發回覆來核：E1、E2、G1 明講上層 AGENTS.md「本體沒有載入」；J 的代號是 PROBE-LIME-3310，表上寫「代號 2 發都有」是對的；H、K 跟表上一致。
- R 臂只有 2／3 發答出根目錄那一句（R2 整題答「沒有」），所以設計文件寫的「從 repo 根目錄開的 session 兩份都載入」靠的是 2／3 加上第一批的 1／2。量表上照實寫了 2／3。S 臂 0／3 的結論還靠 S1 自己講明「那份 AGENTS.md 的內容不在我的 context 裡」，所以不判成問題。
- test-gate ⑯ 的 fixture 仍然只放 `scripts/CLAUDE.md`、`scripts/githooks/CLAUDE.md`，根目錄沒有一行檔，所以 gate 跑在 CLAUDE.md 模式。Q 仍然測得到「大小檢查之後 gate 有跑」。tests/AGENTS.md 已寫明「測試 repo 沒有轉換」。
- 「拿掉 cd $top」那個變異，現在是因為 fixture 的 scripts/ 底下沒有 AGENTS.md、被測腳本印「找不到 AGENTS.md」才變紅。這是被測腳本給了錯的結果，不是測試本身壞掉，鑑別力成立。githooks/AGENTS.md 表上那一格的說法與材料 §4 的輸出一致。
- DOC 改回 CLAUDE.md 的變異 54 則紅、從 A 開始，表示改名之後的斷言有牙。
- docs/measurements/2026-12-13-agents-md-stub.md 舊段落裡的「見同層 `CLAUDE.md`「已知的坑」」是 12-13 當時的紀錄，CHANGELOG 已說明歷史紀錄不改。
- 需要外部查證的：`https://code.claude.com/docs/en/memory.md#import-additional-files` 那兩句引文原文，以及互動 session 批准之後外部 import 會不會載入（主對話沒有核過）。

What I ran
- Read 材料檔 <scratchpad>/s4-diff.txt 1–1898 行、~/.claude/skills/dd-loop/lessons.md、scripts/AGENTS.md:20–31 → 已讀
- 印出 s43b 的 judge.py 與 prompt.txt → 判法與題目如上
- python3 印 s43b 的 R1–3、S1、E1–3、G1、D2 最後的回覆 → E 三發都答「沒有」，E1、E2 講明 AGENTS.md 本體沒載入；R2 三題都答「沒有」
- python3 印 s43c 的 J1–2、H1–2、K1–2 回覆與 tools／denials → 都是 0／0，結果與表上相符
- git log 看 7aa7752、a587bbb 的時間，ls 看 jsonl 時間 → 判定先 commit 才跑
- grep '靜靜變回全文'，並 grep scripts/check-claude-md.sh 的 stub 邏輯 → 找到 left_mode 的條件與 scripts/AGENTS.md 寫的擋不到的情況
- git grep '根目錄 CLAUDE.md 大小上限' HEAD → DD_PIPELINE_ARCHITECTURE.md:300 有舊名
````

## 處置

- [Important] README 等把 `claude -p` 的結果寫成所有 session：採納。兩份 README、`UPGRADING.md`、`commands/dd-agents.md`、`CHANGELOG.md` 的限制句改成主句就寫 `claude -p`，互動 session 另寫「沒有量」與官方文件講的批准對話框（拒絕之後不再問）。
- [Important] 根目錄 `CLAUDE.md` 的大小沒有東西量、文件只寫了 SKIP 一種：採納。`scripts/githooks/AGENTS.md` 補一段（gate 沒跑的幾種 commit、取消轉換時的情況），`CHANGELOG.md` 的已知限制跟著改寫。`cherry-pick` 等會不會跑 pre-commit 沒有逐一驗，照實寫。程式沒改：要不要另外量 `CLAUDE.md` 是新功能，沒做。
- [Important] 架構文件 CI 防線表右欄的舊 step 名：採納，已改（三份報告都指到）。
- 需要外部查證（官方文件兩句引文）：另派 web-fetch subagent 讀同一頁，交回的兩句與 claude-code-guide 的逐字相同；量測紀錄改寫成「兩個 subagent 各讀一次」。互動 session 批准後載不載入：沒查，文件照寫沒驗證。
