# tests/ — CI 跑的情境測試

放「不屬於任何一支部署腳本、但 CI 要跑」的測試。**不部署**：不在 `scripts/` 底下，
所以 `DD_SCRIPTS ↔ scripts/*.sh` 那道一致性檢查不會把它當成要部署的腳本。

## 關鍵檔案

| 檔案 | 用途 |
|---|---|
| `test-install.sh` | 安裝腳本的端到端測試：拋棄式 HOME 裡非互動安裝，驗部署內容等於部署清單（含 `plan-review.review.workflow.js` 與 `dd-loop.step8.workflow.js` 放進 `workflows/`，2026-11-30）、重跑冪等、`--force` 內容相同不重寫、`--update`、`--commands-only`（另在乾淨 HOME 驗它不部署 output style 與 `rules/` 的兩份規則）、`--uninstall` 非互動預設取消、`--uninstall --yes` 移除 `adhd.md`、`api-design.md`、`db-migration.md` 與部署的 workflow 腳本，但不動使用者自己的風格檔、`rules/mine.md` 與 `workflows/mine.js`、`--check` 不寫入、`--help` 可執行。跑完清掉暫存目錄。2026-12-10 起開頭的部署斷言多了 `rules/` 的檔數與 `api-design.md` 跟 repo 相同，T5 的檔案清單也加了 `rules/api-design.md`。2026-12-13 新增 `rules/db-migration.md`：開頭的部署斷言、`--commands-only`、`--uninstall --yes` 與 T5 的檔案清單各加它一條。2026-11-17 起開頭的部署斷言多了 `commands/dd-stop.md`（完整安裝與 `--commands-only` 各一條）與 `scripts/dd-stop.sh`，T5 的檔案清單也加了這兩個檔：`dd-stop.md` 以前在安裝腳本的退場清單裡，現在是新指令，機器上留著的舊檔（T5 用「改過的部署檔」代表）重裝時要先備份再換成 repo 版。2026-12-13 起開頭的部署斷言、`--commands-only` 與 T5 的檔案清單多了 `commands/dd-agents.md`，開頭的部署斷言與 T5 多了 `scripts/dd-agents-md.sh`。**2026-11-14 補上 T1–T9**（每組開自己的沙盒 HOME，斷言失敗時印「組名＋斷言名」）：T1 全域 CLAUDE.md 是 symlink 時 `--force` 的備份是它指到的內容；T2 jq 與 python3 等價表（`install_plugins`、`uninstall`、`plugin_enabled_state`、`mcp_scope`、`autocompact_state`／`agents_md_state` × 假設定檔，兩臂的輸出、回傳碼、改完的 JSON 要相同，定案的結論另外直接斷言；案例數它自己會印）；T3 plugin 登記端到端（假 marketplace）；T4 `--check` 對 `~/.claude.json` 的輸出；T5 改過的部署檔重裝時先備份再換回；T6 全域 CLAUDE.md 三種情境；T7 hook 相對路徑中止；T8 舊指令檔刪除前備份；T9 完成訊息只報真的做了的（另含：登記失敗時 `settings.json` 沒被寫成啟用；沒有 jq 與 python3 時 uninstall 的手動清理提示兩個檔都講到）。**2026-11-15 補上 T10**：環境檢查（步驟 1，`--check` 也跑）最後一行「自動壓縮視窗」—— 真的跑 `--check`，最上層有設、最上層的值不是有效值、只設在個別模型、都沒設、沒有檔、檔案壞掉、環境變數是有效值、環境變數不是有效值（`5`、`0400000`、一長串數字）各比對那一行獨有的一段字，同時斷言 ffmpeg 那一行是 `├──`、輸出沒有 shell 錯誤；另用 `nojson.sh` 遮掉 jq 與 python3 驗 `unknown`／`none`。**2026-11-15 補上 T11**：`--check` 的「檢查內建 Skills」「檢查內建 Agents」看得出部署版與 repo 不同 —— 沙盒 HOME 裝好後先跑一次 `--check` 當對照（不可以報任何不同），再改一個已部署的 skill（`dd-loop`）與一個 agent（`code-simplifier`），再改一個只動子目錄的 skill（`gate-guard/hooks/hooks.json`），那三行要有「與 repo 不同」、沒改的（含同名的 `code-simplifier` skill）不可以有、段尾的計數是 2 與 1；三次 `--check`（剛裝好、改過、重跑安裝後）前後沙盒 HOME 的快照都要相同（一般檔比 `cksum`，目錄與 symlink 比型別與路徑）、結束碼 0；部署的檔 `chmod 000` 之後那一行要印「無法比對」、不可以印「與 repo 不同」（root 讀得到，那時這一格不跑並印出來）；重跑安裝後不再報。**2026-11-26 補 T12**：環境檢查的「AGENTS.md 載入」那一行，每種設定（兩種都讀、舊 ID、預設值、沒設、claude-md、managed-only、不認得的值、兩個 ID 不同、壞檔）印各自的字、以 `├── ` 開頭、預設值不印 ⚠、自動壓縮視窗仍是最後一行；缺 jq 與 python3 時有字樣回 unknown、印「缺 jq 與 python3」，讀不到檔回 unparseable（root 時那一格不跑）。**測不到**：全域 CLAUDE.md 的互動選單（`ask` 用 `[ -t 0 ]` 判斷，管線餵 stdin 一律走預設值） |
| `test-gate.sh` | CLAUDE.md gate（`scripts/check-claude-md.sh`）的情境測試：段落起點、SKIP 欠帳、merge、改寫過的歷史、中文與含空白的路徑。在拋棄式 repo 裡掛上 gate 實際 commit，逐案印 ✅／❌，有 ❌ 就 exit 1。第一個參數可以換成別的 gate 路徑，做「改壞一行、確認會出現 ❌」的變異測試。**2026-10-07（S6）新增 review 報告強制的情境**（導入路徑被擋 / SKIP 申報放行 / 沒報告擋下 / 兩份報告放行 / `CLAUDE.md` 不算 / **只改既有報告不算新增** / **amend 過的歷史仍照擋** / `SUMMARY.md` 不算 / 刪目錄退出）。**2026-10-07（S4）又加了「三處退化政策各自的行為」**（起點不是祖先時:`--segment-base` 硬失敗、`reviews_missing` 退到共同祖先照樣擋;連共同祖先都沒有時:兩處放行**但必須印出警告**）—— ⚠️ 這幾則有**三個**容易寫成空洞斷言的地方:**①`docs/reviews/` 是 opt-in、判準是工作目錄裡有沒有那個目錄**,切分支或 `rm -rf docs` 之後沒重建就整個檢查不啟用,測試會「為了錯的理由而通過」(⑩第一版、⑪前一版都踩過 —— ⑪那次實測:把 `reviews_missing` 的「沒有共同祖先」那一支改成擋、或拿掉它的警告,**全綠零紅**);**②`--start-segment` 通過時會寫入新起點**,所以 `base_is` 只能放在它之前;**③兩處共用 `resolve_fork_base` 之後,警告句的共同部分(「改從共同祖先」「找不到共同祖先」)誰印都算過關** —— `said` 一律挑「只有一處會印的字串」(`review 檢查改從共同祖先` / `只檢查 staged` / `跳過 review 報告檢查`)。**2026-10-16 又加了 ⑫「記憶檔名可設」**（`git config dd.docfile GEMINI.md`：只有 GEMINI.md 也過關 / CLAUDE.md 不算 / 欠帳認 GEMINI.md / 非法值拒絕 / unset 回到預設）—— 它自己開一個乾淨 repo，不碰 ⑩⑪ 收尾的狀態。**2026-11-15 加了 ⑬「dd.docfile 不可以是程式碼檔名」**（`main.py`、`notes.sh` 拒絕；`AGENTS.txt` 照常，當對照）—— 也自己開一個乾淨 repo。`notes.sh` 那則排在「改 a/main.py 的 commit」之前：拿掉新檢查的變異版會讓那個 commit 進歷史、變成欠帳，排在後面的話它會被欠帳頂住照樣 block。⚠️ 斷言用 `--start-segment` 與真的 commit，不用 `--segment-base`：全新 repo 的 `--segment-base` 本來就失敗（沒記過起點），拿它斷言 block 是恆真的；⑫④ 能用 `--segment-base` 是因為那個 repo 在 ③ 已經記過起點。**同一天加了 ⑭「起點失效時 `--segment-base` 講得出下一步」**（自己開一個乾淨 repo：沒記過起點時照舊叫人先記（對照）／起點那個 commit 被 amend 掉時印出共同祖先、寫明不要重跑、不再叫人重記、stdout 是空的、起點檔沒被動到／起點檔內容不是 commit 時叫人用進度表的起點、寫明不要重跑、stdout 是空的／起點檔是不是空樹的 tree 時走「內容不是 commit」那一句）；「連共同祖先都沒有」的斷言（那一支自己的第一行、進度表、不要重跑、stdout 是空的）加在 ⑪（那裡已經有孤兒分支的狀態）。新 helper：`not_said`（輸出不可以出現某字）、`stdout_empty`（`expect` 把 stdout 與 stderr 併在一起，要分開看才另寫）。⚠️ 這幾則的 expect 都是 block，修之前也是 block —— 對修之前的寫法有牙的是 `said`／`not_said`；四則 `stdout_empty` 修之前就綠，釘的是「之後有人把東西印到 stdout」。變異對照見 `scripts/CLAUDE.md` 退化政策那張變異表。**同一天加了 ⑮「段落先停時的申報檔」**（自己開一個有 `docs/reviews/` 的乾淨 repo：上一段有 commit 沒報告被擋時訊息列出 `S<段落>-BLOCKED.md`／只建檔沒 commit 照樣擋／commit 之後放行／同一段第二次先停時只改既有的 `S1-BLOCKED.md` 照樣擋、訊息講另建 `-BLOCKED-2.md`、新增之後放行）—— gate 的判定沒改，各則 expect 修之前就綠，有牙的只有那三則 `said`（`S<段落>-BLOCKED.md`、`它只是申報`、`S<段落>-BLOCKED-2.md`）；「commit 之後放行」那則的說明以「繞過④」開頭，對應 `scripts/CLAUDE.md`「已知的繞過路徑」的 ④。⚠️ **⑫ 有一個「同批 staged 蓋掉銷帳」的陷阱**：測「欠帳銷掉了」時若只寫「補上該目錄的記憶檔 → 放行」，放行的理由會是**這次一起 staged**（`[ -f "$md" ] && grep -qxF "$md" && continue` 的短路）—— `owed_dirs` 照樣跑、也確實把該目錄算成欠帳，**只是結果被那條短路蓋掉**，所以把 awk 那行改回寫死 `CLAUDE.md` 時**全綠零紅**。要釘住銷帳必須**再加一個完全不碰該目錄的 commit**。**2026-10-19 加了「已知的三條繞過路徑」的特性測試**(放在 ⑧ 與 ⑨ 之間;說明以「繞過①」「繞過②」「繞過③」開頭,對應 `scripts/CLAUDE.md` 那三句,各配一則對照;區塊開頭另有一則「正常流程」:報告 commit 之後還有步驟 6 的 commit,開下一段要放行)—— 變紅時怎麼判、變異實測,都記在 `scripts/CLAUDE.md` 那條底下(⚠️ ②跟正常流程是同一個形狀,②變紅多半是回歸)。⚠️ **寫這類對照時,放行那則不能用 `--start-segment` 之後的第一個 commit**:那時 HEAD 就是起點、範圍是空的,`reviews_missing` 裡的 `[ "$base" = "$head_sha" ] && return 1` 直接放行,斷言什麼都釘不住(`docs/reviews/2026-10-18-pstack-gaps/S1-b.md` 的 B1,實測)。**2026-11-16 加了 ⑯「根目錄 CLAUDE.md 大小上限」**（2026-12-14 起量的是根目錄 `AGENTS.md`，這一段情境說明裡的 CLAUDE.md 都指它；測試 repo 沒有轉換，`scripts/` 底下放的仍是 `CLAUDE.md`）：被測的不是 gate，是本 repo 自用、不部署的 `scripts/githooks/pre-commit` 與 `scripts/githooks/claude-md-size.sh`。自己開一個照這個 repo 配置的乾淨 repo（`scripts/githooks/` 放 hook 與大小檢查、`scripts/check-claude-md.sh` 放 gate、`core.hooksPath` 指到 `scripts/githooks`），沒寫「直接跑」的都是真的 `git commit`。情境代號 A–R（各節開頭的註解：`grep -nE '^# [A-R](、[A-R])? ' tests/test-gate.sh`）：A 找不到上限檔時，讓 CLAUDE.md 變大的 commit 擋、直接跑不通過，不動它的 commit 放行／B 加進上限檔的那個 commit 自己過得去（上限取自 index）／C 超過上限擋（上限取自 `HEAD`）／D 最新的 tag 還沒有上限檔時照樣取自 `HEAD`，直接跑取自工作目錄／E 發版前同一個 commit 調高沒有用、分兩個 commit 調高過得去（已知缺口的特性測試）／F、G 有帶上限檔的 tag 之後，調高要等下一個 tag／H 剛好等於上限放行、多 1 byte 擋／I 最新的 tag 照版本號排／J index 裡刪掉上限檔也照 tag 的上限擋／K 已經超過時變小放行、再變大才擋／L `--staged` 看 index 不看工作目錄／M `SKIP_DOC_CHECK=1` 不跳過／N `git commit -a` 與指定路徑的 commit／O 不帶參數的那一種（CI 跑的）與它對工作目錄上限檔的檢查／P 最新 tag 的上限檔不合法／Q 大小檢查過了之後 gate 照樣有跑／R 不認得的參數 exit 2。測試的第二、三個參數可以換成改壞的大小檢查腳本與 `pre-commit`（只換後面的，前面的給空字串）；變異對照（哪個變異讓哪幾則變紅）與「只在某一則打開變異」的做法記在 `scripts/githooks/CLAUDE.md`「情境與變異對照」。第一個參數換成 gate 的變異版時，⑯ 用的也是那一份 gate（2026-11-16 實跑：「印了擋下卻回 0」的 gate 讓 Q 變 ❌），做 gate 的變異對照時 ⑯ 要一起看；看之前先確認 ⑯ 有跑到（`grep -c '^✅ ⑯'` 不是 0）—— gate 的變異讓測試在 ⑯ 之前就中止時，⑯ 一行都不印，沒有 ❌ 不代表沒受影響。**2026-11-17 加了 ⑰「暫停旗標 `dd.stopped`」**（放在 ⑯ 之前，⑯ 仍在檔尾）：自己開兩個乾淨 repo，每一則的說明以「⑰」開頭。第一個：沒暫停時改碼不補文件要擋（對照）、值是 `false` 或 `1`、只設在 global 都不算暫停／暫停中 commit 放行並印「gate 暫停中」、沒有起點檔時記下那個 commit 之前的 HEAD、起點檔已經在就不動／暫停中 `--start-segment` 不擋、印「迴圈暫停中」、不印「段落起點：」、起點不動／清掉旗標後只動別的目錄的 commit 被擋並列出暫停期間改過的目錄，補上才放行，之後再一個只動別的目錄的 commit 也放行（補的那個 commit 放行是因為記憶檔同批 staged，要這一則才釘得住欠帳銷掉了，同 ⑫ 的陷阱）。第二個（有 `docs/reviews/`）：沒暫停而上一段沒有報告時 `--start-segment` 擋（對照）、暫停中不擋；起點檔內容壞掉時 commit 放行、不覆寫。「恢復後要補」那兩則靠暫停中自動記下的起點，中間不可以手動寫起點檔（所以壞起點檔那一則放在第二個 repo）。對上一版 gate 跑：紅在暫停中該放行的三則 expect、`--start-segment` 那幾則與各自的 `said`，判定行數與固定版相同。變異對照在 `scripts/CLAUDE.md`「暫停旗標」那個條目。做 gate 的變異對照時 ⑰ 也要先確認有跑到（`grep -c '^✅ ⑰'` 不是 0）。⚠️ **不要在這裡寫「N 項」** —— 本檔寫過「61 → 73」，收 review 時又加了三個情境就過期了；項數自己跑 `bash tests/test-gate.sh | grep -c "^✅"`。 |
| `test-dd-init-upgrade.sh` | `/dd-init` 升級分類腳本（`scripts/dd-init-upgrade.sh`）的情境測試：fixture 從 `v1.6.12`、`v1.6.4`、`b1227f7`、`v1.1.0` 用 `git show <tag>:` 抽各版蓋章區塊，插入自編的 `LOCAL*` 在地行（步驟 1 之前、步驟 4、5 的圍欄、8 底下、驗證不過之後、一行 `---`、維護小節、區塊外小節），斷言在地行各剩一次且落在原錨點之間、該版有而現行區塊沒有的範本行在輸出裡 0 次、標記與 `## 開發流程` 各一個；另有純範本、rental-management 型（在地 `###`）、在地 `##` 截斷、後段在地內容、`--plan` 各節與行號、React 圍欄改一行、exit 2–6（exit 6 另核檔案狀態：symlink 指到的外部檔不變、symlink 還在、懸空 symlink 指的檔沒被建立、既有一般檔不被蓋掉）。**斷言不讀腳本的清單**（獨立於被測物）。**要 git 歷史**：兩個 CI job 的 checkout 都設了 `fetch-depth: 0`。另斷言輸出的標記是現行區塊那一行（2026-12-13 起是 rev 14；測試比的是從現行 `commands/dd-init.md` 抽出來的那一行，不寫死號碼）、現行區塊自己跑一次輸出不變、rental 型升級過再升一次輸出不變、步驟 1 之前的在地行（LOCALP）留在標記與步驟 1 之間、專案改寫過步驟 5 那一行時底下的指令仍列在「步驟 5 既有的驗證指令行」。變異對照（2026-10-30 S2 審查修正後重跑，記「哪個變異 → 哪幾則紅」；空殼那一則 2026-11-14 S1-1 加了 exit 6 之後重跑）：空殼腳本（只 `exit 0`）→ 40 ❌，紅在「沒有產生輸出檔」、各斷言的錯值與四則 exit 6 的 exit 碼（它不寫檔，所以 exit 6 的檔案狀態斷言照樣綠）；拿掉 exit 6 那段檢查 → 只有 exit 6 那七則紅（四則 exit 碼、外部檔被改、懸空 symlink 指的檔被建立、既有一般檔被蓋掉；「symlink 還在」照樣綠）；圍欄一律算範本（`tpl[nu] = 1`）→ 9 ❌，四版的 LOCAL5 圍欄內容不見、React 圍欄沒列；終點遇同級標題就停（拿掉 `!inL(trim(F[i]))`）→ 10 ❌，四版 LOCALV 落到 `## CLAUDE.md 維護` 之後、四版各留 3–4 行舊範本、純範本與現行區塊不等於預期；單行判範本不看降級標題（`inL(t)` 改回 `(t in L)`）→ 1 ❌，rental 型第二次升級輸出改變；改寫過的步驟行不更新錨點 → 2 ❌，LOCALS5 沒列進步驟 5 那一節、落在新的步驟 5 之前；拿掉「步驟 1 之前」的插入 → 8 ❌，四版 LOCALP 不見。⚠️ 寫 `count_is` 時挑**只出現在那一行**的字串：`LOCAL5` 也出現在圍欄裡的 curl 那行，第一版因此每版都報「出現 2 次」 |
| `test-dd-stop.sh` | `/dd-stop` 的本體（`scripts/dd-stop.sh`）的情境測試（2026-11-17）。把 `dd-stop.sh` 與 gate 複製到暫存目錄的同一層（腳本找的是跟自己同目錄的 gate），拋棄式 repo 的 pre-commit 掛那份 gate；**每個情境用 `newrepo` 自己開一個 repo、互不相依**，變異版讓某一則變紅不會連鎖到別的情境。代號（各節開頭的註解：`grep -nE '^# [A-O][0-9]? ' tests/test-dd-stop.sh`）：A 原本沒有 `CLAUDE.local.md`（`on`、重跑 `on`、`status`、`off`、聲明裡該有的幾句）／B `on` 再 `off` 逐位元組還原（0 bytes、只有空白、有內容，結尾有沒有換行各一）／C 暫停期間使用者在標記段後面加字（另看原檔的權限 600 沒變）、檔裡有兩份標記段／D symlink／E 已進版控／E2 存在而不是一般檔（目錄）／F 同目錄的 gate 是舊版或不在（不在時 `off` 照樣恢復、印「欠帳沒有查」）／G 暫停期間的欠帳在 `off` 列出來、之後 gate 真的恢復擋、補上之後再一個不碰那個目錄的 commit 放行（G2：環境留著 `SKIP_DOC_CHECK=1`）／H 起點檔壞掉／I 有 `docs/reviews/`／J `status` 兩種不一致、值是 `false` 與只設在 global 都不算暫停／K 路徑有空白與中文、從子目錄跑／L `info/exclude` 的兩種邊角／M 標記段沒有結尾行／M2 寫不進去（唯讀的 `CLAUDE.local.md`、不能寫的 repo 根目錄、不能寫的 `.git`）：`on` 不留下旗標，`off` 回 5、不卡住／O 印的記憶檔名照 gate 的解析（2026-12-13：沒轉換印 CLAUDE.md、已轉換印 AGENTS.md、設了 `dd.docfile` 印那個檔名；gate 沒有 `--docfile` 時不呼叫它、照舊讀 `dd.docfile`，用把參數名改掉的 gate 副本代表。那份副本照樣會自動偵測 AGENTS.md，真的舊版不會：
「不呼叫」靠的是「on 沒有讓 gate 記下起點」那一則，它在真的舊版上也成立；`said "恢復後要補 CLAUDE.md"` 在真的舊版上分不出有沒有呼叫（舊版暫停中印的那一行開頭就是 CLAUDE.md），不要只留它）／N 用法錯與不在 git repo（O 排在 N 之前：N 最後一則離開了 git repo）。E2、F 的 `off`、M2、C 的權限、J 的 global、G 最後兩則是 2026-11-17 步驟 4 審查之後補的。M2 的被測指令包在 `limit`（perl 的 alarm 10 秒）裡：修之前 `off` 寫回失敗會永遠重跑同一圈，沒有它整支測試停不下來。⚠️ M2 靠 `chmod` 讓檔案與目錄寫不進去，root 寫得進，所以以 root 跑時（容器預設）這一節不跑，✅ 那一行會寫「M2 寫不進去的情境沒跑」；要在容器裡驗它，另開一般帳號跑（做法同下面 T11 那一條）。J「只設在 global」靠 `GIT_CONFIG_GLOBAL`，git 2.32 以前不認這個變數，那一則在舊 git 上恆綠。第一個參數換成改壞的 `dd-stop.sh`、第二個換 gate（只換 gate 時第一個給空字串）。斷言用 `ck <說明> <指令>`：指令要是單一個簡單指令 —— 寫成 `ck 說明 [ a ] && [ b ]` 時 `&&` 後面那一半在 `ck` 外面跑、不算進判定（2026-11-17 寫 G 的順序斷言時有一版這樣寫，只驗了一半，跑之前改成 `before` 這個 helper）。symlink 與已進版控的 `off` 情境要「檔裡已經有標記段」，素材是 A 留下的 `$WORK/block-sample.md`（真的 `on` 寫出來的那一份，不是手寫的）。變異對照在 `scripts/CLAUDE.md` 的 `dd-stop.sh` 條目 |
| `test-dd-agents.sh` | `/dd-agents` 的本體（`scripts/dd-agents-md.sh`）的情境測試（2026-12-13）。骨架照 `test-dd-stop.sh`：轉換腳本與 gate 複製到暫存目錄的同一層，另有一份沒有 gate 的 `bin-nogate/`；每個情境用 `newrepo` 自己開一個掛了 gate 的 repo。代號 A1–A12 對應 `docs/designs/2026-12-13-agents-md-design.md` 的測試清單 T-A1–T-A12（各節開頭的註解：`grep -nE "^# A[0-9]+ " tests/test-dd-agents.sh`）；A1 另加了未追蹤的一層、轉換的 commit 過 gate、轉完改程式加同目錄 AGENTS.md 放行、只改程式被擋；A13–A16 不在清單裡（A13 做到一半失敗：某個目錄不能寫；A14 根目錄那一份不會變成 stub；A15 未追蹤的 CLAUDE.md 而 AGENTS.md 被 ignore；A16 第一層目錄名以 `-` 開頭 —— A14–A16 與 A3、A5、A7、A8、A11、A12、A13 多出來的斷言是步驟 4 審查之後補的，`docs/reviews/2026-12-13-agents-md/S2-judge.md`）。`said` 的字串要挑只有那一段會印的：`--apply` 一開始就印整份分類清單，清單裡有的路徑拿來斷言別段的輸出是恆真的。「任何檔都沒被改」用 `fp`（index、`git status`、工作目錄每個檔的 `cksum` 與 symlink 目標合起來的指紋）在被測指令之前取、之後用 `untouched` 比。A13 靠 `chmod 555`，以 root 跑時不跑，✅ 那一行會寫「A13 做到一半失敗的情境沒跑」。第一個參數換成改壞的轉換腳本、第二個換 gate。變異對照在 `scripts/CLAUDE.md` 的 `dd-agents-md.sh` 條目 |

## 此層約束

- **CI 在兩種 bash 上各跑一次**：ubuntu（bash 5）與 macOS 的 `/bin/bash` 3.2（`.github/workflows/ci.yml`）。
  gate 與它的 hook 都靠 shebang `#!/bin/bash` 執行，所以在 macOS 上測到的就是使用者機器上的那個 bash
- **`test-gate.sh` 的 ⑱（2026-12-13）測記憶檔名自動偵測與 AGENTS 模式**：放在 ⑰ 之後、⑯ 之前（⑯ 在檔尾、會設 `core.hooksPath`），自己開三個乾淨 repo（沒轉換、已轉換、根目錄是 stub 但 AGENTS.md 不在 index）。
  `docfile_is` 比 `--docfile` 的輸出；`undo18` 把工作目錄與 index 還原成 HEAD。變異對照在 `scripts/CLAUDE.md`「記憶檔名自動偵測與 AGENTS 模式」那個條目。
  「根目錄 CLAUDE.md 只在工作目錄被改成全文」那則不在設計文件的測試清單裡，是為了釘住「不帶參數讀 index」加的；
  「只刪 a/CLAUDE.md」到「取消轉換之後」那幾則與「同一份 CLAUDE.md 只列一次」也不在清單裡，是步驟 4 審查抓到漏洞後加的（`docs/reviews/2026-12-13-agents-md/S1-judge.md`）。
  ag2 的最後一則把專案取消轉換了，要接著加 AGENTS 模式的情境就加在「根目錄 stub 被寫進內容」那則之前
- **`test-gate.sh` 在 gate 的輸出裡看到 shell 錯誤就判失敗**（`bad substitution`、`syntax error`、`command not found`、
  `invalid option`、`unbound variable`，以及 bash 報腳本錯誤固定的「`: line N: `」前綴）：bash 3.2 不支援的寫法常常
  只印一行錯誤、判斷結果照舊，只看 pass／block 的話 macOS job 照樣全綠。2026-10-01 實測：在 gate 的
  `staged=$(…)` 下一行加 `lc=${staged,,}`，3.2 下 36 個 ❌、bash 5 全過；`shopt -s lastpipe`、
  `${a[-1]}` 這類清單外的錯誤，是加了「`: line N: `」前綴才抓到的。`test-install.sh` 大部分靠 `set -e`
  （3.2 在 `set -e` 下遇到這類錯誤會直接中止）；只有 T2 用同一組樣式另外看 stderr，因為它的回傳碼被 `|| rc=$?` 接住了
- ⚠️ **`said`／`not_said` 的字串不可以用 `-` 開頭**：它們是 `grep -qF "$1"`，`-BLOCKED.md` 會被當成 grep 的選項（回 2；macOS 的 grep 印 `grep: Invalid argument`，ubuntu:24.04 的 GNU grep 3.11 印 `grep: LOCKED.md: invalid context length argument`），
  `said` 就永遠紅、`not_said` 永遠綠。2026-11-15 踩到：`said "-BLOCKED.md"` 修之前紅（看起來像正確的紅燈），修好 gate 之後還是紅才發現。
  「紅了」之外要看紅的內容：那次 `❌` 上面一行就是 grep 自己的錯誤訊息
- 五支（`test-install.sh`、`test-gate.sh`、`test-dd-init-upgrade.sh`、`test-dd-stop.sh`、`test-dd-agents.sh`）都在暫存目錄裡跑、`trap` 跑完清掉（本機會拿來重跑與做變異測試）
- 腳本開頭是 `set -e`（2026-10-01 從 ci.yml 內嵌 step 搬出來時照 GitHub Actions 預設的 `bash -e` 保留）：
  預期會被擋的 commit 一律包在 `expect` 的 `if` 裡，新增情境時別讓會回非 0 的指令裸跑
  - ⚠️ **預期放行、但會觸發 hook 的指令（`git commit --amend` 這類）也要包進 `expect`**：裸跑的話，
    變異版 gate 擋下它時 `set -e` 中止整支，後面的情境一則都沒跑，看起來像「只紅了前面幾則」。
    2026-10-19 實測：拿「pre-commit 也查報告」的變異跑，整支停在 ⑦ 那行裸跑的 amend，新加的繞過①根本沒跑到；
    包進 `expect` 後才跑完。驗法：變異版與固定版的判定行數（`grep -cE '^(✅|❌ .*：(預期 |輸出裡有 shell 錯誤))'`）要一樣
- ⚠️⚠️ **變異測試要選對「變異方向」,否則它證明的不是你以為的那件事**。曾把 opt-in 守門 `[ -d docs/reviews ] || return 1` 改成**永遠 `return 1`**
  (= 功能全關),拿到的紅**全部落在新區塊** —— 那證明「新情境在測這個功能」,
  **跟「opt-in 保護了沒採用的專案」完全無關**。對應後者的變異是**把那行整個拿掉**
  (檢查對所有 repo 生效),紅的才會落在**舊的那批**。三組實測:
  | 變異 | 紅 | 證明的是 |
  |---|---|---|
  | 那行 → 永遠 `return 1` | 12 | 新情境真的在測這個功能 |
  | **那行整個拿掉** | 5,其中 4 在舊的那批 | ← opt-in 那句的佐證 |
  | `--diff-filter=A` → `ACMR` | 2 | 「只改既有報告不算新增」有被釘住 |
  **做法**:寫「變異測試證明了 X」之前,先問「**把 X 弄壞的最小改動是哪一行**」,
  然後改那一行 —— 不是改一個會讓整個功能消失的地方。
- ⚠️⚠️ **一個「恆真」的斷言比沒有斷言更糟**。
  情境 ① 曾寫 `BEFORE_BASE=$(cat "$BASE_FILE")` 然後 `base_is "$BEFORE_BASE"`,
  但那行讀檔是在 `expect … --start-segment` **跑完之後** —— 等於拿檔案跟自己比,**永遠綠**。
  實測:對變異版,①的起點**確實被搬動了**而斷言照樣過;那個不變量**實際只有情境 ③ 在守**。
  **做法**:斷言「X 沒有被改動」時,快照一定要在**被測指令之前**取;
  而且**用變異測試檢查這個斷言本身會不會紅** —— 不會紅的斷言是裝飾品。
- ⚠️ **新增的 review 強制情境刻意跑在「有 `docs/reviews/` 目錄」的 repo 裡，而它之前的情境沒有**
  —— 那正是 opt-in 的證明：**加了新功能，既有情境一項都不用改**。
  寫新情境時不要把 `mkdir docs/reviews` 往上搬，會把前面那些情境的前提改掉。
- ⚠️ **「剛採用慣例時第一次 `--start-segment` 被擋」是情境 ①，不是待修的邊角** ——
  上一段本來就沒報告，那是真實的導入路徑，預期結果是擋下、不是 `pass`。
- ⚠️ **⑯ 的情境一路接下去**（後面的靠前面留下的 `HEAD`、tag、上限檔），不像 ⑫–⑮ 各開各的 repo、各測各的：變異版讓前面一則該擋的放行（或反過來），
  後面會跟著紅。判「這個變異是哪一則抓到的」只算最前面直接紅的那幾則，後面的連鎖不算。
  A 建第一個 commit 那一步建不起來時，測試印「❌ ⑯ 第一個 commit 沒建起來，A 之後的情境沒有跑」就結束（裸跑的話 `set -e` 會靜靜結束）——
  2026-11-16「`--staged` 的大小改讀工作目錄」那個變異就停在這裡，要看它在後面某一則的效果，用只在那一則打開的變異（做法在 `scripts/githooks/CLAUDE.md`）
- 本機跑：`/bin/bash tests/test-gate.sh`（repo 根目錄或任何地方都可以，gate 路徑以腳本位置推算）
  - bash 5（CI 的 ubuntu 那份）要在 **repo 根目錄**跑（`"$PWD"` 掛成 `/repo`）：`docker run --rm -v "$PWD":/repo:ro bash:5 sh -c 'apk add --no-cache git >/tmp/apk.log 2>&1 || exit 3; ln -sf /usr/local/bin/bash /bin/bash; cd /tmp && bash /repo/tests/test-gate.sh'`
    —— 映像沒有 git，也沒有 `/bin/bash`（bash 在 `/usr/local/bin/bash`，gate 的 shebang 寫 `#!/bin/bash`），兩步都不能省。
    少裝 git，一則情境都沒跑就 `git: command not found`；少了 `ln`，gate 跑不起來 ——
    直接叫印 `/bin/bash: bad interpreter`，從 hook 叫印的卻是 `…/check-claude-md.sh: not found`（檔案明明在，缺的是直譯器；`apk add git` 也不會順便帶來 `/bin/bash`）
- 要通過 `shellcheck -S warning`（CI 的 ShellCheck 清單逐檔寫死，上面那五支都已列入）
- **`test-install.sh` 要直接呼叫安裝腳本的函式時，交給另一個 bash 行程**（T2、T7 的 `drive.sh`：先把 `HOME` 換成沙盒再 `source`）。兩個理由：
  ①測試檔上面那行 `source` 是在真實 HOME 下跑的，`CLAUDE_DIR` 當下就定死，主 shell 直接呼叫會寫進真的 `~/.claude`
  ②寫成 `函式 || rc=$?`（包成子 shell 也一樣）時，bash 會讓函式裡的 `set -e` 失效，測到的不是真的安裝行為。
  T2 的 python3 那一臂靠在行程裡重新定義 `command_exists`（對 `jq` 回 1）走到；每臂把實際走的路寫進 `arm.txt` 再斷言，
  開頭另外斷言 `jq` 與 `python3` 都在 —— 少一個時兩臂走同一條路，等價比對會空通過
- **`plain`（去顏色碼）用 `LC_ALL=C sed`**：輸出裡有壞的位元組時，UTF-8 locale 下的 BSD sed 印到那一行就失敗（rc=1），
  那一行之後的內容全部不見 —— 要找的字在它後面時，「不可以出現某字」的斷言空通過；在它前面時，「要出現某字」的斷言照樣綠。
  2026-11-14 實際踩到：安裝腳本新加的訊息寫了 `$old（刪除前已備份）`，bash 3.2 把變數名吃掉、印出壞的位元組，
  T8 紅在一個不相干的斷言上。現在 T8、T9、T10、T11、T12 另有 `utf8_ok`（`iconv`）直接斷言安裝輸出是合法的 UTF-8。
  ⚠️ `utf8_ok` 把轉出來的內容寫到 `$WORK` 的檔案，不可以改回 `> /dev/null`：macOS 的 `/usr/bin/iconv` 在輸出是 `/dev/null`、
  而某個多位元組字剛好跨過 1024 位元組邊界時，對合法的 UTF-8 回 1（`iconv(): Inappropriate ioctl for device`）。
  2026-11-15 在 macOS 27.0.1 踩到：環境檢查多印一行，後面的字整個往後移，T10 就紅在「不合法的 UTF-8」，而同一份輸出逐行檢查都合法。
  寫到檔案或管線就正常，真的壞位元組照樣回 1（在邊界前後各試過；管線是 `iconv … | cat`，55 個長度都回 0、內容相同，壞位元組回 1）
- **只跑一組**：`TEST_ONLY=T5 /bin/bash tests/test-install.sh`（原有的檢查與 T1 照跑；值不是 T2–T12 其中一個就 exit 2，
  免得打錯字時一組都沒跑卻 rc=0 —— 新增一組時那個 `case` 要跟著加）。變異對照（2026-11-14，
  把安裝腳本的一行改壞、只跑那一組；記「哪個變異 → 紅在哪個斷言」）：啟用寫成 `false` → T3「沒有啟用」；
  移除時不刪 `enabledPlugins` 的鍵 → T3「uninstall 之後…只剩原有的鍵」；`mcp_scope` 的 `local:N` 改回 `none` → T4「只設在一個專案底下」；
  拿掉 skills／scripts 的 `backup_before_overwrite` → T5 各自的「被換掉之前沒有備份」；全域 CLAUDE.md 的 `cmp -s` 改成 `false` → T6「內容相同時沒有印」；
  選單預設值改成 `o` → T6「本機版被改掉了」；`validate_skill_hooks` 的 `exit 1` 拿掉 → T7；舊指令檔不備份 → T8；
  `--commands-only` 也印兩段 → T9「沒裝 agent」；啟用數判斷改 `-ge 0` → T9「卻印了」；數量或清單改用 `OFFICIAL_PLUGINS` → T9 的數量與「卻列在」；
  訊息改回 `$old（` → T8「不合法的 UTF-8」；兩條登記敘述都改成「一律整筆新建」→ T2 的 `install.p-entry-valid`（`installedAt` 與 `keepme` 不見）。
  T2 的對照是修正前的程式碼：第一版 92 例紅 16 例；審查後再補「檔案裡不只一個 JSON 值」與「開頭有 BOM」共 17 例，17 例在當時的程式碼上兩臂結論都不同
  （見 `docs/designs/2026-11-14-installer-hardening-design.md` 與 `docs/reviews/2026-11-14-installer-hardening/`）。
  2026-11-15 `autocompact_state` 與 T10 的變異對照（腳本與輸出沒進 repo，這裡記「哪個變異 → 紅在哪」）：jq 或 python3 任一邊拿掉「值是整數」→ T2 `acw.a-top-frac`；
  jq 把最上層的 `null` 當成有值 → T2 `acw.a-top-null`；python3 放掉範圍上限 → T2 `acw.a-top-2m`；jq 不擋 `modelSettings` 不是物件 → T2 `acw.a-ms-array`；
  jq 不要求剛好一個頂層物件 → T2 `acw.a-multi`；環境變數不擋開頭的 0 → T10「環境變數是 0400000」；不擋長度 → T10「輸出裡有 shell 錯誤」；
  ffmpeg 那一行改回 `└──` → T10「ffmpeg 那一行應該以」；缺 jq 與 python3 時有字樣也回 `none` → T10「應該回 unknown」；解析失敗講成沒設 → T10「檔案壞掉」；
  環境變數有效也照讀檔 → T10「環境變數是 400000」。這台機器有裝 ffmpeg，「沒裝 ffmpeg」那個分支的樹狀符號只有沒裝的環境（ubuntu 容器）跑得到。
  同一天審查（`docs/reviews/2026-11-15-speed-cost/S1-a.md`）找到兩臂結論不同的輸入，補了四列，在修正前的程式碼上各紅各的：
  jq 沒先換成浮點數就比大小 → T2 `acw.a-top-edge-lo`、`acw.a-top-edge-hi`（jq 那一臂不是 `all`；jq 1.7、1.7.1、1.8.1 都是）；python3 遇到不合法的 UTF-8 位元組就報錯 → T2 `acw.a-badutf8`；
  python3 沒放寬整數位數上限 → T2 `acw.a-bigint`（後兩列是 python3 那一臂不是 `all`；python 3.13.2 跑的）。
  ⚠️ T2 只守它列的那幾類輸入（不存在、空檔、只有空白、壞 JSON、頂層型別不對、不只一個 JSON 值、BOM、鍵是 null 或型別不對、登記項格式不對；
  `acw` 那幾列另有：數字在範圍外、不是整數、字串、布林、`NaN`、`Infinity`、只設在個別模型、`modelSettings` 或某個模型的值不是物件、
  字面值比浮點數精確而四捨五入後落在邊界上、別處有不合法的 UTF-8 位元組、別處有幾千位的整數）。
  最後三類只有 `acw` 有列：其他幾支（`plugin_enabled_state`、`mcp_scope`、登記與移除）讀檔的寫法相同，這三類沒有測過。
  `acw` 已知沒對齊、也沒列的：小寫的 `nan`（jq 收、python3 不收）、幾千層的巢狀（兩邊的深度上限不同）。
  沒列的照樣可能不一致 —— 審查時補的兩類就是第一版沒想到的；jq 與 python3 對大整數、NaN 的**寫回**格式沒比過（`acw` 只讀不寫；
  讀的時候兩邊都把 `NaN`、`Infinity` 當數字，jq 1.7、1.7.1、1.8.1 實測）
- **T11 的變異對照**（2026-11-15；改的是 `install-dd-pipeline.sh` 的 `check_builtin_skills`／`check_builtin_agents`，每個跑 `TEST_ONLY=T11`、跑完還原並 `cmp` 確認與原檔相同；固定版 12 個 ✅）。
  下面的「比對那一句」指 `diff -rq … || cmp_rc=$?`（skill）與 `cmp -s … || cmp_rc=$?`（agent）：
  skill 的比對那一句換成 `:` → 「Skills 的 dd-loop 那一行應該有『與 repo 不同』」；agent 的換成 `:` → 「Agents 的 code-simplifier 那一行應該有」；
  skill 的 `|| cmp_rc=$?` 改成 `&& cmp_rc=1`（相同的反而算不同）→ 「剛裝好、什麼都沒改，--check 卻報了不同」；
  比對那一句前面多放一行單獨的 `diff -rq`（`set -e` 下內容不同就中止）→ 「部署版與 repo 不同時 --check 的結束碼不是 0」；
  agent 報不同的那一支裡寫一個檔、或 skill 報不同的那一支裡 `mkdir` 一個空目錄 → 「--check 前後沙盒 HOME 不一樣」；
  兩處結尾那行的 `${stale}${NC}（` 改成緊貼全形括號的 `$stale（` → 「Skills 那一段結尾應該有一行『與 repo 不同：2』」；
  `diff -rq` 改成 `diff -q`（不遞迴）→ 「Skills 的 gate-guard 那一行應該有」（T11 在 gate-guard 改的是 `hooks/hooks.json`，只有它在子目錄）；
  兩處 `elif [ "$cmp_rc" -eq 1 ]` 改成 `-ge 1`（比不了併進不同）→ 「Skills 的 verification-gate 那一行應該有『無法比對』」（2026-11-15 `review` skill 退場，讀不到檔那一格改用 `verification-gate`，換名後這個變異重跑過，照樣紅）。
  有兩個變異紅在 T11 之前、不算 T11 的（第一版程式碼上跑的）：每個 agent 都寫檔（原有的 `--check` 檢查那時沙盒還沒有 `agents/` 目錄，安裝腳本自己報錯）、`--check` 一律回非 0（原有的檢查擋下）。
  ⚠️ 「讀不到的檔」那一格用 `chmod 000`，root 讀得到，所以以 root 跑時（容器預設）那一格不跑，✅ 那一行會寫「讀不到檔案那一格沒跑」；
  要在容器裡驗它，另開一般帳號跑（`useradd -m tester; su tester -c 'cd /tmp && TEST_ONLY=T11 bash /repo/tests/test-install.sh'`，2026-11-15 ubuntu:24.04 實跑 rc=0）。CI 的 runner 不是 root。
- **T12 與 T2 `agents` 那幾列的變異對照**（2026-11-26；改 `install-dd-pipeline.sh` 的 `agents_md_state`／`print_agents_md_line`，跑完還原並 `cmp` 確認與原檔相同）：
  jq 那條把 `claude-md-and-agents-md` 回成 `or` → T2 `agents.g-and`、`agents.g-bom`、`agents.g-old`；python3 那條拿掉「兩個 ID 不同 → conflict」→ T2 `agents.g-both-diff`；
  沒設那一行加 ⚠ → T12「沒設 時，那一行不該有 ⚠」；拿掉 `print_agents_md_line` 的 `unknown)` 分支 → T12「那一行應該講缺 jq 與 python3」；
  缺 jq 與 python3 時讀不到檔也回 `none` → T12「n3 應該回 unparseable」（後兩個是審查後補的斷言）。
- **T2 守的輸入類別**（2026-11-26 從根目錄 `CLAUDE.md` 搬來：拿掉開頭的 ⚠️、最後一句補了 `agents_md_state` 那段括號，其餘逐字；根目錄那條改成指到這裡）：
  T2 只守它列的那幾類輸入，不是「等價」的證明 —— 2026-11-14 第一版 92 例抓到 16 例結論不同
  （空檔時 jq 回報成功而檔案沒寫、頂層是 `null` 時 jq 把整個檔改寫成物件…，之前逐項讀程式碼對過好幾輪都沒看出來），
  審查又找到表上沒有的兩類（檔案裡不只一個 JSON 值：不加 `-s` 的 `jq -e` 只看最後一個值；開頭有 BOM：jq 略過、python 預設的 utf-8 報錯）。
  2026-11-15 `autocompact_state` 的審查再找到三類（數字字面值比浮點數精確：jq 拿字面值的原樣比大小，1.7、1.7.1、1.8.1 實測；別處有不合法的 UTF-8 位元組：jq 換成替代字元、python 報錯；
  別處有幾千位的整數：python 的整數字串超過 4300 位就報錯，3.13.2 實測），只對 `autocompact_state` 修了、補了列（`agents_md_state` 2026-11-26 新寫時照它的護欄、後兩類也有列），其他幾支沒測過這三類。
- **T2 的 `j-*` 那幾列改的是 marketplace 裡的 `plugin.json`**（`T2_PLUGIN_JSON`）：`j-noversion` 走「`plugin.json` 沒有 version、改讀 `installed_plugins.json`」那條路 ——
  官方 skill-creator 就是這樣，使用者的機器實際走的是它；其他列的 `plugin.json` 都有 version，走不到。把 jq 那條 fallback 改成讀錯欄位 → 這一列紅（jq 那一臂印「取不到版本」）
- **`t2_canon` 只把長得像時間戳的 `installedAt`／`lastUpdated` 換成 `TS`**：fixture 裡的 `"A"` 要留著，
  否則「更新既有登記的三個欄位」與「整筆新建」正規化後長得一樣，`p-entry-valid` 就分不出來（審查抓到的：第一版兩種結果都綠）
- **T1 只有在 GNU 的 `cp` 上才會紅**（macOS 的 `cp -r` 本來就跟著連結）。它用 `# --- T1 開始`／`# --- T1 結束` 夾住、寫成自足的，
  要看紅就在 Linux 容器裡把那一段 `sed -n` 抽出來跑（PATH 上放假的 `claude`、`node`、`git`）。整支在 Linux 上跑（repo 根目錄）：
  `docker run --rm -v "$PWD":/repo:ro ubuntu:24.04 bash -c 'apt-get update -qq >/tmp/a.log 2>&1 && apt-get install -y -qq jq python3 git >>/tmp/a.log 2>&1 || exit 3; mkdir /fb && printf "#!/bin/sh\necho v0\n" > /fb/node && chmod +x /fb/node && PATH=/fb:$PATH bash /repo/tests/test-install.sh'`
  （2026-11-14 實跑：bash 5.2.21、jq 1.7、Python 3.12.3、GNU coreutils 9.4，全過。同一天 `debian:bullseye` 的 apt 對 jq、git 回 404，裝不起來）
- **`test-install.sh` 開頭「`commands/` 底下沒有子目錄」那條斷言（2026-11-15）**：`NS_COMMANDS` 變成空陣列後換上的，取代原本「`workflow-review` 目錄在、`README.md` 沒被部署」兩條。
  安裝腳本裡命名空間 command 的複製、比對、刪 `README.md` 那段現在沒有測試跑到（`grep -n 'NS_COMMANDS\|ns_cmd' tests/*.sh` 只剩註解）；加回命名空間 command 時把那兩條換回來。
  跟這個檔開頭其他的裸 `[ … ]` 一樣，不成立時 `set -e` 直接結束、不印 ❌
- ⚠️ **這份檔的表格列別用箭頭符號寫說明**（2026-11-16）：CI「迴圈步數第五方」把 `*.md`、`*.sh` 裡同一行有 3 個以上箭頭符號（U+2192）、又同時含 `commit` 與 `review`（或「審查」）的行
  當成迴圈的箭頭摘要，箭頭數加 1 不等於迴圈步數就紅（`CHANGELOG.md`、`UPGRADING.md`、`docs/reviews/` 不掃）。表格的一列是一行：上面 `test-gate.sh` 那一列幾千字、那兩個字都有，
  多寫一個箭頭就中（`694d06c` 改成文字）。加字前先看離門檻多遠，印出來的行不能再加：
  `awk '{c=gsub(/→/,"&")} c>=2 && /commit/ && /review|審查/ {print FILENAME":"NR"："c" 個"}' tests/CLAUDE.md`

## 與上層的關係

gate 本體的規則與「改了 gate 要做變異測試」的規定在 `scripts/CLAUDE.md`；CI 防線的總表在
根目錄的 `DD_PIPELINE_ARCHITECTURE.md`。
