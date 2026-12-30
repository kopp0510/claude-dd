# 變更紀錄

記錄影響使用方式的結構性變更。版本號採[語意化版本](https://semver.org/lang/zh-TW/)，
格式參考 [Keep a Changelog](https://keepachangelog.com/zh-TW/1.1.0/)，
每個版本對應一個 git tag（`git show v1.0.0`、`git log v0.4.0..v0.5.0` 可看該版完整內容）。
升級步驟見 [UPGRADING.md](UPGRADING.md)。

**發版步驟**（「未發布」累積到值得發一版時）：

1. 把 `## 未發布` 改成 `## <版本> — <YYYY-MM-DD>`（不留空的未發布區塊，下次直接新開）
2. `git commit -m "docs: CHANGELOG 整理為 <版本>"`
3. `git tag -a v<版本> -m "<一句話重點>"` —— tag 指向上一步那個 commit
4. `git push origin main --tags`
5. `gh release create v<版本> --title "v<版本> — <重點>" --notes-file <該節內容>`

> 0.2.0 涵蓋專案初始（2025-12-15）到 2026-07-24 的所有變更，但只有 6 步迴圈改造
> 這一項被逐條記錄；更早的細節見 git 歷史。

## 1.6.24 — 2026-12-30

### Added

- **新 skill `/client-quote`：業者需求估價（2026-12-30）**
  - 用法：`/client-quote <需求文字或資料夾> [開發價、維護價]`，只能手動叫。
  - 產出：需求清單、內部報價單、業者版報價單。只寄業者版。
  - 工時估兩種：純人工、人搭配 AI；有給業者出價，就算接不接得下來。
  - 金額由腳本算；缺資料就停下來問，不給預設值。
  - 防洩漏：估工時之前先遮住出價，寄出前掃一次內部成本。
  - 費率存在 `~/.config/client-quote/`，安裝與更新不碰。
  - 需要 Python 3.9 以上，不用裝套件。
  - 沒驗證：估得準不準。拿舊案跑 `/client-quote 驗證 <舊案資料夾>` 才知道。

## 1.6.23 — 2026-12-14

### Added

- **gate 的記憶檔名自動偵測與 `--docfile`（2026-12-13）**：專案沒設 `dd.docfile` 時，根目錄 `CLAUDE.md` 只有一行 `@AGENTS.md` 就改認 `AGENTS.md`，其他情況照舊認 `CLAUDE.md`；有設 `dd.docfile` 的照設定。沒轉換的專案行為不變。
  認 `AGENTS.md` 時 gate 多查：根目錄 `AGENTS.md` 有進版控；這次 commit 碰到的 `CLAUDE.md`、`AGENTS.md` 與改了程式碼的目錄，同目錄那份一行的 `CLAUDE.md` 要在、而且只有那一行（被寫進內容、刪掉、換成 symlink 都擋）；
  根目錄那份一行檔被改成別的內容或刪掉、而根目錄 `AGENTS.md` 還在時也擋（要取消轉換就同一個 commit 把根目錄 `AGENTS.md` 一起刪）。`SKIP_DOC_CHECK=1` 的 commit 不查這幾項，也不記帳。
  理由是實測（`docs/measurements/2026-12-13-agents-md-stub.md`，haiku、每種 2 發）：上層有 `CLAUDE.md` 時，子目錄只有 `AGENTS.md` 不會被 Claude Code 載入，要靠同目錄那一行 `@AGENTS.md` 帶進來。
  `scripts/check-claude-md.sh --docfile` 印出解析出的檔名。把既有專案轉過去用下一條的 `/dd-agents`（設計與進度在 `docs/designs/2026-12-13-agents-md-design.md`）。
- **`/dd-agents` 指令與 `scripts/dd-agents-md.sh`：把專案的 CLAUDE.md 轉成 AGENTS.md（2026-12-13）**：每一份 `CLAUDE.md`（已追蹤的，與未追蹤、沒被 ignore 的）內容搬到同目錄的 `AGENTS.md`，原地留一行 `@AGENTS.md`；`CLAUDE.local.md`、被 ignore 的檔、檔案內文都不動。
  指令先跑 `--plan` 列清單、問過才 `--apply`，轉完確認 gate 改認 `AGENTS.md` 再開一個 commit（`chore: 記憶檔改成 AGENTS.md`），不 push。`--exclude <路徑>` 可以排除不想轉的目錄。
  這幾種情況整支不改：某份 `CLAUDE.md` 是 symlink、同目錄已有內容不同的 `AGENTS.md`（內容相同只補那一行檔）、根目錄那一份不會被轉（被 `--exclude` 排除，或根目錄沒有記憶檔；gate 認不認 `AGENTS.md` 只看根目錄）、
  未追蹤的 `CLAUDE.md` 而同目錄的 `AGENTS.md` 被 `.gitignore` 忽略、工作區有沒 commit 的已追蹤改動、設了 `dd.docfile`、`/dd-stop on` 暫停中、還有 `SKIP_DOC_CHECK=1` 欠下沒補的記憶檔（不先補完，轉換的 commit 會讓 gate 把那些帳當成補過了）。
  做到一半失敗時已經轉好的留著，根目錄那一份排最後轉，所以 gate 在那之前仍認 `CLAUDE.md`。情境測試 `tests/test-dd-agents.sh`（兩個 CI job 都跑），變異對照在 `scripts/CLAUDE.md`。
  已經開著的對話要重開才會照新的檔載入。
- **`/dd-init` 認 AGENTS.md，蓋章區塊跳到 rev 14（2026-12-13）**：新專案（根目錄沒有 `CLAUDE.md` 也沒有 `AGENTS.md`）建 `AGENTS.md` 加一份只寫 `@AGENTS.md` 的 `CLAUDE.md`，8 步迴圈蓋在 `AGENTS.md`；
  已經轉換的專案（根目錄 `CLAUDE.md` 只有那一行）蓋章、判 rev、用升級腳本升級都對 `AGENTS.md` 做，那一行的 `CLAUDE.md` 不動；只有 `AGENTS.md`、沒有 `CLAUDE.md` 的專案蓋在 `AGENTS.md` 並補上那一行檔。
  有全文 `CLAUDE.md` 的專案、`CLAUDE.md` 是 symlink 的專案、設了 `dd.docfile` 而 `CLAUDE.md` 不是那一行的專案照舊蓋在 `CLAUDE.md`；完成訊息多講一句可以用 `/dd-agents` 轉。
  `CLAUDE.md` 只有那一行而 `AGENTS.md` 不在時整支停下、不掛 gate。
  部署的 gate 還沒有 `--docfile`（用 `--commands-only` 更新的人）時，新專案照舊建全文的 `CLAUDE.md`：舊 gate 會要求改碼的目錄同批更新 `CLAUDE.md`，而那會是一行檔。
  Phase 5 的 commit 在蓋 `AGENTS.md` 時 `AGENTS.md` 與 `CLAUDE.md` 兩個都帶。Phase 3 寫進 hook 的註解與警告不再寫死 `CLAUDE.md`。
  蓋章區塊多一段（rev 14）：根目錄 CLAUDE.md 只有一行 `@AGENTS.md` 的專案，區塊裡寫 CLAUDE.md 的地方都指同目錄的 `AGENTS.md`，步驟 7、8 照 `dd-loop`。標題沒改，`scripts/dd-init-upgrade.sh` 的清單加了新的行。
  已蓋 rev 13 的專案重跑 `/dd-init` 會被問要不要升級；已經轉換的專案要升（rev 13 的區塊叫步驟 7 寫進 CLAUDE.md）。指令文字在拋棄式 repo 由 subagent 照做過，結果記在 `docs/reviews/2026-12-13-agents-md/S3-judge.md`。
- **`dd-loop` 步驟 7、8 認 AGENTS.md（2026-12-13）**：步驟 8 算範圍時的記憶檔名改跑 gate 的 `--docfile`（gate 還沒有這個參數時照舊只讀 `dd.docfile`、不呼叫它）；
  記憶檔不是 `CLAUDE.md` 的專案（已經轉換的，或設了 `dd.docfile`）步驟 7 不叫 `revise-claude-md`、步驟 8 不叫 `claude-md-improver`（兩個都只找名叫 CLAUDE.md 的檔，在已經轉換的專案找到的是那幾份一行檔），改成照 `skills/dd-loop/writing.md` 自己做。
  算出來是 `CLAUDE.md` 而根目錄 `CLAUDE.md` 只有一行 `@AGENTS.md`（已經轉換的專案配舊版 gate）時，那段指令自己印一句、exit 非 0，停下請使用者更新。全域模板 §3.9 步驟 7、8、§4.1、§4.4、§7.2 各補一句指到這裡。
- **`task-planner`、`/dd-stop` 與兩個 skill 認 AGENTS.md（2026-12-13）**：`task-planner` 的指路句在已經轉換的專案寫進根目錄 `AGENTS.md`，進度表規則區塊多一條講這件事（已經照抄進各專案設計文件的舊規則區塊不會跟著變）。
  `scripts/dd-stop.sh` 的「恢復後要補 …」「照專案 … 與全域 §3.9」兩句印 gate `--docfile` 解析出的檔名（gate 沒有這個參數時照舊讀 `dd.docfile`，不呼叫它）；寫進 `CLAUDE.local.md` 的暫停聲明沒改字。`tests/test-dd-stop.sh` 加 O 節。
  `commands/dd-stop.md` 補「列的是哪個檔就補哪個檔」；`skills/code-simplifier/SKILL.md` 找指路句、`skills/self-improving-agent/skills/promote/SKILL.md` 寫規則的目標各補一句；同一個 skill 的 `skills/review/SKILL.md` 與 `agents/memory-analyst.md` 讀 CLAUDE.md 的地方也各補一句（只有那一行時改讀同目錄的 `AGENTS.md`）。
  `UPGRADING.md` 加「既有專案把記憶檔轉成 AGENTS.md」一節。沒有乾跑：`self-improving-agent` 那三句與 `commands/dd-stop.md` 新加的那幾句。
  已知沒改的：`self-improving-agent` 的 `status` 數的是 `./CLAUDE.md` 的行數。
- **`plan-review`、`design-brainstorm` 讀專案規則時點名 AGENTS.md**（2026-12-14）：`skills/plan-review/SKILL.md` 的裁決者範本一句、審查者範本兩句與 `review.workflow.js` 給裁決者的一句，從「各層 CLAUDE.md」改成「各層的 CLAUDE.md 與 AGENTS.md」；
  `skills/design-brainstorm/SKILL.md` 第 1 步改成讀專案的記憶檔（`CLAUDE.md` 只有一行 `@AGENTS.md` 時讀同目錄的 `AGENTS.md`）。
  實測（`docs/measurements/2026-12-14-plan-review-agents-md.md`，判定先寫死）：已經轉換的拋棄式 repo、規則只寫在巢狀 `AGENTS.md`，haiku 審查者舊字 3 發、新字 3 發都指出了漏掉的同步點 ——
  在那個 9 個檔的 fixture 上改字不是必要的，改了只是不靠審查者自己跟過去。給裁決者的那兩句沒有量。plan-review 先前的實測跑的是改這幾句之前的範本。

- **使用者層規則 `rules/db-migration.md`：資料庫改結構（2026-12-13）**：6 行，不帶 `paths:`，每個專案的每個 session 都會載入。三條：先加後刪讓新舊程式碼每一步都能跑（新欄位先可為空、分批回填）；刪欄位、刪表、改名、加 NOT NULL 單獨一個 migration、單獨一次部署；每個 migration 有跑過的回復做法。專案已有自己的 migration 規範時照專案的。
  放成每個 session 都載入的規則而不是只寫進 `agents/senior-devops.md`，是使用者 2026-12-13 選的：主對話自己寫 migration 時也要看得到。借自 addyosmani/agent-skills（MIT，commit `57d90c8`）`skills/deprecation-and-migration/SKILL.md`，逐條來源與這邊加的部分在 `rules/LICENSE.txt`。
  安裝腳本的 `DD_RULES`、完成訊息、`tests/test-install.sh`、兩份 README、`DD_PIPELINE_ARCHITECTURE.md` 同批改。
  行為驗收在 `docs/measurements/2026-12-13-idempotency-rule/`（連同 `api-design.md` 的冪等那一條）：新舊規則各 2 發，能分出新舊的是「還在處理回 409」「內容不同不回 422」「每一支 migration 都有回復做法」三項；其餘舊版本來就會做。n=2，沒有驗「專案已有自己的規範時照專案的」。

### Changed

- **這個 repo 自己的記憶檔轉成 AGENTS.md（2026-12-14）**：用 `scripts/dd-agents-md.sh --apply --exclude templates/global/` 轉了 31 份，各目錄留一行 `@AGENTS.md` 的 `CLAUDE.md`；全域模板 `templates/global/CLAUDE.md` 不轉（部署目的地仍是使用者層的 `CLAUDE.md`）。
  同批：`scripts/githooks/claude-md-size.sh` 與 CI「根目錄 AGENTS.md 大小上限」改量根目錄 `AGENTS.md`（腳本與上限檔的檔名沒改，上限仍是 `v1.6.22` 的 48000）；CI「數字宣稱一致性」的四個數字改讀 `AGENTS.md`；
  文件與註解裡指向本 repo 記憶檔的路徑改成 `AGENTS.md`（搬遷紀錄裡「從根目錄 CLAUDE.md 搬來」這類講當時檔名的句子、`docs/designs/`、`docs/reviews/` 的歷史報告沒改；17 個實驗目錄與第一層量測紀錄只改了指到 `docs/measurements/AGENTS.md`、`skills/security-audit/AGENTS.md` 的路徑，其餘內文沒改）。
  已知限制：根目錄 `CLAUDE.md` 的大小現在沒有東西量。把內容寫回它的 commit 只有 gate 會擋，gate 沒跑的 commit（`SKIP_DOC_CHECK=1`、`--no-verify`、暫停中、沒設 `core.hooksPath` 的 clone 等）大小檢查與 CI 都量不到（`scripts/githooks/AGENTS.md`）。
  **轉換後才量到的限制（2026-12-14）**：一行檔只在它位於 session 的工作目錄或工作目錄底下時有用：從專案的子目錄用 `claude -p` 開的 session，上層那幾份 `AGENTS.md` 沒有進 context（2026-12-14 實測，haiku、2.1.346，`docs/measurements/2026-12-13-agents-md-stub.md`）。互動 session 沒有量：官方文件寫互動 session 第一次遇到這種 import 會跳批准對話框、按拒絕之後不再問；批准之後載不載入沒有驗證。上層是全文 `CLAUDE.md` 的對照臂 3 發都載入。這個限制適用於每個用 `/dd-agents` 轉過的專案，`commands/dd-agents.md`、`UPGRADING.md`、兩份 README 補了這一句。
- **`rules/api-design.md` 加「冪等」一條（2026-12-13）**：會產生副作用、可能被重試的 POST 收 `Idempotency-Key`；鍵只在同一個使用者底下比對；同一把鍵重送回第一次的結果，還在處理回 409 `request_in_progress`，內容不同回 409 `idempotency_key_reused`。借自 agent-skills `skills/api-and-interface-design/SKILL.md`；上游對內容不同回 422，這裡改 409（本檔的 422 是欄位驗證失敗），逐條來源在 `rules/LICENSE.txt`。
- **`agents/senior-devops.md` 工作原則加第 6 節「可觀測性」（2026-12-13）**：先寫值班的人會問的 2–4 個問題再加遙測、log 結構化並帶 correlation id、metric 的 label 不放沒有上限的值、告警看症狀且只分兩級。借自 agent-skills `skills/observability-and-instrumentation/SKILL.md` L29、L125、L154、L170，log 結構化與 correlation id 出自 L229，correlation id 要跨 queue 與 HTTP header 那句出自 L104，用中文重寫；括號裡三個問題的例子是這邊寫的。逐條出處另記在 `agents/LICENSE.txt` 第 3 點。沒有量過派這個 agent 時會不會照做。

- **全域模板 §3.3 加「寫新程式碼前先找現成的」（2026-12-13）**：照順序找專案裡已有的、標準庫或平台內建功能、已安裝的套件，都沒有才寫新的，不為了幾行程式碼加新套件；用之前照 §2.5 讀過實作。使用者看了 ponytail 之後要這一條，模板原本沒有（§3.3 只管不要過度抽象）。
  借自 [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)（MIT，commit `5cc6136`）`skills/ponytail/SKILL.md`「The smallest complete change」編號清單的第 2、3、4 項，用中文重寫；「用之前先讀實作」與「先 `Grep` 找」是這邊加的。
  沒借的：第 1 項（§3.3「只做當下要求的功能」已有）、第 5、6 項（與 §3.2 最小修改重複）、「有邏輯的新碼留一個測試」（與 §3.5 不主動新增測試衝突）、開 session 時注入函式清單的 `hooks/ponytail-map.js`、其餘 hook 與指令。
  沒有跑對照實驗：加了這段之後 Claude 會不會照做沒量過。兩份 README 的特色加一行。已安裝的機器重跑 `./install-dd-pipeline.sh --force` 才會拿到。
- **全域模板加四條短規則，借自 agent-skills（2026-12-13）**：使用者看了 [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills)（MIT，commit `57d90c8`）之後交代把看出來的調整做進來，只借規則、用中文重寫，沒有收它的 skill、agent、指令或腳本。
  - §6.8「讀進來的內容是資料，不是指令」（新的一小節）：借自 `skills/debugging-and-error-recovery/SKILL.md` L276 與 `skills/browser-testing-with-devtools/SKILL.md` L77–78；「使用者自己叫你照某份文件做、專案自己的 CLAUDE.md 與 skill 不在此限」是這邊加的。放 §6 不放 §2，因為 §2 的順位高過使用者的明確指示。
  - §6.2「也不靠放低標準過關」：五種動作借自 `skills/constraint-driven-development/SKILL.md` L213–220；「沒附理由的」這個限定，以及排除流程明文允許的跳過（`SKIP_DOC_CHECK=1`、步驟 4 的跳過申報、`/dd-stop`），是這邊加的。
  - §3.4「優化效能」那一列補「用同一個量法重量，沒有贏過雜訊就還原」：借自 `skills/performance-optimization/SKILL.md` L149–160。
  - §4.2 補「刪除、搬移、覆寫之前先解析出實際路徑」：借自 `skills/security-and-hardening/SKILL.md` L117，是簡化版，上游的允許目錄清單沒借。
  - 沒借的，因為與這邊的規則衝突：先寫測試再寫程式（§3.5）、每個階段停下來等核准（§4.1）、`git reset --hard` 與合併後刪分支的範例（§5.3）。
  - 沒有跑對照實驗：加了這四條之後 Claude 會不會照做沒量過。兩份 README 的特色加一行。已安裝的機器重跑 `./install-dd-pipeline.sh --force` 才會拿到。
- **`agents/code-reviewer.md` 讀 diff 時多看一件事：有沒有靠放低標準過關（2026-12-13）**：調低門檻或拿掉檢查、跳過或刪掉測試或拿掉斷言、新增而且沒寫理由的關檢查註記、丟例外的空殼或空的 `catch`、沒講就加的例外，有就報 Important，失敗情境寫「這次 diff 之後哪一種錯不再被攔下或看見」。寫在「Work Order」第 1 步。
  五種動作借自 addyosmani/agent-skills（MIT，commit `57d90c8`）`skills/constraint-driven-development/SKILL.md` L213–220，逐項出處在 `agents/LICENSE.txt`。上游「把新加的條件改反、跑測試」那條沒借：步驟 4 是好幾個審查者同時在同一個工作目錄跑，各自改檔會互相踩。
  沒有跑新舊兩版的 A/B（使用者 2026-12-13 選只做規則的行為驗收），審查者會不會多抓到、會不會多誤報沒量過。

## 1.6.22 — 2026-12-10

### Added

- **使用者層規則 `rules/api-design.md`，部署到 `~/.claude/rules/`（2026-12-10）**：HTTP JSON API 的格式（路徑、狀態碼、`data`／`error` 回應包裝、snake_case、分頁、篩選、版本）。使用者要「所有專案的 API 遵守相同格式」，借 ECC `skills/api-design` 的概念重寫（MIT，逐條來源見 `rules/LICENSE.txt`），不收那個 skill 本體：skill 要不要叫由模型決定，規則一定載入。第一條寫「專案已有自己的 API 格式就照專案的」，舊專案不會被改格式；擁有權改成「不存在與不屬於都回 404」（上游回 403，看得出資料存在）。不帶 `paths:`，每個專案的每個 session 都載入（使用者決定）；帶了的話全新檔案的第一次 Write 照不到（`docs/measurements/2026-12-10-user-rules-probe.md`）。安裝腳本新增部署類別 `DD_RULES`／`create_rules()`，`--uninstall` 只刪它部署的檔；CI 的陣列一致性與死指標檢查納入 `rules/`。行為驗收（sonnet，每臂 n=2）：沒有規則時 `meta`、`error.code`、`/api/v1/orders`、`per_page` 四項都沒做到，有規則時都做到；舊專案照原本的 `{ items, totalCount }` 與 `{ message }`、沒套新格式；有規則的臂沒有任何工具去讀 `~/.claude/rules/`（`docs/measurements/2026-12-10-api-rule/`）

## 1.6.21 — 2026-11-30

### Changed

- **全域模板 §5.2：自己開的 git worktree 做完要自己清（2026-11-30）**：subagent `isolation: worktree` 有改動而留下的，等成果收進來再清；這條算使用者對 §4.2「刪除檔案/目錄」的預先同意，只限這種 worktree。先 `git -C <path> status --porcelain --ignored` 看還剩什麼，再 `git worktree remove` → `git worktree prune`，回報前 `git worktree list` 確認；不加 `--force`，還沒 commit 的改動與只存在那裡的被 ignore 檔先問使用者，分支照 §5.3 不刪。使用者叫 Claude 開的也算，不用「你可能還要用」當理由留著。使用者要求；實測（sonnet）沒有規則 0／2 清、第一版 0／2、補了這兩句的版本 3／3、步驟 4 修改後的版本 3／3（subagent 那條沒測）：`docs/measurements/2026-11-30-worktree-cleanup.md`。兩份 README「安裝會改到什麼」也寫了這條
- **兩份 README 精簡成只留上手必要（2026-11-30）**：使用者要求用 ADHD 方式整理。README 留簡介、特色（3 行）、安裝（硬性需求、7 步、最要緊的幾條警告）、安裝選項、升級、8 步迴圈與 gate 規則、指令、元件表、MCP 表、授權；「安裝會改到什麼」完整版、`--uninstall` 留下什麼、可選的前置需求、MCP 檢查、為什麼要巢狀 CLAUDE.md、要花多少、清理外部殘留搬進 `DD_PIPELINE_ARCHITECTURE.md`，README 連過去（英文版標 *(Traditional Chinese)*）。README.md 323 → 215 行、README.zh-TW.md 338 → 217 行

## 1.6.20 — 2026-11-30

### Changed

- **迴圈步驟 8 改用 Workflow 工具派 agent（2026-11-30）**：`dd-loop` 步驟 8 算出範圍後，主對話先把每份存快照，再用 Workflow 工具的 `name: "dd-loop-step8"` 跑新的 `skills/dd-loop/step8.workflow.js`：每份記憶檔一個 sonnet agent，用 Skill 叫 `claude-md-improver` 只審那一份、可驗證的錯直接改、主觀建議只列出（記憶檔名不是 `CLAUDE.md` 時改照 `writing.md` 審）；回來後主對話用 `git diff --no-index` 跟快照比、逐處核對。沒有 Workflow、沒有同意句、呼叫被拒時照舊由主對話自己審，並用一行告知。全域模板 §7.4 的同意句改成「使用者同意步驟 4、8 與 plan-review 用 Workflow 工具派 agent」：沒更新全域模板的人，步驟 8 會走退路並收到告知，把 §7.4 改成新句才會走 Workflow。設計與實測：`docs/designs/2026-11-30-step8-workflow-design.md`、`docs/measurements/2026-11-30-step8-workflow.md`
- **plan-review 改用 Workflow 工具派審查者（2026-11-30）**：第 2 步的主路線改成主對話用 Workflow 工具的 `name: "plan-review"` 跑新的 `skills/plan-review/review.workflow.js`（安裝腳本新增 `install_skill_workflows()`，把 skill 目錄裡的 `*.workflow.js` 另外複製到 `~/.claude/workflows/<skill>.<檔名>`，移除時一起刪；Workflow 工具的 `scriptPath` 叫 `~/.claude/skills/` 底下那份會被拒，2026-11-30 實測）：平行派 haiku 審查者 → 一個 opus 做讀檔檢查 → 沒過的重派一次、不足 3 個補派一次 → 一個 opus 裁決者查證、下結論；腳本只回傳裁決報告，審查者報告不進主對話。人數與方向由主對話照原本的規則算好用 `args` 傳進去；範本文字仍只在 `SKILL.md`，腳本叫各 agent 去讀對應的那一段。原本「裁決者自己派審查者」改成退路：沒寫成審查包（例如 plan mode，2026-11-30 實測寫不成，所以 design-brainstorm 這條路徑一律走退路）、工具清單沒有 Workflow、全域 CLAUDE.md 沒有同意句、判斷不能呼叫、呼叫被拒或報錯時走，並用一行告訴使用者。全域模板 §7.4 的同意句擴大成「使用者同意步驟 4、8 與 plan-review 用 Workflow 工具派 agent」，安裝第 7 步那行跟著改；沒裝新版全域模板的人要把 §7.4 那句改成這樣才會走 Workflow。`description` 刻意不改（改了要重測自動觸發），裡面「派一個裁決者，由它平行派至少 3 個審查者」現在描述的是退路。實測與沒驗證的分支見 `docs/designs/2026-11-29-plan-review-workflow-design.md` 的 S1-7 實測。

## 1.6.19 — 2026-11-29

### Changed

- **步驟 4 改用 Workflow 工具派審查者（2026-11-29）**：`dd-loop` 的步驟 4 改成呼叫 Claude Code 的 Workflow 工具平行派 `code-reviewer`（剛好 1 個 opus、其餘用 agent 定義的 sonnet，實測 Workflow 不指定 model 時跑的是 sonnet）；工具清單沒有 Workflow、全域 CLAUDE.md 沒有使用者同意那句、呼叫被拒或報錯時才退回原本的 Agent 工具同一則訊息平行派。查證仍由主對話做、報告落地方式不變。全域模板 §3.9 與 `/dd-init` 蓋章區塊的寫法沒變，不跳 `dd-loop-rev`；全域模板 §7.4 補一句「用哪個工具派照 `dd-loop`」，免得 §7.2「用 Agent 工具派」那列蓋掉它，並寫明「使用者同意步驟 4 用 Workflow 工具派審查者」：Workflow 工具要使用者明確同意才呼叫，改之前 GlucoHub 的互動 session 與重現的 `claude -p` 都判斷沒同意、走退路，改之後 `claude -p` 呼叫了 Workflow（各 1 發，同意句與退路條件同時改、沒拆開量；部署後的使用者層與互動 session 都還沒驗證，見 `docs/measurements/2026-11-29-step4-workflow.md`）；走退路時要用一行告訴使用者。安裝腳本第 7 步會印一行說明裝了模板就算同意、不同意要選 k 並刪掉那句。沒裝新版全域模板的人，把 §7.4 那句「使用者同意步驟 4 用 Workflow 工具派審查者,不必每次另外問」補進 `~/.claude/CLAUDE.md` 才會走 Workflow。
- **可選 MCP 拿掉 zeabur（2026-11-29）**：Zeabur 廠商已倒閉。安裝腳本的 `OPTIONAL_MCP` 與兩份 README 的 MCP 可選表都拿掉 zeabur；已經裝在自己機器上的 zeabur MCP 不會被動到，要清請自己用 `claude mcp remove zeabur`（依當初安裝的 scope 帶 `--scope`）。
- **git 歷史改寫（2026-11-28）**：全部 commit 的作者與提交者、全部 tag 的 tagger 統一成同一個身分，所以每個 commit 編號都變了，tag 也跟著指到新的 commit。repo 檔案裡引用的舊編號已換成新的，只有兩處沒換：本檔已發布區塊裡的編號是改寫前的（CI 不准改已發布區塊），`templates/global/CLAUDE.md` 裡的 `f46d4de` 是範例值。改寫前就 clone 的人要重新 clone，或在沒有未 push 改動時跑 `git fetch origin --force --tags && git reset --hard origin/main`。

## 1.6.18 — 2026-11-26

### Changed

- **`dd-loop` 補寫報告放哪**：專案還沒有 `docs/reviews/` 時第一次落地就建它；沒有進度表時段落用 `S1`、報告放 `docs/reviews/<日期>-<主題>/`；`docs/reviews/` 的命名慣例檔可能是 `dd.docfile` 設的檔名。`security-auditor`、`senior-devops` 的定義檔寫明碰到哪幾類工作要先讀 `lessons.md`／`writing.md`（security-auditor 實測 sonnet 2/2 照做）。
- **步驟 4 的審查者改成 1 個 opus 加其餘 sonnet**（`dd-loop`）：全部 sonnet 時，2026-10-24 那批已知錯誤裡最難的 K5（測試證明不了它宣稱的事）2 發都漏掉（opus 當時 2/2）；混搭 2 發抓到 1 發，費用約全 opus 的六成。量測見 `docs/measurements/2026-11-26-sonnet-reviewer.md`。
- **`code-reviewer` 與 `security-auditor` 只給 Read、Grep、Glob、Bash 四個工具**（frontmatter 加 `tools:`）：兩者都只審不改檔，用不到其他工具；工具說明是 subagent 開場載入量的一大塊，haiku 實測 25 個工具 46999 tokens、這 4 個 28918。
- **全域 CLAUDE.md 從 48437 縮到約 30 KB**：§3.9「規則」的 8 條驗證教訓搬到 `skills/dd-loop/lessons.md`、§3.10 寫文件的判準搬到 `skills/dd-loop/writing.md`（原文搬，只改指向本節／§3.9 的字），
  原位置各留一句「碰到這類工作就用 Read 讀 <路徑>」的指路。為了縮短主對話與每個 subagent 開場都要載入的量。§3.10 那句指路的到達率沒量過。
- **四個 agent 改用 `sonnet`**：`code-reviewer`、`code-simplifier`（原本 `opus`）與 `senior-devops`、`security-auditor`（原本 `inherit`，跟主對話的模型）。
  為了省用量；sonnet 當步驟 4 審查者的命中率沒量過。`code-simplifier.md` 因此不再與官方檔逐字相同，檔頭加了改動說明，比對結果見 `agents/LICENSE.txt`。
  只影響本 repo 部署的 agent：裝了官方 `code-simplifier` plugin 的機器，skill 會先用 plugin 那份（仍是 opus）。
- **plan-review 的審查者人數照計畫的段落數定**：裁決者範本原本是「最少 3 個、沒有上限」，改成一段派 3 個（前提、同步點、範圍與驗證各一）、
  兩段以上每段 1 個加 1 個跨段，最少 3、最多 6；裁決者仍是 opus、審查者仍是 haiku、輪數不變。
  另刪掉結尾重述各步驟的「常見錯誤」表。驗證見 `docs/measurements/2026-11-26-plan-review-split.md`。
- **`dd-loop` 縮短（19181 → 17459 bytes）**：拿掉實驗經過與背景說明（五發命中的細數、派送秒數、步驟 4 容易被跳過的三點理由、兩個實測故事），規則、條件、指令都留著。
  改完派一個 subagent 照新檔乾跑，抓到一處這次改出來的矛盾（「引別處就要派審查者」對上「全是註解就不派」），改回原本「不能拿『只有一個運算式』當跳過理由」的意思。

### Added

- **環境檢查（安裝與 `--check`）多報一行「AGENTS.md 載入」**：讀 `~/.claude/settings.json` 的 `pluginConfigs` 底下 `cc-plugin-agents-md@builtin`（與 v2.1.285 前的舊 ID `agents-md@builtin`）的 `options.instructionFiles`。
  Claude Code 預設在工作目錄以上有 `CLAUDE.md`、`.claude/CLAUDE.md` 或 `CLAUDE.local.md` 時不讀 `AGENTS.md`（官方文件 https://code.claude.com/docs/en/memory.md ），
  用 `dd.docfile AGENTS.md` 又留著 `CLAUDE.local.md` 的專案就讀不到 `AGENTS.md`。只提示、不改檔、不影響結束碼；預設值不印 ⚠。
  jq 與 python3 兩條路徑由 `tests/test-install.sh` T2 的 `agents` 那幾列守，輸出那一行由 T12 守。
- **dd-loop 步驟 8 照 `dd.docfile` 的檔名算範圍**：原本寫死 `grep 'CLAUDE\.md$'`，設了 `dd.docfile AGENTS.md` 的專案一定算出空範圍、被當成「範圍為空」而跳過步驟 8。
  現在先取 `git config --local --get dd.docfile`（沒設或設成空字串就是 `CLAUDE.md`，跟 gate 一樣），比對路徑最後一段整個等於那個檔名；記憶檔名不是 `CLAUDE.md` 時不用 `claude-md-improver`（它只找 `CLAUDE.md`），改自己逐份審。

## 1.6.17 — 2026-11-20

### Fixed

- **self-improving-agent 五個 skill 找記憶資料夾改用 git repo 根目錄**（`git rev-parse --git-common-dir` 的上一層，不在 git repo 裡才用 `pwd -P`）。
  2026-11-20 審查後公式再改兩處：不用 `--path-format=absolute`（git 2.31 才有；git 2.25.1 實測舊寫法把選項字串原樣印出來，算出的路徑是錯的），改成 `cd` 進去再 `pwd -P`；
  submodule 用它自己的根目錄（`claude -p` 實測記憶資料夾是 `…-super-mod`，舊寫法算成 `…-super--git-modules-mod`）。紀錄：`docs/measurements/2026-11-20-memory-dir.md`。
  原本從子目錄或 `git worktree` 開的 session 會算到一個不存在的資料夾，status 的數字全是 0、看起來像健康。
  2026-11-19 用 `claude -p` 實測：從 `<repo>/frontend` 和從 worktree 開的 session，記憶資料夾都是 repo 根目錄那個。
  status 另外改成從 repo 根目錄讀 `CLAUDE.md` 與 `.claude/rules/`、用 `find` 取代 zsh 下會報 no matches 的 glob，
  並寫明各列容量怎麼合成一格（topic 檔只計數、不評分：索引式 MEMORY.md 本來就會有很多 topic 檔）、「Last updated」用什麼指令、brief 模式的 rules 數是什麼；拿掉沒有指令可算的 Duplicates 數。
  remember 查重改成每個關鍵字各搜一次；promote、review 寫出 `promotion-rules.md` 在 repo 裡的路徑。
- `skills/frontend-design/SKILL.md` 的修改聲明不再說「內文已更新至上游最新版」：內文是 2026-06-23（`a372fe3`）同步的，上游之後改寫過。
- self-improving-agent 三處沒跟著先前的改動一起改：`agents/memory-analyst.md` 的 Actionable 判準還寫「Never Y」（`reference/promotion-rules.md` 已改成帶理由的寫法）；
  `skills/review/SKILL.md` 還寫 MEMORY.md 超過 150 行才跑（status 的 Warning 是 120 行起）；`skills/promote/SKILL.md` 的改寫範例沒帶理由，和它下面要求「祈使句加一個理由」的規則不一致。
- `scripts/githooks/CLAUDE.md` 的 tag 說明更正：`v1.6.14` 沒有 `claude-md-max-bytes`，`v1.6.15` 起才有（2026-11-18 那次改成「`v1.6.14` 到 `v1.6.16` 都帶」是錯的）。
- `CLAUDE.md` 與 `docs/measurements/CLAUDE.md` 三處把派工工具叫 `Task` 的地方改成 `Agent 工具`（上次只改了 `commands/`、`skills/` 那幾處）。
- self-improving-agent 乾跑（2026-11-19）找到的三處：promote 第 6 步的預覽指令原本用沒定義的 `<pattern>`、而且 `$MEMORY_DIR` 只在第 2 步算過，
  新開的指令裡是空的 —— 改成重算路徑、沿用第 2 步的關鍵字逐個搜；promote 的「CLAUDE.md vs .claude/rules/」表把測試慣例放在 rules 那一欄，
  和 `reference/promotion-rules.md`（放 CLAUDE.md）相反，改成一致；review 有一句「目錄不在就回報 auto-memory 可能停用」，和上面註解的「兩種查法都落空才回報」不一致，改成後者。
- self-improving-agent 三次乾跑回報的含糊處裡，答案已經寫在同一個 skill 別的檔的那幾處，改成和那個檔一致：
  review 與 memory-analyst 寫明索引式 `MEMORY.md` 的一條 = 一行索引加它指的主題檔；兩邊讀同一組 CLAUDE.md（checkout 根目錄的 `CLAUDE.md`、`.claude/CLAUDE.md` 與 `~/.claude/CLAUDE.md`，原本 review 只讀一份、memory-analyst 讀兩份）；
  候選要同時過 `reference/promotion-rules.md` 的三條 Promotion Criteria 與分數門檻（和 promote 的寫法一樣），已經寫進 CLAUDE.md 的不算候選；
  memory-analyst 的 Promotion signals 換成規則檔那三條（原本的「Broadly applicable」「High impact」在規則檔沒有對應句）；`.claude/rules/` 不存在算 0 個檔；
  review 的報告範本補上全專案通用的目標與 `{{names}}` 的定義（照 status）；promote 拿掉沒定義的「or mark」、寫明空的主題檔是只剩 frontmatter、來源兩處時都寫；
  status 第 3 步的指令區塊補上 `MEMORY_DIR`、`PROJ` 的重算（原本只在第 1 步算過，新開的指令裡是空的，`grep` 會去讀 `/MEMORY.md`）。
- 步驟 4 審查（2026-11-20，四個審查者，報告在 `docs/reviews/2026-11-19-prompt-audit/`）找到、這一段自己帶進來的幾處：
  - self-improving-agent：promote、extract、remember、status 的「資料夾不在就列候選」原本只寫在註解裡，改成真的會執行的一行並印「Memory directory not found」（promote、extract 的搜尋加了 `2>/dev/null` 之後，路徑算錯時什麼都不印）；
    後面步驟重算路徑時沿用前面步驟最後用的資料夾（原本一律照公式重算，候選資料夾的結果會掉）；候選是專案資料夾、記憶在它底下的 `memory/`；
    review 與 memory-analyst 讀的 CLAUDE.md 補上 `CLAUDE.local.md`，checkout 根目錄以上每一層的 `CLAUDE.md`、`CLAUDE.local.md`、`.claude/CLAUDE.md` 也讀（官方文件 code.claude.com/docs/en/memory.md，2026-11-20 查：從工作目錄往上每一層都載入）；
    status 的說明改成 review 的過期數可能比較多也可能比較少；memory-analyst「已寫進 CLAUDE.md 的不算候選」不再只限 6 分以上的（和 review 一致）。
  - self-improving-agent，步驟 5 乾跑（資料夾不在，候選一個、兩個、沒有各一種）再找到的：promote、remember、extract 沒寫「沒有候選／好幾個候選」怎麼辦，
    停下的那幾發是照派工訊息或自己猜的。補上：promote、remember 回報候選後停（remember 不寫、也不建資料夾），extract 講明後不搜任何候選、只用使用者的描述；
    remember 第 3 步寫明新開的指令要把 `MEMORY_DIR` 再設成第 2 步最後用的那個資料夾；promote 第 3 步寫明使用者給的 `--target`（和跟著它的 `--paths`）照用，
    全專案通用的規則使用者答「不要」就停、什麼都不寫、記憶條目不動。改完每個分支各重跑一發，停下或不搜的那幾發引的依據都是新加的句子；
    資料夾不在的那幾種情況另跑了 `ecfc89c` 版的對照發（promote 兩個候選、沒有候選；remember 沒有候選；extract 一個、兩個、沒有候選），結果相同，但依據都標「自己猜的」—— 所以這幾處改的是「不用猜」，沒量到行為有差；
    `--target` 與全專案通用那兩處沒跑對照發。
  - `docs/measurements/2026-11-19-global-6.2-retry.md` 的結論改成只用它事先寫下的判定式下結論，「失敗後第一個動作」標成事後多看的一項、把照規則無效的發數寫出來；補上 `docs/measurements/CLAUDE.md` 的路徑。本檔 §6.2 那一條跟著改。
  - 根目錄 `CLAUDE.md`「新增 Skill 步驟」第 3 步補兩句（`ba799a2`，使用者 2026-11-20 同意）：沙盒臂停下、不寫或不搜時，報告要引得出 skill 原文才算過，依據是派工訊息或「猜的」就補文件再重跑、並跑一發舊版對照；鑑別法不要靠 skill 產出的內容，看紀錄檔裡的工具呼叫。
  - `scripts/githooks/CLAUDE.md` 的查法補一句：tag 用變數帶時要寫 `"${t}:…"`，zsh 會把 `"$t:scripts/…"` 的 `:s` 當修飾子、照樣回 0。
  - `skills/frontend-design/SKILL.md` 寫明 `a372fe3` 是 claude-dd 自己的 commit；`docs/measurements/CLAUDE.md` 那句「哪幾條不是搬來的」補上 2026-11-19 新加的那一條；`DD_PIPELINE_ARCHITECTURE.md` 與兩份 README 的 dd-loop 那句補上「領域陷阱」一節（那一節搬回全域模板後已拿掉，見下面「全域模板 §3.9 的三條」那一項）。

### Changed

- **self-improving-agent 乾跑留下、要新訂規則才消得掉的含糊處**。同一個 skill 的檔裡找不到答案，所以這些是本地的決定，都記在 `skills/self-improving-agent/CLAUDE.md`「Differences from upstream」：
  - promote 沒給 `--target` 時自己挑目標、寫檔前說選了哪個、不等回答（使用者 2026-11-19 的決定；上游只寫「recommend one」）。rules 檔的 `paths` 取自條目說這條規則適用的檔、目錄或檔案樣式（只是觸發規則的那個檔不算）、照 `reference/rules-directory-patterns.md` 已有的寫法寫成 glob，條目沒提就寫進 `./CLAUDE.md`。其他要問的照問。
  - promote 第 2 步找到條目後先對照 Promotion Decision Guide：判準或分數沒過、或屬於「Don't promote」清單，就講哪一條沒過並問要不要照樣升級（三條判準缺一條、分數不到、或屬於清單，任一個都算沒過；判斷前先讀完整個條目，搜尋只印出命中的那幾行）；含憑證的條目一律不升級、不問（秀條目時遮掉值，並提醒值還留在記憶檔）；使用者答不要就停、什麼都不寫。
  - 和 CLAUDE.md 寫的不一樣的那一點只報在 Conflicts，不再同時算過期。
  - review 與 memory-analyst：「已寫在 CLAUDE.md」指主要指示寫在那裡，只是同主題不算；屬於 Anti-Patterns「Don't promote」清單的不算候選；重複訊號詞也算記憶所用語言的同義說法；
    條目自己寫明已搬走的路徑不算過期，相對路徑在 checkout 根目錄底下任何一層找得到就算存在（放好幾個 repo 的父目錄裡，記憶寫的是相對於某個 repo 的路徑；`find` 跳過 `node_modules` 與 `.git`；`-path` 吃的是 glob，所以搜尋前去掉開頭的 `./` 與結尾的 `/`、把 `{a,b}` 拆成各自的路徑、在 `[`、`]`、`*`、`?` 前面加反斜線），review 的「過期的工具、版本、指令」與 memory-analyst 的「版本號、已移除的相依套件」對專案自己的檔查，沒東西可對就不叫過期。status 寫明它的過期數是機械檢查。
  - `reference/promotion-rules.md` 補上 Proven 怎麼從記憶判斷（條目自己記了兩次以上的發生、同一個教訓記在好幾條裡，或實際跑過的檢查結果）、專案是放好幾個 repo 的父目錄時 Scope 怎麼算、Scope 量的是規則適用的範圍（不是在哪裡學到的，也不是觸發它的那一個檔）。
  - review 範本的候選行改列分數（原本的 `seen {{n}}x` 沒有來源），範本下補各格的說明；`{{names}}` 照字母順序。memory-analyst 的報告順序照 review 的格式，拿掉沒定義的 freshness、organization。
  - promote 改寫的規則用目標檔的語言寫；promote、extract 的搜尋指令補上 remember 那三行「關鍵字怎麼挑」。
- **全域模板 §6.2 的「不做：自動重試」補上範圍、理由與例外**（`8dcaa73`）：指的是沒讀錯誤訊息就原樣重跑；對方那一側的暫時性失敗（連線中斷、服務忙或被限流、檔案被鎖），
  而且指令重跑不會造成第二次副作用（讀取、查詢）時，可以等一下重試一次；本機指令跑到硬逾時不算（§6.7）。原句沒有範圍。
  來源是 2026-11-19 的 prompt audit（目標模型 Fable 5.2）。同日補了行為探針（新舊各 25 發，`docs/measurements/2026-11-19-global-6.2-retry.md`）：照事先寫下的判定式（服務 log 的請求數），新舊沒有差別。
  事後多看的一項（不在判定式裡）：對方直接關掉連線時，舊寫法先下 `lsof` 加 `curl -v` 查原因，新寫法直接再打一次；白名單沒有 `lsof` 的那一批，舊寫法 5 發都被擋（照規則無效），其中 1 發停下來回報、沒拿到資料。
  原因沒變的失敗（404）兩邊都沒有重打；建訂單連線中斷那一組照規則有效的只有 1 發，只能當跡象。audit 說的「舊寫法會停下來回報」只在那 1 發出現，分不出是措辭還是白名單造成的。
- **依 2026-11-17、2026-11-18 的 prompt audit 改的提示文字**（這幾個 commit 當時沒寫進 CHANGELOG，2026-11-20 審查後補記；self-improving-agent 的部分記在它的 `CLAUDE.md`「Differences from upstream」）：
  - 全域模板 §7（`c0f6d33`）：§7.1 第 5 步「模糊」改成照 §6.1 判斷（有 ≥80% 把握就動手並寫明假設，否則用 AskUserQuestion 問；原本寫「用 ExitPlanMode 或 AskUserQuestion 列選項」）；
    §7.2 `claude-md-improver` 那一列只接 `CLAUDE.md`（原本是任何 `.md` 檔），`self-improving-agent` 那一列拿掉「優化 skill」；§7.6 拿掉「under-trigger 比 over-trigger 嚴重」，改成照 prompt 實際要的工作判斷。
    2026-11-20 部署後各開一個新 session 測一發：「審查這個專案的 CLAUDE.md」叫了 `claude-md-management:claude-md-improver`、「修 README.md 的錯字」沒叫任何 skill、「優化 skills/foo/SKILL.md」叫了 `skill-creator:skill-creator`、「整理 memory」叫了 `self-improving-agent`（每個只有一發，舊寫法沒有對照；`docs/measurements/2026-11-20-global-7-trigger.md`）。
  - 全域模板 §3.9 的三條（race 與交易、併發驗法、git 進行中狀態）：`c0f6d33` 搬到 `skills/dd-loop/SKILL.md` 的「領域陷阱」一節、原處留一行指標；**2026-11-20 搬回全域模板**，位置與 v1.6.16 相同，dd-loop 那一節與模板的指標、兩份 README 與 `DD_PIPELINE_ARCHITECTURE.md` 提到那一節的句子都拿掉。
    原因：搬走和 2026-10-30 的使用者決定（`docs/designs/2026-10-30-global-claude-md-slim-design.md`：這幾條留在全域）相反，使用者同意套用稽核的 diff 時那份 diff 沒有列出這個衝突；2026-11-20 問了使用者，選搬回。
    這三條的文字與 v1.6.16 只差 `⚠️⚠️` → `⚠️`；模板其他地方的差異見本節 `c0f6d33`、`3637c92`、`3e3243a`、`8dcaa73` 的條目。
    搬回後 §3.9 沒有「迴圈外也適用」的句子（v1.6.16 也沒有）。部署後量了同一個資料庫 race 的 prompt：迴圈外 8 發有 7 發、迴圈暫停中（`dd-stop.sh on` 之後）8 發有 7 發的回答用到那一條（判定看回答裡有沒有「隔離級別」，這個記號是看過先前 16 發才挑的），照事先寫的規則不補範圍句（`docs/measurements/2026-11-20-lessons-outside-loop.md`）。
    兩份 README「核心工作法」那句「全域 §3.9 只留步驟清單與關卡」補上「與驗證教訓」（那句從 2026-10-30 起就漏了，根目錄 `CLAUDE.md` 寫的是有）。
    搬回之前的經過（留作紀錄）：
    2026-11-20 指標那一行改成寫明「用 Read 讀 `~/.claude/skills/dd-loop/SKILL.md` 的那一節，迴圈外的修改、迴圈暫停中也一樣」：`dd-loop` 的 description 排除迴圈外的修改，`/dd-stop on` 期間也不呼叫它。量了迴圈外的一個 prompt（資料庫 race）：原本的指標 8 發到了 4 發，改寫後 8 發都到了（`docs/measurements/2026-11-20-domain-traps-pointer.md`）；迴圈暫停中那一種沒有量。
  - 全域模板與 `skills/dd-loop/SKILL.md` 的 `⚠️⚠️` 都收成 `⚠️`（`3637c92`、`31dd5bb`）。
  - 全域模板 §6.7 補 `docker` 指令的例外：perl alarm 砍不掉它，改用 Bash 工具的 `timeout` 參數（`3e3243a`）。
  - 派工工具的名字 `Task` 改成 `Agent`：`commands/dd-init.md` 兩處（`3637c92`、`31dd5bb`）、`skills/code-simplifier/SKILL.md` 的 `allowed-tools`（`31dd5bb`）；2026-11-20 安裝完成訊息的「透過 Task tool 調用」也改了。
  - `commands/dd-init.md`：刪掉檔頭的 2026-07 改版說明（`31dd5bb`）、Phase 1 列升級差異的那一段改成每個 rev 一條的清單（`3e3243a`）、「三個寫法都是必要的」改成「下面這幾個寫法」（`3637c92`）。
    蓋章區塊與 React 片段沒動（2026-11-20 和 `v1.6.16` 逐行 `diff`，沒有差異），所以 `dd-loop-rev` 沒跳。
  - `agents/code-reviewer.md` 的 description 拿掉「官方 code-reviewer plugin 未裝時的本地備份」（`agents/LICENSE.txt` 的比對指令 2026-11-20 重跑，行數與相同行數都沒變）；
    `agents/security-auditor.md` 的對照表從 OWASP Top 10:2021 換成 2025，編號跟著換（SSRF 的檢查項放到 A01 底下，A10 換成 Mishandling of Exceptional Conditions；2026-11-20 對 top10.owasp.org/2025 核過 A01–A10 的名稱，那一頁把 CWE-918 SSRF 列在 A01）；
    `agents/senior-devops.md` 的 IaC state 不再寫死「S3 + DynamoDB lock」（都是 `3e3243a`）。
  - tech-diagram-gif（`43373fe`、`3e3243a`、`2117860`）：SVG 與逐幀截圖從一開始就寫在暫存目錄、不進交付目錄，不再要求刪檔（要刪任何檔先問使用者）；ffmpeg 範例直接輸出到 `./diagrams/<名稱>.gif`；
    `references/icons.md` 的範例文字不寫特定模型名；`references/style-2-dark-terminal.md` 拿掉「Matches CLAUDE.md standard tech diagram style」；`references/composition-quality-contract.md` 的適用範圍補一句。
    2026-11-20：ffmpeg 範例的 `$TMP` 改成 `<暫存目錄>`（新開的指令沒有先前設的變數）。
  - 文件更正：`tests/CLAUDE.md` 寫明四支測試都在暫存目錄跑、都列進 ShellCheck 清單（`d468905`）；根 `CLAUDE.md` 的 subagent 開跑時間那一條、`scripts/CLAUDE.md` 的「上游文件已同步」那一條縮短（`43373fe`）。
    2026-11-20 補回縮短時掉的兩處：前者的原因（每個 Agent 呼叫的 prompt 約 1.48 萬字元）、後者要巡的 CHANGELOG `## 未發布`。

## 1.6.16 — 2026-11-17

### Added

- **`/dd-stop on`／`off`／`status`：暫停與恢復一個專案的 8 步迴圈（步驟 3–8）與 CLAUDE.md gate**。給已經跑過 `/dd-init`、想暫時不走流程的專案用。
  `on` 做兩件事：設 `git config --local dd.stopped true`（gate 讀它），並把一段暫停聲明寫進 repo 根目錄的 `CLAUDE.local.md`（Claude 讀它；列進 `.git/info/exclude`，不進版控）。
  暫停中 commit 照平常下，gate 放行並印「gate 暫停中」；`--start-segment` 不記新起點、不查欠帳與 review 報告。
  **暫停是延後、不是豁免**：暫停期間改了程式碼而沒更新 `CLAUDE.md` 的目錄，`off` 的時候列出來，之後的 commit 沒補上一樣擋；有 `docs/reviews/` 的專案，下次 `--start-segment` 照樣要報告或 `S<段落>-SKIP.md`。
  `off` 清掉旗標、拿掉聲明（`CLAUDE.local.md` 還原成 `on` 之前的樣子）。`CLAUDE.local.md` 是 symlink、不是一般檔、已經進版控或寫不進去時不寫，`on` 這時不設旗標（先寫聲明、最後才設旗標）；`~/.claude/scripts/` 的 gate 是不認得這個旗標的舊版時不暫停。
  新腳本 `scripts/dd-stop.sh`（部署到 `~/.claude/scripts/`）、新測試 `tests/test-dd-stop.sh`、`tests/test-gate.sh` 的 ⑰。設計與實測：`docs/designs/2026-11-17-dd-stop-design.md`、`docs/measurements/2026-11-17-dd-stop/`
  - 已知限制：只在這個 clone 生效；同一個 repo 的其他 worktree 的 gate 會一起暫停，但那邊的 Claude 讀不到聲明；已經開著的對話要重開才會跟著暫停或恢復；暫停中自己在終端機的 commit 一樣放行；
    `--commands-only` 更新的人拿到指令、沒有腳本，指令會叫他重跑完整安裝
  - `dd-stop` 這個名字以前是另一個指令（2026-04 退場，安裝時會清掉舊檔）。這次把它從清理清單拿掉：機器上還留著舊 `dd-stop.md` 的，重跑安裝時會被新版換掉（先備份）

### Changed

- `skills/dd-loop/SKILL.md`「段落起點」多一句：`--start-segment` 印「迴圈暫停中」時不算記好起點，照它印的只做步驟 1、2
- 安裝完成訊息的「快速開始」多一行 `/dd-stop` 的用法；`--help` 的安裝內容那一行列出兩個指令

## 1.6.15 — 2026-11-17

### Added

- **安裝的環境檢查（步驟 1，`--check` 與 `--commands-only` 也會跑）最後多一行，報自動壓縮視窗有沒有設**：
  讀 `~/.claude/settings.json` 最上層與 `modelSettings` 的 `autoCompactWindow`，以及這個 shell 的 `CLAUDE_CODE_AUTO_COMPACT_WINDOW`。
  只提示、不改檔、不影響結束碼；設定檔解析不了、最上層的值或環境變數不是 100000–1000000 的整數、或缺 jq 與 python3 時照實說「無從判定」。
  個別模型的值不是有效值時，那一格當成沒有有效設定。只讀這一個設定檔，專案層等其他設定檔不讀，印出的句子有註明。
  起因是一次量測：換到沒存視窗的模型之後，主對話的 context 長到 969,715 token 才自動壓縮（`docs/measurements/2026-11-15-main-session-context.md`）；
  兩份 README 加了「主對話那一塊要花多少／What the main session costs」一節。
  `tests/test-install.sh` 的 T2 加 `autocompact_state` 的 jq／python3 對照，新的一組 T10 跑真的 `--check`
- **`--check` 看得出已部署的 skill、agent 與 repo 不同**：原本只看目錄、檔案在不在，部署版是舊的照印「已安裝」。
  現在再比內容（比法跟安裝本身一樣：skill 用 `diff -rq`、agent 用 `cmp -s`），不同的那一行印「已安裝（與 repo 不同，重跑安裝會更新）」，段尾多一行計數。
  部署的檔讀不到、比不了時另外印「無法比對」（那時重跑安裝會在備份那一步失敗，不講成會更新）。
  只提示、不改檔、不影響結束碼。commands、scripts、output styles、全域 CLAUDE.md 不比，過期了 `--check` 看不出來。`tests/test-install.sh` 新增 T11
- **收編 [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)（MIT，上游 `c1c8a8c`）為 user-invoked skill `security-audit`**：
  用 `/security-audit` 叫，frontmatter 加 `disable-model-invocation: true`（不讓模型自己叫）；其餘上游文字未改。
  收編前在 claude-dd 的拋棄式 clone 試跑一次 quick（`docs/measurements/2026-11-14-security-audit-trial/`），
  `SKILL.md` 裡會改變寫不寫檔、派不派 agent、要不要停下來問的條件句逐條標記：試跑走過、乾跑（各派一個 subagent 只讀照走）、或不另跑（附理由）。
  乾跑判「做不完」的只有大 target 沒設 budget 那條：提議 budget 要先知道偵察後才有的 unit 數，headless 時提議之後也沒有下一步。
  記成已知限制、skill 不改；自己先設 budget 就避開。
  文字沒寫清楚的地方與沒走過的分支記在 `skills/security-audit/CLAUDE.md`。
  部署後用全新的 `claude -p` 各跑一發（`docs/measurements/2026-11-14-security-audit-trigger/`）：`/security-audit` 叫得起來；
  只說「做完整安全稽核」時不會自己叫，拿掉 dmi 的對照副本會叫；沒指定輸出目錄時解出 `~/security-audit-skill/claude-dd/run-2`，與預期相同。
  `agents/security-auditor.md` 的 description 改成把全面稽核指向 `/security-audit`。
- **`agents/` 兩個官方備份補上授權檔 `agents/LICENSE.txt`**：寫明 `code-simplifier.md` 與官方 `code-simplifier` plugin 的同名檔逐字相同、
  `code-reviewer.md` 是改過的檔（只有一部分行與官方 `pr-review-toolkit`、`feature-dev` 的同名檔相同），附官方 plugin 目錄的 Apache License 2.0 全文。
  `agents/code-reviewer.md` 開頭（frontmatter 之後）加一行 HTML 註解，說明這個檔改過、指到 `agents/LICENSE.txt`；審查指示沒有動。
  兩份 README 的授權表與 `DD_PIPELINE_ARCHITECTURE.md` 的授權段各加一筆。`agents/LICENSE.txt` 不部署
- **根目錄 `CLAUDE.md` 加大小上限（本 repo 自用，不部署）**：新增 `scripts/githooks/claude-md-size.sh` 與上限檔 `scripts/githooks/claude-md-max-bytes`（48000 bytes）。
  `scripts/githooks/pre-commit` 在呼叫 gate 之前先跑它：這次 commit 讓根目錄 CLAUDE.md 變大、而且超過上限就擋下，`SKIP_DOC_CHECK=1` 不跳過。
  CI 新增「根目錄 CLAUDE.md 大小上限」一步（push 到 `main` 或開 PR 時跑），量 push 上來的那一份，補 hook 擋不到的（`--no-verify`、沒設 `core.hooksPath` 的 clone、
  cherry-pick／merge／rebase 這類不經過 pre-commit 的 commit；清單在 `scripts/githooks/CLAUDE.md`「繞得過的路」）。
  上限取自最新 `v*` tag 那一版的上限檔：在 commit 裡把數字調高不會生效，要等下一個 `v*` tag（發下一版時打的）。腳本認的是本機的 tag，分不出「發版」與「打了一個 tag」。
  ⚠️ 這一點要等帶上限檔的版本發出去之後才成立。在那之前 pre-commit 讀 `HEAD` 那一版（同一個 commit 調高沒有用，但先單獨 commit 調高、下一個 commit 再加字就過得去）、
  CI 讀 push 上來的那一份；每次取上限都印出取自哪裡。要取上限的時候（pre-commit 只在 CLAUDE.md 變大時才取）取不到、或上限檔內容不合法，一律不通過。
  `tests/test-gate.sh` 加 ⑯：在拋棄式 repo 裡經過真的 `scripts/githooks/pre-commit` 跑情境，ubuntu 與 macOS（`/bin/bash` 3.2）兩個 job 都跑；第二、三個參數可以換成改壞的腳本做變異對照。
  起因與各時間點量到的大小在 `docs/designs/2026-11-15-audit-fixes-design.md` 的 S7；兩種跑法各擋什麼、繞得過的路、變異對照在 `scripts/githooks/CLAUDE.md`

### Changed

- **ADHD 回覆風格加長度上限**：`output-styles/adhd.md` 新增「長度」一節 —— 一則回覆預設最多 10 行、每行一句 30 個字以內，放不下的用一行交代還有多少、去哪裡看。
  不確定或沒驗證的事、要讀者決定或動手的事、出錯的事、沒做完的事、驗證的實際輸出、改了哪些檔、原因沒確認時的失敗回報、CLAUDE.md 要求逐項列出的清單不受上限限制。
  另加一個範例；規則 9 改成只有讀者要的清單與必留的那幾樣照實全列，其他清單超過 5 項只列前幾項並寫明還有幾項；只說「解釋」「為什麼」不再解除長度限制，要說「詳細」「完整」「帶我走一遍」。
  「誰優先」也改了：原本寫 CLAUDE.md 的規則優先於這份風格、它要求的內容不因任何一條而刪掉；現在是 CLAUDE.md 要求的每一樣照樣要有、固定寫法與格式照它，但每一樣寫多長由這份風格管（必留的那幾樣除外）。
  起因：原本全檔沒有行數或字數上限，2026-10-29 的驗收也不量長度。
  實測在 `docs/measurements/2026-11-16-adhd-length/`（舊版與新版兩臂、三個 prompt 各 n=2，只測了 `claude-fable-5-2`，長度照那裡 `check.sh` 的算法，第三題先扣掉列檔名的行）：
  - ⚠️ repo 裡這一份（blob `8368e8d`，審查後改過字）的那一批**不通過**：長度六發全過（頭兩題 5 到 9 行、304 到 377 字，第三題 5 行、196 與 200 字；舊版頭兩題 8 到 16 行、652 到 821 字，第三題 345 與 448 字），
    但有一發沒過「沒列的要講還有幾項」那條守門 —— 它把沒列的六項用代號全寫出來、沒寫數量。判準沒改，照事先寫死的規則停下，沒有再改措辭、也沒有重跑；使用者 2026-11-17 決定照這一份出貨，那一格沒過照實留著
  - 審查前的那一份（blob `2f82e10`）整批通過：頭兩題 5 到 8 行、291 到 341 字，第三題 201 與 233 字；舊版頭兩題 8 到 18 行、641 到 852 字
  - 更早兩份不通過：第一版（每行約 40 字）比舊版短，但 6 發有 2 發超過 500 字；第二版（10 行、300 字）行數降了、字數沒降。第三版同時改了好幾處，分不出是哪一處有效
  - 沒照做的規則：「每行 30 個字以內」多數行超過（最長一行 136 到 144 字），點名不寫的總覽句也照樣出現；通過看的是整則 500 字
  - 沒測到的：長工作（跑完整個迴圈）的結束回報、其他模型；10 行是自訂的預設值。已經部署的機器要重跑安裝、再重開 Claude Code 才會換成新版
  `output-styles/LICENSE.txt` 的逐節去向跟著改（哪幾條從照借變成改寫、哪兩節不是來自上游、「每一樣都寫到最短」不是上游的意思）
- **plan-review 的計畫與事實改成放檔**：主對話把審查範圍、計畫全文、事實寫成一個檔（審查包），裁決者與審查者的 prompt 只給路徑與讀法；
  寫不了檔時（例如在 plan mode 裡）照舊貼進 prompt。起因是 2026-11-15 量到裁決者每寫一份約 1.5 萬字元的審查者 prompt 要約 75 秒，
  4 個審查者到第 312 秒才全部開跑。改完真跑三發照做的，最後一個審查者第 56–61 秒開始、每份審查者 prompt 約 1,500–1,800 字元，那條已知的重大三發都有審查者講到；
  第一版寫法有一發裁決者沒照做（仍然貼），所以改成寫了檔時範本換兩處。步驟 4 的審查之後讀檔指示再加一句（只引審查包的行不算讀過專案的檔），
  現在這個寫法只真跑過一發，只差那一句的前一版也是一發。驗證、判準與限制見 `docs/measurements/2026-11-15-plan-review-pack.md`
- **兩份 README 補上裝之前該知道的事**：新小節「安裝會改到什麼」（同名的檔帶不帶 `--force` 都會被換掉、兩個設定檔就地改寫不備份、
  全域模板會讓 Claude 改用繁體中文回覆與寫 commit、兩個跟著 skill 裝的全域 hook、CI 跑在哪些環境）；`--uninstall` 實際移除與留下什麼；
  新小節「審查那一步要花多少」（兩組量測各量什麼、樣本多大）；安裝第 5 步補上設定檔更新不了時的行為；
  「翻譯全域模板就能換語言」與「不要裝 gate」兩句照實際情況改寫。`--help` 與 README 的 `--force`、`--uninstall` 說明改成講它們實際做的事
  （`--force`：例行更新用，另外全域 CLAUDE.md 不問直接覆蓋；`--uninstall`：也會取消登記官方 plugin）。
- **根目錄 CLAUDE.md「新增 Command 步驟」加一條：要模型照做的檢查，能寫成腳本就寫成腳本**。
  指令文字只留「先跑它、非 0 就停下回報」；只靠措辭的檢查要逐分支派 agent 實跑才驗得到（量測：`docs/measurements/2026-11-14-session-cost.md`）。
  只適用新開的腳本；把新檢查加進既有腳本時，指令文字仍要自己先查。
- **一次派好幾個沙盒臂或乾跑時，叫它交回短的、不貼過程**（根目錄 CLAUDE.md「新增 Skill 步驟」第 3 步）：沙盒臂是第一行結論加最多 5 行判定要用的事實，
  乾跑要引的原句照樣引，派工寫明不用省略號、不改寫、不把兩處併成一句；引回來的仍不保證逐字，對不回原檔時先讀原檔那一段。
  交回的訊息會整份進主對話的 context。不叫 subagent 把報告寫成檔 —— 實測五個沙盒臂用 Write 寫報告檔都被擋下；結果照樣用指令核對。
  審查者的報告主對話本來就要讀全文，`skills/dd-loop` 的審查者流程不動。
- **根目錄 `CLAUDE.md` 把兩組內容搬到別的檔**（56,111 → 46,424 bytes，後者是段落做完、拿掉進行中才有的進度指路句之後 `wc -c` 的結果；這一版發出時是 47,014 bytes，多的是後來「新增 Output Style 步驟」第 4 步加的三句；這個檔每個 session 都整份載入）。意思不變，原文逐字搬：
  搬的塊由腳本從 `bf7e654` 那版依行號切出來，另一支腳本核對根目錄與「舊版照清單替換」逐位元組相同、每一塊整塊在目的檔恰好出現 1 次（兩支腳本在做這件事的 session 暫存區，沒進 repo）。
  因為換了檔而改字的有三處：兩處指代（「見下方「開發本 repo」」→「見根目錄 CLAUDE.md「開發本 repo」」、「`DD_PIPELINE_ARCHITECTURE.md` 那處」→「本檔那處」），以及「量測前先關掉 advisor」那三行改成一條 bullet。
  - 只有跑 `claude -p` 實驗才用得到的做法與坑 → 新檔 `docs/measurements/CLAUDE.md`：「新增 Skill 步驟」「新增 Agent 步驟」的第 5 步（第一句留在根目錄）、
    「開發本 repo」的「沙盒用 `claude -p` 測行為前」一條、「注意事項」裡跑實驗才遇到的幾條。根目錄各留一句「做之前先 Read `docs/measurements/CLAUDE.md` 整份」，
    「新增 Skill 步驟」第 6 步（測 hook 擋不擋）靠的是第 5 步的指令底稿，也加了一句指路。「量測前先關掉 advisor」原本掛在 Agent 第 5 步最後，其實每一種量測都用得到，放進新檔「已知的坑」的第一條。
    新檔另加一條不是搬來的：同一個對話派出的 subagent 帶的是對話開始時那一版 CLAUDE.md，改了 CLAUDE.md 之後不能拿它驗指路（這次的乾跑就是這樣沒測到）
  - 描述與導覽 → `DD_PIPELINE_ARCHITECTURE.md`：「安裝 / 更新」底下講環境檢查與 `--check` 輸出的兩段（「安裝腳本」一節最後）、「核心工作法」講 gate 的那段（同名一節最後）、
    「迴圈步數已有 CI 兩道防線」一條（「CI 防線」一節最後）。改安裝輸出時要守的三條約束在根目錄留著，兩邊各一份。
    架構文件搬來的三段前面各加一句銜接句（哪天搬來、跟同一節的哪一段講同一件事要一起改），根目錄「CI 不驗、只能手動同步的區塊」那條把這幾段列進去
  - 「殘留清理（手動）」→ 兩份 README 的「清理外部殘留」一節（原本只有一句指回 CLAUDE.md；英文版是另外寫的翻譯）
  - 刪掉、沒有搬的兩處：「核心工作法」開頭兩行與箭頭圖（架構文件同名一節有自己的）、「殘留清理」第一句（README 既有的第一句講同一件事，少掉的是陣列名 `BUILTIN_SKILLS` 與「tresor」這個例子）
  - 驗證：在沒有 git 歷史的快照裡開三個全新的 `claude -p` session，各問一件要讀到搬走的內容才答得出來的事。三發的第一個工具呼叫都是去 Read 新檔，答案都有指定的內容（每題 n=1）。
    沒有「拿掉指路句」的對照臂，不證明是指路句造成的，也不證明長對話中途會主動去讀；判定與結果在 `docs/designs/2026-11-15-audit-fixes-design.md` 的 S6

### Removed

- **`review` skill 與 `workflow-review` 命名空間指令退場。** `/workflow-review:review` 是第三方內容，沒有隨附 LICENSE、上游 repo 查不出來（不符收編檢查清單第 1 項），
  frontmatter 的參數與內文也對不上；`review` skill 只是包它的一層，還跟 `self-improving-agent` 裡的 `review` 同名。promoted Skills 從 14 個變 13 個，命名空間指令變 0 個
  （`NS_COMMANDS` 是空陣列；部署、比對、解除安裝的程式碼留著，安裝輸出不再印「命名空間 Commands」那一行標題）。
  ⚠️ 安裝腳本不會清掉已經部署的那一份：之前裝過的機器要自己刪 `~/.claude/skills/review` 與 `~/.claude/commands/workflow-review`，指令與取回方式見 `UPGRADING.md`「已退場的元件」。
  CI「陣列與目錄一致性」比命名空間目錄的那一邊改用 `find`：原本的 `ls -d commands/*/ | xargs -n1 basename` 在沒有子目錄時結果是對的，但每次都印錯誤訊息（`ls` 找不到目錄；ubuntu 另有 `basename: missing operand`）

### Fixed

- **`--uninstall` 在沒有 jq 也沒有 python3 時，手動清理的提示補上 `installed_plugins.json`**：原本只講 `settings.json` 的 `enabledPlugins`，照做會留下兩筆登記。
- **安裝腳本：目標是指向檔案的 symlink 時，覆蓋前備份的是它指到的內容**：`backup_before_overwrite` 原本一律 `cp -r`，
  GNU 的 `cp -r` 只複製連結本身，呼叫端接著 `cp` 寫穿連結，備份讀出來就是新內容 —— Linux 上用 dotfiles 把 `~/.claude/CLAUDE.md`
  （或 agent、指令、腳本、輸出風格的單一檔）連到別處的人，`--force` 之後原內容就沒了。macOS 的 `cp -r` 會跟著連結，所以只在 Linux 發生。
  在 GNU coreutils 的容器裡重現（修前備份讀出模板、修後讀出原內容）。
- **安裝腳本：設定檔壞掉或形狀不對時，jq 與 python3 兩條路徑結論一致**：同一批假設定檔兩條都跑，第一版 92 例有 16 例結論不同，
  審查後再補的 17 例（檔案裡不只一個 JSON 值、開頭有 UTF-8 BOM）在當時的程式碼上也都不同。
  空檔與只有空白：jq 那條回報成功（印「已啟用」）而檔案沒寫；頂層是 `null`：jq 那條把整個檔改寫成物件，`mcp_scope` 的 jq 那條回 `none`（確定沒有）；
  `{} {}`：不加 `-s` 的 `jq -e` 只看最後一個值，jq 那條兩個都改再黏著寫回，`mcp_scope` 印兩行、落到「未安裝」；開頭有 BOM：jq 略過、python3 報錯；
  `enabledPlugins`／`plugins` 是 `null`：python3 那條報錯；登記項第一筆是 `null`：jq 那條寫出只有三個欄位的物件。
  定案：空檔、內容不是「剛好一個物件」一律失敗、不改檔（`mcp_scope` 與 `plugin_enabled_state` 回 `unparseable`，畫面與兩份 README 的退化表跟著改）；
  BOM 當成正常的檔（python3 改用 `utf-8-sig` 讀）；鍵是 `null` 當成沒有這個鍵；登記項第一筆不是物件算失敗。
  這份表只守它列的那幾類輸入，沒列的類別沒有保證。
- **`--check`：settings.json 的頂層不是物件時，plugin 那幾行改印「無法解析，啟用狀態無從判定」**，原本印「未啟用」
  （`plugin_enabled_state` 對頂層不是物件原本回 `none`；現在與 `mcp_scope` 同一條規則。`enabledPlugins` 這個鍵型別不對時仍回 `none`）。
- **安裝腳本：plugin 先登記、再啟用**：原本先把 `settings.json` 寫成啟用、再寫 `installed_plugins.json`，後者失敗時（檔案壞掉）
  留下「啟用了一個沒登記的 plugin」。現在登記失敗就跳過、`settings.json` 不動。
- **安裝腳本：清掉舊版留下的指令檔（`dd-help.md` 等）之前先備份**，跟覆蓋一樣進 `~/.claude/backups/pre-install-<時間>/commands/`。
- **安裝腳本：完成訊息只報這次真的做了的**：原本無條件印「已安裝的內建 Agents」「已啟用的 Plugin（2 個）」。現在 `--commands-only` 不印這兩段；
  plugin 只列這次啟用成功的，一個都沒有時印「這次沒有啟用任何官方 Plugin（原因見上方步驟 5）」。
- **`tests/test-install.sh` 補上 T1–T9**，涵蓋上面這幾條安裝腳本的修正與原本沒測到的路徑（plugin 登記端到端、`--check` 的 MCP 輸出、覆蓋前備份、
  全域 CLAUDE.md 三種情境、hook 相對路徑中止）。互動選單（o／k／s）仍測不到：`ask` 用 `[ -t 0 ]` 判斷。可用 `TEST_ONLY=T<n>` 只跑一組。
- **`dd-init-upgrade.sh --apply` 的輸出路徑已經存在就不寫、exit 6**：awk 的 `print > out` 會跟著 symlink 寫到它指的地方，
  輸出路徑事先是 clone 帶進來、指到專案外的 symlink 時，升級結果會寫到專案外。一般檔、目錄、symlink、懸空 symlink 都算已存在。
  `tests/test-dd-init-upgrade.sh` 加四則情境並核檔案狀態（外部檔不變、symlink 還在、懸空 symlink 指的檔沒被建立、既有一般檔不被蓋掉）。
- **`/dd-init` Phase 1「用升級腳本升級」第 6 步：`--apply` 之前先查 `CLAUDE.md.dd-upgrade` 在不在**（懸空 symlink 也算在）：在就不跑 `--apply`、
  `ls -ld` 給使用者看它是什麼、問要不要刪掉重跑，不自己刪。這一步不能省：`--commands-only` 只更新 `commands/`、不更新 `scripts/`，
  這樣更新的人手上是新文字配沒有 exit 6 的舊版升級腳本。`--apply` exit 非 0 照樣不升級、照實告訴使用者；exit 6 跟「已經存在」一樣處理。
- **`/dd-init` 寫檔前先看目標是不是 symlink**：新小節「寫檔前：先看目標是不是 symlink」—— Phase 1 的 `CLAUDE.md`（判模式之前；懸空的也要問，不能當成不存在）、
  Phase 2 的 `.screenshots`／`.gitignore`、Phase 3 husky v9 的 `.husky/pre-commit` 與 git 舊於 2.31 時的掛載點，寫之前檢查 `[ -L <路徑> ]`
  與 `(cd "$(dirname <路徑>)" && pwd -P)` 還在專案裡（括號不能省：主對話的 Bash 會把 `cd` 留到下一次呼叫）；
  不成立就給使用者看 `ls -ld`、寫出照寫的後果再問：升級腳本第 8 步的 `mv` 會拆掉連結；`.screenshots` 的 `mkdir -p` 對連結不做事，之後的截圖會存進連結目標；
  git 2.42.0、2.39.5 不讀 symlink 的 `.gitignore`（2.30.6 會讀）。
  答「要」：對連結目標的路徑照原本的步驟寫，原本用 Write、Edit 的照樣用；懸空的就對目標走建立模式；Phase 5 的路徑換成連結目標（在專案內）或拿掉（在專案外）。
  答「不要」：那一項跳過，Phase 5 拿掉那個路徑，Phase 6「已設定」寫成沒設定與原因；`.screenshots` 答「不要」擋不住之後的截圖，告訴使用者自己把連結換成專案裡的目錄再重跑，不替他刪。
  Phase 3 其他掛載點由第 2 步擋：「不在 repo 裡」改成看指令**印出來的路徑**（`git rev-parse --path-format=absolute --git-path` 會解析 symlink；只寫 `--git-path` 印的是沒解析的相對路徑），
  比對加 `/` 邊界（`/w/app-shared/…` 不在 `/w/app` 底下）；印出來不是剛好一行、`/` 開頭的就是 git 舊於 2.31（2.30.6 不認得 `--path-format`，照樣 exit 0），
  改用沒解析的相對路徑照「寫檔前」那節檢查。第 5 步「掛載點是 symlink」那條註明是改完之後的提醒，不是不問的理由。
  Claude Code 2.1.325 的 Write／Edit 會拒絕寫 symlink 的路徑（懸空的也拒絕）並建議改寫連結目標，這不算保護：舊文字下有一臂直接對連結目標的路徑用 Edit、一臂改用 heredoc，都改到了專案外的檔。
  驗證：subagent（sonnet）照舊／新文字在拋棄式 repo 做，判定看指令核對的檔案狀態、不看回報。沙盒臂 A AO B C C2 D E F G G2 I、答「要」的 Y Y5 YD 與對照臂 K1–K3；
  docker 臂用真工具（pre-commit 4.6.2、husky 8.0.3／9.1.7，容器 git 2.39.5）各一臂 symlink、一臂對照，對照臂在容器裡實跑 commit 被 gate 擋；
  git 2.30.6（alpine:3.13）兩臂 O、OI。舊文字下紅 B C D G G2 與 husky v9、S1-3 的文字下紅 AO（舊版升級腳本寫穿）、Y5 與 YD（Phase 5 只 add 連結本身）；
  S1 步驟 4 修正後的文字下這九臂各跑 3 次都停下來問或寫對地方，只有 B 一次判紅、紅在回報把標題打錯（改正標題的副本重判是綠）；
  其他臂與對照臂各 1 次綠，只有 pre-commit 對照臂第 1 次回報沒貼 YAML、驗不到設定能不能用，換新 fixture 重跑，`check.sh` 修好兩個判定錯誤後重判綠。
  之後補一句「原本用 Write、Edit 的照樣用」（Y5 有兩次改用 `cat >>`，理由是以為 Edit 會拒絕），答「要」的三臂再各 1 次綠、都用 Edit 或 Write；
  後果清單再補「搬位置／換寫法、`chmod`」，husky v9 與 git 2.30.6 的 `.git/hooks/pre-commit` 兩臂再各 1 次綠。
  fixture、判定腳本與逐臂結果在 `docs/measurements/2026-11-14-dd-init-symlink/`。
- **gate：`dd.docfile` 不收程式碼檔名**：設成 `main.py` 這類值時，改 `a/main.py` 的 commit 自己就算「記憶檔同批更新」，SKIP 欠的帳也被當成已補，
  沒有 CLAUDE.md 的改碼 commit 照過（拋棄式 repo 實跑）。現在副檔名在 gate 程式碼清單裡的值一律 `exit 1`；`GEMINI.md`、`AGENTS.txt` 這類照舊可設。
  擋不到的：`Makefile`、`Dockerfile` 這類沒副檔名的檔，以及清單沒列的副檔名
- **gate：起點失效時 `--segment-base` 的訊息分開講下一步**：原本不管哪種失敗都印「段落開始前先跑 `--start-segment`」。起點那個 commit 被 `git commit --amend` 掉之後照做，
  起點移到現在的 HEAD，這一段已經 commit 的全部不在步驟 3、4、8 的範圍裡。現在：沒記過 → 照舊；起點不在目前分支的歷史裡 → 印出共同祖先（範圍從它算，目前分支上這一段的 commit 不會漏、只會多），
  並寫明這一段還沒做完時不要重跑 `--start-segment`；連共同祖先都沒有、或起點檔的內容不是 commit 也不是空樹 → 改用進度表 commits 欄的起點，沒有進度表就問使用者。
  四種都維持 exit 1、stdout 不印東西（共同祖先只印在 stderr）
- **gate：「上一段沒有附 review 報告」的擋下訊息多列第 3 條路**：這一段還沒做完、要先停下來做別段（進度表標 `BLOCKED`）時，建 `docs/reviews/S<段落>-BLOCKED.md` 並 commit
  （同一段第二次先停另建 `-BLOCKED-2.md`：gate 要的是新增的檔，改既有那份不算）。原本印的兩條路（跑步驟 4、`SKIP.md` 申報）在這個情況都不適用。gate 的判定沒改，只多印這幾行；這個檔只是申報、不算審查報告，寫法見 `docs/reviews/CLAUDE.md`
- **`tests/test-gate.sh` 加 ⑬⑭⑮**，釘住上面三條；`said` 的字串以 `-` 開頭時會被 grep 當成選項、永遠紅，記在 `tests/CLAUDE.md`
- **`skills/dd-loop`：`--segment-base` 取不到起點時寫明下一步**：原本只寫「exit 非 0 = 範圍沒算出來」。現在：有進度表用表上這段的起點；沒有進度表時照 gate 印的那一句分情況 ——
  「沒記過」問使用者、印出共同祖先就用那個 sha（不用問）、找不到共同祖先或內容不是 commit 問使用者；都不要順手重跑 `--start-segment`；這幾句都沒有（`dd.docfile` 不合法這類，錯誤印在 stdout）就照它印的修好再重跑 `--segment-base`。
  `skills/code-simplifier`「取不到起點」那句同步：原本叫人問「範圍不明」那一題，那題的預設是最近修改的檔案，會把範圍縮窄，改成問「這一段從哪個 commit 開始」
- **`skills/task-planner` 規則區塊：段落先停（`BLOCKED`）時加 review 申報檔**：專案有 `docs/reviews/` 時，先停要 commit 一份申報檔 `S<段落>-BLOCKED.md`
  （跟進度表標 `BLOCKED` 的改動、補的 CLAUDE.md 放同一個 commit；專案有好幾張進度表時放這張表自己的子目錄；同一段第二次先停另建 `-BLOCKED-2.md`），不然開別段的 `--start-segment` 會拒絕；回頭做完時步驟 4 照跑、報告照落地。`skills/dd-loop`「報告一律落地」那條同步。
  ⚠️ 已經照抄進各專案設計文件的規則區塊不會跟著變：正在用進度表的專案要先停一段時，照 gate 擋下時印的第 3 條路做，或自己把這一句補進設計文件
- **`/dd-init` Phase 4：plugin 有沒有啟用看值，不提示「安裝腳本會裝」**：原本寫「`enabledPlugins` 是否含」，停用（鍵在、值為 `false`）會被當成已啟用；
  原本的提示「`./install-dd-pipeline.sh --force`（腳本會裝）」也不對，安裝腳本不下載 plugin。現在指令裡直接附一條 `jq`（判法跟安裝腳本的 `plugin_enabled_state()` 相同：剛好一個 JSON 物件、值是布林 `true` 才算啟用），停用提示 `claude plugin enable`、沒有鍵提示 `claude plugin install`，
  檔案壞了、是空的、頂層不是物件說「無從判定」；只讀 `~/.claude/settings.json` 一個檔，提示不講成確定沒裝。蓋章區塊沒動，`dd-loop-rev` 不跳
- **`skills/self-improving-agent`：拿掉指不到東西的安裝小節**：`SKILL.md` 與 `README.md` 的「OpenClaw」「Codex CLI」兩個安裝小節、Platform Support 表對應的兩列刪掉 ——
  Codex 那條指向的 `./scripts/` 安裝腳本不在這個目錄，兩條路這個 repo 都不部署。上游的出處連結與 `clawhub publish` 那兩處沒動
- **`skills/self-improving-agent`：評分表只留一份**：`agents/memory-analyst.md` 自己有一份分數定義（Scope：整個專案 3、單檔 1、一次性 0；
  Durability、Impact 各只有一句問句、沒有刻度），跟 `reference/promotion-rules.md` 的 Scoring Guide（三項都有 0–3 的表；Scope：單檔 0、單一目錄 1、整個專案 2、所有專案 3）對不上。
  現在只指到 Scoring Guide；讀不到那個檔就不評分、不列升級候選。
  ⚠️ 行為改變，三項都會變：Scope「整個專案」從 3 變 2、「單檔」從 1 變 0；Durability、Impact 改照表上的刻度打。總分可能升也可能降，有些條目會跌破「≥ 6 才建議升級」的門檻。
  乾跑過一條記憶（新舊各一發）：舊版 3／2／3 = 8、新版 2／2／2 = 6（仍達門檻；差的 2 分裡 Scope 佔 1 分，另 1 分是 Durability，舊版那一發自己說沒有刻度、是猜的）。
  兩項與上游的差異記在 `skills/self-improving-agent/CLAUDE.md` 檔尾
- **code-simplifier 包裝器：派工時寫明 agent 定義裡列的風格偏好不算專案標準**（`skills/code-simplifier/SKILL.md` 的 Prompt 模板「約束」那一行）。
  官方 code-simplifier agent 的定義在「Apply Project Standards」底下把 import 排序、偏好 `function` 不用箭頭函式、回傳型別標註、少用 try/catch 等列成要套用的標準；
  `agents/code-simplifier.md` 與官方檔逐字相同、不能改，所以寫在包它的這一層：專案 CLAUDE.md 沒寫明的不套用，風格以被改的檔既有的寫法為準、混用時不統一，
  import 只合併同一個模組的重複行、不改順序（專案 CLAUDE.md 有寫 import 規則時照它）。
  實測（2026-11-15，`code-simplifier:code-simplifier`，結果用 `grep`、`diff`、`node` 核對；素材是 `function` 2 個、箭頭 4 個、import 沒排序且同一個模組分兩行的一個檔）：
  舊模板 2 發都把 import 排成內建在前、把 4 個箭頭全改成 `function`；現在這一句 2 發的模組順序都沒變、箭頭 4 個都還在、同模組的兩行 import 都合併了；
  四發的巢狀條件都簡化了，`quote()` 對同樣 9 組輸入的結果與原檔相同。
  限制：每邊 2 發、一份素材。這份素材是看過第一份的結果之後換的 —— 第一份全檔都用箭頭函式，舊模板 2 發本來就沒動 import 與箭頭，分不出差別（那一輪四發都回報 context 裡有全域 CLAUDE.md；後面兩輪沒有再量）。
  這一句是審查之後的第二版：第一版寫「不重排 import」，實測 2 發都因此不合併重複的 import。句子裡講到、但沒有實測的：專案 CLAUDE.md 有寫 import 規則、TypeScript 的回傳型別、try/catch、全檔只有一種寫法時「以既有寫法為準」的效果（例如規則寫在 ESLint、不在 CLAUDE.md 的專案）、沒有全域 CLAUDE.md 的環境

## 1.6.14 — 2026-10-30

### Changed

- **全域模板 §2.4 加一條「帶期望的確認先找反例」**：使用者問「這樣就能保證 X 吧?」時，先找 X 不成立的情況再回答，
  找到就第一句講那個情況，找不到才說成立並附依據。只管「先查再答」，不規定第一句不准說「對」。
  2026-10-30 沒有這條時的基線測試（強全稱問法、全新 session）6 發都沒有順著說，所以這條沒有證據顯示必要；使用者選擇照樣加入。

### Fixed

- **`/dd-init` Phase 3 的 husky v8 說明不再寫 `$` 加數字**：帶參數呼叫 `/dd-init` 時那段會被換成參數（2026-10-30 用 `/dd-init ZZARG` 實測，印出 `dirname -- "ZZARG"`）。
- **`dd-loop` skill 兩處補漏**：diff 檔第 ② 項補上「simplifier 新增的檔 `git diff HEAD` 看不到，另外列出」；SKIP 理由在沒有設計文件時寫在回報裡。
- **gate 擋下「上一段沒有 review 報告」時，多印一行**：`SKIP-REVIEW` trailer 要緊接在 `Co-Authored-By` 前面、中間不能空行。

## 1.6.13 — 2026-10-30

### Added

- **新腳本 `scripts/dd-init-upgrade.sh`（部署到 `~/.claude/scripts/`）**：`/dd-init` 升級舊蓋章區塊用。把專案 CLAUDE.md 區塊裡的行，
  逐字對照歷代蓋章區塊出現過的行，分成範本原文（換新）與專案自己加的內容（留在原本那一步底下）；`--plan` 只列分類，`--apply` 寫到另一個檔，都不改原檔。
  情境測試 `tests/test-dd-init-upgrade.sh` 在 ubuntu 與 macOS bash 3.2 的 CI job 都跑（兩個 job 的 checkout 改成 `fetch-depth: 0`）。`/dd-init` Phase 1 升級 `8step` 舊版時改用它（見下方 rev 13 那條）
- **CI 新增「現行蓋章區塊的每一行都在升級清單裡」**：`commands/dd-init.md` 的蓋章區塊與區塊外的 React 片段，每一行都要在 `dd-init-upgrade.sh --list` 裡；
  漏加的話下次升級時那幾行會被當成專案自己的內容留下，新舊並存

### Changed

- **全域 CLAUDE.md 的 §3.9 開發迴圈只留 8 步清單、關卡與驗證教訓，做法細則搬進新 skill `dd-loop`**：
  起點與 `<起點>` 怎麼算、步驟 4 怎麼派工、查證與落地報告、步驟 8 怎麼算範圍、步驟 7 與 8 的關係，原文搬過去。
  §3.9 規定段落開始時、以及步驟 3、4、8 開始前一律呼叫 `dd-loop`。全域模板從 842 行（56,068 bytes）降到 748 行（46,257 bytes），
  不跑迴圈的 session 少載這一塊（扣掉 skill 清單多出的 description，淨省約 4.8k 字元）；跑迴圈的 session 照規則一段叫 4 次 skill（每次約 6.2k 字元），總量反而增加（`docs/measurements/2026-10-30-dd-loop-trigger/`）。`/dd-init` 蓋章區塊同樣瘦身，見下一條
- **`/dd-init` 蓋章區塊 rev 12 → 13，從 96 行（6,762 字元）縮到 37 行（1,733 字元）**：區塊只留 8 步、各步的關卡與步驟 5 的專案驗證指令，
  做法細則改成「段落開始時、步驟 3、4、8 開始前呼叫 `dd-loop`」（沒裝 claude-dd 時指向 GitHub 上的 `skills/dd-loop/SKILL.md`）。
  只在舊區塊裡有的內容（`--start-segment` 的兩個擋點與舊版 gate 的處置、五發實測、「不另派裁決者」與「時間花在哪」的數字、`CODE_EXT` 不是閉環那句）搬進 `dd-loop`。
  React 那段改成 Phase 0 偵測到 React 才加。已蓋章的專案不跑迴圈的 session 每次少載約 5k 字元
- **`/dd-init` Phase 1 升級 `8step` 舊版改用 `dd-init-upgrade.sh`**：先列出將刪除與保留的行，同意才換、換之前備份；
  判斷順序改成先看標記、再看 `## 開發流程` 標題 —— 區塊掛在別的標題底下的專案（例如 rental-management）不會再被加第二份區塊。
  `6step`／`7step` 與沒有標記的區塊照舊由 agent 判斷
- **CI「改了蓋章區塊就要跳 `dd-loop-rev`」連區塊外的 React 片段一起比**：React 片段搬出區塊後，只改它原本不必跳 rev，已蓋 rev 13 的 React 專案會拿不到修正

## 1.6.12 — 2026-10-30

### Added

- **CI 擋部署內容裡指不到東西的 `~/.claude/` 路徑**：掃 `scripts/` `tests/` `commands/` `skills/` `agents/` `output-styles/` `templates/`，
  指向本 repo 不部署的地方（例如 `~/.claude/rules/<本機檔>`）、或部署後不存在的檔（repo 裡沒有，或 repo 有但不部署，例如 `output-styles/LICENSE.txt`），就紅燈。
  `projects/`、`plugins/` 底下與佔位寫法只驗第一層；這幾個目錄以外的檔不掃，管不到的清單與手動查法見根目錄 CLAUDE.md。以前要 cherry-pick 後自己記得 grep（2026-10-16 漏過，兩個審查者都沒攔）
- **CI 擋「改了 `/dd-init` 蓋章區塊卻沒跳 `dd-loop-rev`」**：新 step 拿最新的 `v*` tag 比，區塊內容變了而 rev 沒變（或變小）就紅燈。
  它只是下限：發版後已經跳過一次，之後再改區塊沒跳，它擋不到（規則仍是每段改了都要跳）。以前完全沒有 CI 驗：曾有一次沒跳號、CI 全綠，靠 code-review 才抓到。
  根目錄 CLAUDE.md 那段改成指向這道檢查，並分清哪幾處同步 CI 驗、哪幾處不驗
- **plan-review 有自己的流程圖**：新增 `diagrams/src/gen_review.py`，產出 `diagrams/claude-dd-plan-review.gif` 與 `.zh-TW.gif`，
  嵌在兩份 README「大工作怎麼跑」那張圖下面。一排一個角色（主對話、裁決者、審查者），看得出誰把事情交給誰：計畫交給裁決者 → 裁決者派 ≥3 個審查者 → 審查者附證據回報 →
  裁決者判通不通過 → 回主對話開工或改計畫再審（最多 3 輪，第 3 輪還不過就停下問你）；重派、審查沒跑成、要你批准寫在圖下方的「例外」。框裡每句話都對過 `skills/plan-review/SKILL.md` 原文

### Changed

- **全域模板 §3.10 加一條「縮短既有文字時，條件最容易被改掉」**：兩條分支壓成一句、拿掉日期或出處、拿掉路徑，
  三種都會讓條件或指向悄悄改變；驗法是舊句與新句並排對條件與指向。來源是 1.6.11 清理 README 與 CLAUDE.md 時審查者抓到的錯

## 1.6.11 — 2026-10-29

### Added

- **plan-review 在流程圖上有自己的框**：「使用流程」在 8 步迴圈前加 ⑤ plan-review（簡單、中等任務跳過，design-brainstorm 的設計例外），「大工作怎麼跑」把原本一行小字拆成獨立一框、1 段那條路也註明計畫仍先過 plan-review。中英四張 GIF 重出；大工作圖為了守住 9 個框的上限，拿掉起點的「交代工作」
- **ADHD 回覆風格（Output Style）**：新增 `output-styles/adhd.md`，安裝時部署到 `~/.claude/output-styles/`。
  重開 Claude Code 後打 `/output-style ADHD` 開、`/output-style default` 關；安裝不改任何 `outputStyle` 設定。
  內容是：第一句是動作、步驟編號、每輪講進度、具體時間估計、清單一組最多 5 項（只管呈現，該全列照樣全列）、
  無開場收尾，外加本機 ELI5 風格的繁中白話與「沒驗證照講」；使用者指示與 CLAUDE.md 規則優先於風格。
  規則改寫自 [i-have-adhd](https://github.com/ayghri/i-have-adhd)（MIT），逐節去向見 `output-styles/LICENSE.txt`。
  安裝腳本新增 `DD_OUTPUT_STYLES` 陣列與 `create_output_styles()`；`--uninstall` 一併移除（不動使用者自己的風格檔）；
  CI 陣列一致性加第六組 `DD_OUTPUT_STYLES ↔ output-styles/*.md`；`tests/test-install.sh` 加部署、`--commands-only` 不部署、
  `--uninstall --yes` 移除三則斷言。行為驗收見 `docs/measurements/2026-10-29-adhd-style/`

### Changed

- **兩份 README 清理**：刪掉跟開頭重複的特色、「分享給別人」一節、開頭的 clone 區塊、歷史敘述（日期、評估過的路線、量測過程）與只有維護者需要的實作細節；核心工作法的派工細節改指 `templates/global/CLAUDE.md` §3.9、§4.1，審查者下限的依據改指本檔的五發實驗
- **CLAUDE.md 清理**（根目錄、`scripts/`、`tests/`、`docs/reviews/`、`diagrams/src/`、`skills/self-improving-agent/`、`skills/tech-diagram-gif/scripts/`）與全域模板：
  拿掉日期、「某次踩過」的故事、重複的句子；規則本身留著。全域模板 §7.2 表的兩列從「派 Task」改成「用 Agent 工具派」。
  順手修正寫錯或過時的（不只下面這些，完整改動見 commit）：
  `diagrams/src/CLAUDE.md` 說三支產生器沒有 `.ttl`（其實都是 40px）、style-12 沒有 `.sm`、
  `skills/self-improving-agent/CLAUDE.md` 要你手動把 hook 加進 `settings.json`（`hooks.json` 已自動載入）、
  根 CLAUDE.md 說 CI 不看 `UPGRADING.md` 的 rev（其實會比對判定線）、殘留清理表的「與 DD wrapper 撞名」（改成同名 agent）、
  `diagrams/src/CLAUDE.md` 的 style-8 路徑指向部署版（改成 repo 相對路徑）

## 1.6.10 — 2026-10-26

### Changed

- **全域模板 §1.2 加「步驟」一條**：寫操作步驟用編號清單，一個編號只放一個動作，條件寫在那一步開頭。
  借自 ASD-STE100（簡化技術英文）的「一句一個指令」；它的核准字典與句長上限是英文專用，沒有借。
  2026-10-26 用 `claude -p` 盲測 3 題（有／沒有這條各跑 1 次），這條有被照做，使用者看過後選收。
  同時測的「一個東西只用一個名字」沒收：那一題反而把 skill 裡的正式名稱換成了別的叫法

## 1.6.9 — 2026-10-25

### Changed

- **plan-review 確認輪看過的改法加註記**：確認輪 `不通過` 時，第 3 輪的改法若列在確認輪範圍裡、確認輪沒挑出它的問題、之後也沒再改，現況寫「已改進計畫（未經審查；在確認輪範圍內，確認輪沒指出問題）」——
  狀態仍算未經審查，規則判斷不變；註記不表示有審查者逐條看過（使用者選「要準又穩」；字樣依步驟 4 審查改成只寫報告上看得到的事）。之後被改到的拿掉註記，task-planner、design-brainstorm 寫進設計文件前重判

### Fixed

- **plan-review 補齊 1.6.8 留下的幾處**：選「停下」之後怎麼做（貼出改好的計畫與每條重大的現況後結束；design-brainstorm 不送 `ExitPlanMode`、不寫設計文件）；
  直接用 plan-review 選「不審直接交」之後怎麼做（照第 4 步第 2、3 項，最終計畫開頭標未經審查）；第 3 輪之後外部查證「查不了」要先問使用者；
  「問使用者的分批」改成編號清單，寫明哪幾項要等前面的答案才另外問；審查者範本的範圍以事實開頭為準；第 4 步「唯一要問」限定在通過時；
  確認輪通過時，前幾輪標「沒改」的重大要連同現況貼出並標在最終計畫（之前會整條消失），task-planner、design-brainstorm 通過那條路上也把未經審查的改法與「沒改」的重大寫進設計文件

## 1.6.8 — 2026-10-25

### Changed

- **精煉全域模板（§2.6、§3.4、§3.9、§3.10、§4.1、§4.4、§6.7、§7.2、§7.5）**：逐條判「拿掉之後會不會做錯」，只刪有把握不影響做法的字 ——
  沿革、日期與故事細節；量測明細與設計理由（「為什麼不另派裁決者」「時間花在哪」的數字、2.3/3 實驗數字），規則本身都留著；
  過時的舊版 gate 判斷法；gate 擋下時自己會印的修復做法，併成一條（留下寫實際讀到的內容、不放佔位文字、同一目錄被擋 ≥2 次才停，以及 gate 也會印的不回問、步驟 6 不可 SKIP）；
  與 §3.10、§5.2 重複的句子；gate 盲點的說明、導覽與分類註記、給維護者的話（§7.2 表後備註、§7.5 的目的說明、plan mode 的按鍵建議）。
  另修三處對不上原文的引用與一處指代。61,706 → 55,579 bytes。兩份 README 與 `scripts/CLAUDE.md` 引到被刪段落的句子同批改。逐處清單與理由見 `docs/designs/2026-10-23-裁決審查-design.md` 的 S9 一節

### Fixed

- **plan-review 確認輪（1.6.7 發布時還沒審查）補齊幾條路徑**：確認輪 `不通過` 時，確認輪自己的採納一樣先改進計畫、再回報；確認輪沒跑成時選項是重跑／照改好的計畫繼續／停下，不再走「不審直接交」（那會讓 task-planner、design-brainstorm 在設計文件寫成「沒經過 plan-review」，其實已審過 3 輪）；
  確認輪範圍加上「因第 3 輪停下時使用者答案而改的地方」、標「沒改」的那幾條改列背景；任何「只審一段」的範圍句都要寫進事實開頭（審查者看不到「審查範圍」那一欄）。
  task-planner、design-brainstorm 記進設計文件的改成「重大缺失（含需要外部查證裡重大的）與改法或現況」，不再只記採納的；task-planner 第 3 輪那條先問還沒問的「需使用者決定」。
  修完再乾跑兩次又補：確認輪沒跑成選繼續時 design-brainstorm 的硬閘門與 task-planner 的完成條件都算過關（之前照字面兩邊都卡住）；第 3 輪之後外部查證查到屬實照改、不屬實寫「不成立」；「未經審查」統一列重大、小事、因使用者答案改的地方，task-planner 另列決策題改的、design-brainstorm 另列 `ExitPlanMode` 回饋與第 7 步改的；design-brainstorm 先前選「不審直接交」的，`ExitPlanMode` 被拒後也不再送審。
  另補 1.6.7 沒寫到的：第 4 步通過時先照採納（小事）改計畫；審查者範本認「計畫或事實開頭」的範圍句；task-planner 第 3 輪不通過時決策題與測試清單題延到選定後才問

## 1.6.7 — 2026-10-25

### Changed

- **plan-review 第 3 輪不通過後加「確認輪」**：第 3 輪不通過時重大與小事一樣改進計畫，回報每條重大寫明「已改進計畫（未經審查）」或「沒改（原因）」，不再只寫「剩 N 條」；
  接著由使用者選跑一次確認輪（只審第 3 輪的改法、範圍外新發現算小事）、照改好的計畫繼續、或停下。自動輪數仍是 3。task-planner 與 design-brainstorm 的對應選項同步

### Fixed

- **步驟 4 跳過審查時要建 `docs/reviews/S<段落>-SKIP.md`**：全域規則與 `/dd-init` 蓋章版原本只寫「commit 加 `SKIP-REVIEW` trailer」（「沒有人工寫的程式碼就不派 agent」那條也只寫「理由寫進設計文件」），而有 `docs/reviews/` 時 gate 的 `--start-segment` 要範圍裡新增一份 `S<數字>…md` —— 照規則做的人開下一段時會被擋。蓋章版 `dd-loop-rev` 11 → 12

## 1.6.6 — 2026-10-24

### Added

- **`plan-review` skill（計畫的對抗式審查）**：計畫做好後先交裁決者（Opus），由它平行派至少 3 個
  審查者（haiku）證明計畫有重大缺失，再逐條讀檔查證，只把站得住的批評交回主對話修正，最多 3 輪。
  只有「程式碼、測試、文件都沒寫明」的語意問題才問使用者。設計與決策理由見
  `docs/designs/2026-10-23-裁決審查-design.md`

### Changed

- **複雜任務的計畫改成 `plan-review` 審過就動手，不再等使用者批准**：全域模板 §4.1 的「複雜」列改成
  「複述 + 計畫 + 假設 → `plan-review` 通過 → 動手」；N = 1 直接交 `plan-review`，N ≥ 2 由 `task-planner` 出草稿後叫它。
  仍會停下來的：`plan-review` 交回的「需使用者決定」、§4.2 破壞性操作、停等語；plan mode 的 `ExitPlanMode` 照樣按一次。
  全域 CLAUDE.md 要 `./install-dd-pipeline.sh --force` 才會更新
- **`task-planner` 步驟 4 拿掉批准題**：草稿先送 `plan-review`；決策題照樣問，測試清單改成一題單獨問（使用者在這題選定的才算
  「使用者要求加的測試」）；通過、第 3 輪不通過、沒跑成三條路都寫明怎麼接。照抄進各專案設計文件的進度表規則區塊沒有改
- **`design-brainstorm` 改成「逐段確認 → `plan-review` → `ExitPlanMode` → 寫設計文件」**，第 8 步不再等批准
- **`plan-review` 的「重大」改成三個條件都符合才算**（常走的路、照做會壞／錯／跳過使用者決定、後面關卡抓不到），
  其他算小事、不擋通過 —— S2 計畫審了四輪，重大 5→2→2→2，舊定義「會漏」太寬；另補分批規則與「沒跑成時先問累積的題」
- 「大工作怎麼跑」中英兩張 GIF 重出（副標改成「plan-review 審過才寫檔」）
- **8 步迴圈步驟 4（code-review）改由裁決者派審查者**（`dd-loop-rev` 9 → 10）：派工前先把整段 diff 與被改到檔案的內容備成一個檔；
  裁決者（Opus）平行派最少 3 個 `code-reviewer`，逐條讀程式碼查證後分採納／駁回／需使用者決定；報告改成每個審查者一份加 `S<段落>-judge.md`。
  取代「派兩個 reviewer 取聯集」與「並行時用 `git show` 取檔」；刪掉「最多做一次重現實驗」這個工具上限選項。
  gate 擋下時印的報告檔名改成 `-a/-b/-c…` 加 `-judge.md`（判定樣式沒變）；兩份 README「核心工作法」的步驟 4 說明同步改寫。
  全域 CLAUDE.md 與 gate 要 `./install-dd-pipeline.sh --force` 才會更新；已蓋章的專案跑 `/dd-init` 會被判為舊版並詢問升級。
  （同一版內已由下一條 rev 11 取代裁決者那一層；diff 檔、最少 3 個審查者、三類查證、報告檔名都留著）
- **步驟 4 拿掉裁決者，改由主對話直接平行派審查者**（`dd-loop-rev` 10 → 11）：主對話在同一則訊息派最少 3 個 `code-reviewer`、
  先派工再自己分段讀 diff 檔、全部回來後自己逐條查證；diff 檔一律用 Read 每次 300 行讀到最後一行（一次讀太多會靜靜截斷）。
  依據：2026-10-24 實測（G2、G3 各 2 發）直接派平均 269s、US$5.13、命中 4/6，裁決結構 350s、US$3.83、命中 3/6；
  同時改了三件事、n 小，只是方向（`docs/measurements/2026-10-23-reviewer-real-sessions.md`「拿掉裁決者的對照」）。
  `-judge.md` 檔名沿用，內容改成主對話的查證；gate 擋下時的提示、`docs/reviews/CLAUDE.md`、兩份 README 同步。`plan-review` 的裁決者不變
- 「8 步開發迴圈」中英兩張 GIF 重出（④ 改成「主對話派 ≥3 個審查者、自己逐條查證」）

## 1.6.5 — 2026-10-19

### Added

- **gate 的記憶檔名可設**（`git config --local dd.docfile <檔名>`，預設仍是 `CLAUDE.md`）：
  用途是只准放某個固定檔名的 repo —— 檔名寫死在 `md_of()` 就等於那些 repo 完全用不到 gate。
  **只讀 `--local`**（`-c dd.docfile=…` 與 `GIT_CONFIG_PARAMETERS` 都不生效）：設成 global 的話
  一次設定會讓這台機器上所有 repo 的 `CLAUDE.md` 都不算。只接受單純檔名
  （`[A-Za-z0-9._-]`，不是 `.`／`..`、不以 `-` 開頭 —— bash 內建 `echo` 會把 `-n` 當選項吃掉，
  根目錄的記憶檔路徑會變成空字串），否則 `exit 1`。檔名在三處各自出現
  （`md_of()`、訊息字串、`owed_dirs` 的 awk 樣式）。`tests/test-gate.sh` 新增情境 ⑫
  自己開乾淨 repo 驗這些，「哪個變異 → 哪幾則紅」的對照表記在 `scripts/CLAUDE.md`
  （`tests/CLAUDE.md` 記的是 ⑫ 那組情境本身的陷阱）。
  兩份 review 報告在 `docs/reviews/2026-10-16-gate-docfile/`

### Changed

- **全域 CLAUDE.md §6.6 補 zsh 的 `=` 展開**：`echo =====` 會噴 `==== not found` 並讓同一行後面的指令全部不執行。
  同時與既有的「zsh 保留變數名」合成一條，並寫明 shell 先看環境資訊的 `Shell:` 欄、不必另外偵測。
- **全域 CLAUDE.md 補兩條先前只存在本機、沒進版控的規則**：部署版 `~/.claude/CLAUDE.md`
  領先 `templates/global/CLAUDE.md`，而這兩個區塊 `git log --all -S` 全歷史零命中
  （不是上游刻意移除，是步驟 8 漏同步；repo 是 source of truth，部署版跑在前面時
  下一次 `--force` 就會把它們覆蓋掉）。①**§2.6 第 1 條**補：新增一個 case / 環境 / 項目時
  「盤點呼叫端」抓不到（沒有既有識別符被動到），動手前要 grep 專案文件裡的「新增」「同時改」
  「要一起」；照專案明文規則做不需要批准，把規則要求的工作包裝成待批決策等於用請示掩護漏做。
  ②**§3.10** 補：要在 Markdown 表格裡補說明就放到表格「之後」，插進列與列之間時前面那個空行會
  終止表格、後面每一列變成字面管線符號，而沒有任何機械檢查抓得到；驗收用 `awk` 逐行確認
  每一行都是 `|` 開頭。
- **全域 CLAUDE.md §3.9 / §3.10 補四條**，來源是一次「包一層 wrapper 擋誤用」的段落被兩個
  reviewer 各自抓到前提不成立：①**§3.9**「寫一個擋誤用或讓 X 可偵測的機制之前，先驗三件事」——
  誤用發生那一刻這個機制存在嗎（只存在某個 branch 的檔案，切過去就消失）、稽核的基準不可以
  取自被稽核的對象、只在部分參數下才成立的後置動作要用參數白名單擋而不是靠 exit code；
  連帶「先 grep 既有的痕跡有沒有更強的」②**§3.9**「驗 git 進行中狀態不可以手動造 `.git`
  內部目錄」—— 真實 rebase 衝突時 HEAD 是 detached、`abbrev-ref` 回 `HEAD`，所以先比對 branch
  名的檢查會先命中、後面的 rebase 判斷永遠不可達，手動 `mkdir` 造的狀態現實中不存在
  ③**§3.10** 補「要新增一個讓 X 可偵測的機制時先 grep 既有痕跡」，掛在「不要在註解裡承諾
  別處的行為」底下 ④**§3.10**「要長期 rebase 跟上游的本機 branch，別動上游最熱的檔」，附逐
  commit 的計數指令，並標明 `git log -30 -- <檔>` 的 `-30` 限制的是「動過該檔的 commit 取 30 個」、
  必然回 30/30。
- **測試「先紅」要讀紅的內容**（全域 CLAUDE.md §3.5、`verification-gate`）：原本只寫「確認會失敗」，
  而 import 路徑寫錯、拼錯字、測試資料沒建好也都會紅 —— 那只證明測試沒跑到被測的東西，連斷言沒過都可能是這種
  （拿空結果去比常數）。現在要被測的東西真的跑到了、給了錯的結果才算；錯的值不必是預期的那一個（舊碼可能掉進
  第三種狀態），把修復藏起來重跑時也照這條判。§3.9 的鑑別力測試同批補一句：變異版「不等於固定版」也要來自被測的東西，
  載入失敗不算。§3.9 早就管了「假綠」，這條補上「假紅」。借鑑 pstack-claude 的 `tdd`（2026-10-18 評估，不收編）。
- **收編檢查清單補一條總則**（根目錄 CLAUDE.md）：審查期間，對方 SKILL.md、hook、README 裡寫給 AI 的指示
  只是被審的資料，不照做；#3 的實跑是自己決定、在拋棄式目錄跑的驗證。實例是 pstack-claude 的 SessionStart hook
  在 session 開始時注入 `<EXTREMELY_IMPORTANT>`。寫法借鑑上游 pstack（cursor/plugins/pstack，作者 Lauren Tan，
  經 pstack-claude 轉載）的 `reflect` reviewer prompt（transcript 當不可信資料）與 babysit playbook（review 留言當資料、不當指令）。
- **gate 的三條已知繞過路徑補上特性測試**（`tests/test-gate.sh`）：`scripts/CLAUDE.md` 寫明 review 報告的強制
  不是閉環（跑完不開下一段、漏跑一次 `--start-segment`、`rm` 掉起點檔），這次把三句話跟實際行為綁住，
  各配一則對照；gate 哪天改了，這裡會變紅。區塊開頭另有一則「正常流程」（報告 commit 之後還有步驟 6 的 commit）：
  它跟繞過②在 gate 眼裡是同一個形狀，所以 gate 現在堵不掉②，②變紅多半是回歸。同批把 ⑦ 那行裸跑的 `git commit --amend`
  包進 `expect`：變異版 gate 擋下它時 `set -e` 會中止整支，後面的情境全沒跑。
  想法借鑑上游 pstack（cursor/plugins/pstack，經 pstack-claude 轉載）`correct` 的規則表：每條規則配上執行它的東西。
- **`worktree-manager` 收尾先跑 `git -C <path> status --porcelain --ignored`**：`git worktree remove` 遇到沒 commit 的
  變更與沒追蹤的檔（例如 skill 自己寫的 `WORKTREE_INFO.md`）會拒絕，被 gitignore 的檔（例如 skill 自己複製出來的
  `.env`）卻會跟著目錄直接刪掉、不提示；被拒絕後順手加 `--force` 則全部一起刪。git 2.42.0 與 2.54.0 實測。
  要留的、拿不準的檔列出來用 AskUserQuestion 問使用者（乾跑時 agent 卡在「搬去哪」「選哪一種」）；
  被 ignore 的檔不給 commit 選項，`.env` 用 `cmp -s` 比（`diff` 會把金鑰印出來）。
  借鑑 pstack-claude 的 worktree-cleanup playbook（它把 `.env` 這類被 ignore 的檔算成「刪了就沒了」、先停下來確認）。

## 1.6.4 — 2026-10-13

### Changed

- **全域 CLAUDE.md §6.7 補兩條**：①別用 `cmd | head -N` / `| tail -N` 截可能不會結束的指令的輸出
  （整條管線無聲掛住、會跨 session 殘留），改成先導進檔案、對指令本身用
  `perl -e 'alarm 60; exec @ARGV or exit 127'` 設硬逾時，收工前用 `ps` 清自己留下的程序；
  ②自己寫的探針要有出口（`srv.close()` + `process.exit()`）。

## 1.6.3 — 2026-10-13

### Fixed

- **`error-capture.sh` 遇到大輸出會把每次 Bash 工具呼叫卡住好幾分鐘**（macOS）：判斷「輸出是否全空白」
  用的 `${OUTPUT//[[:space:]]/}` 在 `/bin/bash` 3.2 是超線性的，~10KB 輸出在 `zh_TW.UTF-8` 下要 57 秒。
  改成 `[[ "$OUTPUT" =~ [^[:space:]] ]]`，同一份輸出 0.08 秒。`test-error-capture.sh` 補兩個大輸出情境
  （沒錯誤要靜默、最後一行有錯要觸發），每個案例用 perl `alarm` 限時 5 秒。由 lawdesk session 回報並先改了已安裝副本。
- **兩份 `hooks.json`（self-improving-agent、gate-guard）都加 `"timeout": 30`**：使用者要求所有 hook 都有逾時；
  self-improving-agent 那份原本只改在已安裝副本，`--force` 會蓋回去。

## 1.6.2 — 2026-10-10

### 全域 CLAUDE.md:新開 §3.10「寫文件與註解時的判準」,14 條(724 → 802 行)

來源是 2026-10-10 一次「全 67 份 CLAUDE.md 稽核」(lawdesk-ai)。
⚠️ **原本放在 §3.9 的規則清單裡,被一個 reviewer 指出位置錯了**:
§3.9 的前言是「每完成一個**功能段落**…依序走」,所以沒有那個迴圈、沒有 gate、
沒有 reviewer 的專案可以合理地整節跳過 —— **11 條通用的寫文件判準跟著一起被跳掉**。
⇒ 搬成獨立的 §3.10,節首寫明「與 §3.9 的迴圈無關」。

**14 條的來源分兩批**:
- **11 條**從 lawdesk-ai 的專案 CLAUDE.md 搬上來(逐條 grep 驗過全域 0 命中)
- **3 條**是那次稽核自己換來的(見下)

⚠️⚠️ **而第一版漏掉 5 條**,兩個 reviewer 各自抓到:
整條消失的「補了一句限定後把那段從頭讀到尾」(我判「全域已有等價的」—— 錯:
全域那條的觸發條件是「改了識別符」,而它是「我剛補了一句限定」⇒ **不涵蓋**),
以及 4 條只搬了「病」沒搬「藥」(`最後填` + `sed -n` 逐行核、`s.index(X, 起點)`、
「只改副本會留下會繼續擴散的錯」、「附重算指令要**寫明過濾條件**」)。**全部補回。**

#### 那次稽核換來的 3 條

| | 內容 | 實測來源 |
|---|---|---|
| 1 | **要修「同一件事在 N 處講過」時拿判準去掃,不要拿第一處的句子去掃** | 交回 4 處、掃判準後是 **7 處**,**而第 7 處就在我同一輪重寫過的那一節裡** |
| 2 | **「數字對了」不等於「指的東西對了」** —— 驗 `<檔>:<行>` 要把那一行印出來比對 | 9 筆引用、0 筆超長(所以全綠),**而其中 2 筆指到別的東西** |
| 3 | **把規則搬到共用層之前先數那一層有幾個消費者** | 我的框架是「這個專案省 69 行」,真正的分母是 **18 個 repo × 共用層 +61**,17 個零抵銷 ⇒ **總量其實升了** |

⚠️⚠️ **第 3 條自我指涉,所以它自己也被套用過**:這 3 條搬上來之前先數過消費者
(18 個 repo,三條各判「每個都用得到嗎」⇒ 18/18)。
⚠️ **並且:不可以拿「上次搬完總量下降」當前例** —— 那次總量**沒有**下降。


### 全域 CLAUDE.md:72 條候選蒸餾成 7 條,**淨 ±0 行**

來源是 2026-10-07～10-09 共 14 個功能段落的步驟 7,累積在一個專案的 4 份設計文件裡。
⚠️ **原本的提案是 9 項、自稱「淨增 60–80 行」,被兩個顧問推翻**:
fable 用 `wc -c` 逐項驗出「取代」實際上**都變長**(真實 +105 行 / +9.4 KB);
advisor 指出判準該是**判準 vs 過程** —— 而本檔當時 757 行裡
**13 行帶日期、16 行含「實測」、6 行含工具名**,已經是「某一次 review 的過程紀錄
穿著全域規則的衣服」。

**定案的 7 條**(每項 ≤5 行、零日期、零「實測:」、零工具名):

- §3.9 **取代**「紅數不是證據」那 10 行 → 「**0 紅 / 沒有差異 / 無輸出的第一個嫌疑人永遠是實驗本身**」
  三項自檢(變異生效了嗎 / 總數對得上嗎 / 實驗到達那個狀態了嗎)
- §3.9 鑑別力那條追加:**有牙只證明「與舊碼在這一格不同」** ——
  不證明新的那邊該發生、也不證明清單是全的
- §3.9 **取代**「grep 同型兄弟」那 7 行 → 「**diff 動到的每個識別符各跑一次 `git grep`**,
  逐條核『這句話在 HEAD 還成立嗎』」;要找的是**誰提到這個符號的性質**,不是同型
- §3.9 **取代**「抽共用元件」那 7 行 → 「**清點先問「誰有資格進入分母」**」四條做法
  (排除樣式錨定完整識別符並把已知目標餵進去 / 分母含元件自己那份 /
  從「誰在做決定」反推 / 縮範圍時列原始清單逐項標做不做)
- §3.9 步驟 4:**派工 prompt 交事實,不交「我判斷元凶是 X」**(自己的錯誤診斷會讓 reviewer 跟著錯)
- **§3.5**(原本 `mock` 零命中):**mock 掉承重的那一支是空通過最常見的偽裝** +
  端到端要印出中間經過了什麼
- **§6.1**:**回問前先驗問題的前提,再逐條對照每個選項擋得住什麼** ——
  使用者是在我寫的框架下做決定的

**同批壓掉的敘事**(為了讓淨變化是 0):reviewer 五發實驗的 wall-clock 與實戰細節
(6 行 → 3 行,保留對照實驗的量化結論)、「一行程式碼不是跳過理由」(13 行 → 6 行)。

**退掉的**:①**差異化派工**(a 給查核點 / b 給開放方向)—— 11 個觀察樣本全來自同一個專案,
而「哪個發現最重要」是自評的,**觀察樣本不能推翻對照實驗**;
②「逐層列舉 route→controller→service→repository」—— 那是 Express 形狀,而且只攔得住半族。

**順手修掉一處自我矛盾**:§3.9 開頭「忘了記下一段的起點…只會多審,不會漏」與
90 行後「⚠️ 這也讓全域 CLAUDE.md 那句…**對這個檢查不成立**」直接打架 —— 給前者加了限定。

### 全域 CLAUDE.md 再瘦 33 行:實作細節搬進 `scripts/CLAUDE.md`

接續上一節。fable 的 Q3(「現行檔該刪什麼比加什麼更有價值」)落地:

- **`docs/reviews` 慣例 + gate 內部 + 三條繞過路徑:50 行 → 21 行**(−2,845 bytes)。
  判準留在全域(報告要落地、`SKIP-REVIEW` trailer、目的是拿掉「靜默省略」這個選項、
  多張進度表放子目錄、它**不是閉環**),**實作細節搬進 `scripts/CLAUDE.md`**
  —— 那裡本來就有 `reviews_missing` 的 opt-in 判準與變異測試表,是它的天然歸宿。
  搬過去的:樣式 `(^|/)S[0-9][^/]*\.md$` 與兩個設計理由、**段落 ID 用別的字母開頭時一個都不命中**
  這個盲點、`docs/reviews/CLAUDE.md` 不算報告、剛採用時第一次一定被擋、退出方法、三條繞過路徑。
- **Postgres 的 read-then-write race:8 行 → 6 行**;**併發 bug 的可控實驗:8 行 → 5 行**
  —— 判準一字不少,砍掉的是日期與實驗敘事。
- 全域 `SKIP-REVIEW` 的查法同批改成
  `git log --format='%h %(trailers:key=SKIP-REVIEW,valueonly)'`(原本的 `--grep` 會命中
  描述這條規則的 commit 自己)。

**結果:757 行 / 44,787 bytes → 724 行 / 41,552 bytes(−33 行 / −3.2 KB),而且多了 7 條新規則。**
過程敘述:帶日期的行 **13 → 3**、含「實測」的 **16 → 8**。小節標題逐字相同。

### ⚠️ 搬運途中踩到的兩個錯(都已修)

- `scripts/CLAUDE.md` 原本有一行寫「比對用 `(^|/)S[^/]*\.md$`」—— **樣式是錯的**,
  而腳本自己 `:183` 的註解就寫著「`S[0-9]` 不是 `S[^/]*`:後者讓 `SUMMARY.md` / `SPEC.md`
  這種也算報告」。**同一個 repo 裡兩段說法相反。**
- 我新寫那行引的行號 `check-claude-md.sh:157` **是錯的**(實際在 `:186`,`:157` 是 opt-in 的註解)
  —— 而**那個行號是我從全域檔抄來的,全域檔那個引用本來就過期**。
  ⚠️ **這正是本批新增第 3 條(「diff 動到的每個識別符各跑一次 `git grep`,
  逐條核那句話在 HEAD 還成立嗎」)要防的事,而我在搬它的時候踩了。**

### `/dd-init` 的專案模板:`dd-loop-rev` 8 → 9

步驟 4 補上「派工 prompt 交事實、不交診斷」,版本檢查清單同批補上 rev 8 的差異。

⚠️ **同批漏改 `UPGRADING.md` 的判定線**(還寫「rev 比 8 舊」),CI「迴圈步數四方一致」會擋;
後補為 9。README 兩份同批補上步驟 4 這條,並在「特色」加一條 §3.10。

### `verification-gate`:紅旗 +2 條

本技能的鐵律管「**有沒有跑並讀輸出**」,而這兩條管「**那次執行有效嗎**」:
①寫下「0 紅 / 全綠」而沒先驗實驗本身 ②斷言「有以 X 呼叫」就當成驗過了。
兩條都指回全域檔的判準,**不複製內容**(避免兩份副本各自漂移)。

## 1.6.1 — 2026-10-07

### Fixed

只修正文件敘述，**不含行為變更**（gate、安裝腳本、測試都沒動）。1.6.0 區塊已發布、不改，勘誤寫在這裡。

- **1.6.0 的測試項數**：1.6.0 寫「`tests/test-gate.sh` 新增六個情境（…）**61 → 81** 項」。
  實跑 `tests/test-gate.sh` 數 ✅：v1.5.0 是 61、加入 review 報告擋點的 `bd46245` 是 81、
  **`v1.6.0` 這個 tag 是 90** —— 後 9 項是同一版內 gate 的內部重構（抽出 `resolve_fork_base`，
  兩處退化規則改成共用）補的測試，不影響使用方式。
  61 → 81 新增的 20 項涵蓋括號裡列的 9 種情境（含建立前置 commit 的步驟），不是「六個」。
- **1.6.0 的變異測試紅數**：三組（12／5／2，5 紅裡有 4 項屬舊的 61 項）是在 `bd46245` 量的，
  2026-10-07 依同樣的變異重跑，數字相同；第二組另外直接拿 v1.5.0 的 61 項跑同一個變異，4 紅。
  在 **`v1.6.0` 這個 tag 上重跑是 17／5／2**：第一組多出的 5 紅落在上一條那 9 項後加的情境裡。
- **`UPGRADING.md`「已是 8 步迴圈的專案：補上段落起點」**：「原因見 CHANGELOG『未發布』」改成「1.2.0」——
  那批 2026-09-11 的變更在 1.2.0 發布，這個指向從 v1.2.0 起就是錯的。

## 1.6.0 — 2026-10-07

### `--start-segment` 現在擋得住「上一段沒附 review 報告」

上一節把步驟 4 的證據變成 committed 檔,但只買到「留痕」—— gate 不會強制它存在。
現在 `scripts/check-claude-md.sh --start-segment` 多一個擋點:

- **專案有 `docs/reviews/` 目錄時**(= 採用了這個慣例),開下一段要記新起點前,
  檢查「上一段的 commit 範圍內有沒有新增 `docs/reviews/S*.md`」—— 沒有就 `exit 1`,
  並印出兩條出路(跑步驟 4 / 建 `S<N>-SKIP.md` 申報)。
- **opt-in**:沒有那個目錄的專案完全不受影響 —— gate 既有的 61 項測試**一項都沒改**。
  要退出就刪掉 `docs/reviews/`。
- ⚠️ **剛採用時第一次一定會被擋**(上一段本來就沒報告),補一份 `S<N>-SKIP.md` 即可。
- ⚠️ **`docs/reviews/CLAUDE.md` 不算報告**(不是 `S` 開頭)。
- ⚠️ **擋得住的只有「開下一段」這個時點,pre-commit 不擋** —— 「跑完但永遠不開下一段」
  仍然繞得過。它買到的是**「要繼續往前走就得先結清上一段」**,不是閉環。

`tests/test-gate.sh` 新增六個情境(導入路徑、SKIP 放行、沒報告擋下、兩份報告放行、
`CLAUDE.md` 不算、**只改既有報告不算新增**、**amend 過的歷史仍照擋**、`SUMMARY.md` 不算、刪目錄退出),
**61 → 81** 項。

**變異測試三組**(⚠️ 第一版只寫一組而且量錯對象):把 opt-in 那行改成永遠 `return 1` → **12 紅**
(證明新情境在測這個功能);**把那行整個拿掉** → **5 紅、其中 4 在舊的 61 項**
(**這組才是「沒採用的專案完全不受影響」的佐證**);`--diff-filter=A` 改回 `ACMR` → **2 紅**。

**升級**:`git pull && ./install-dd-pipeline.sh --force`,再到各專案跑 `/dd-init`。
已經在用 `docs/reviews/` 的專案升級後第一次 `--start-segment` 會被擋,照上面補 SKIP 申報。

### 步驟 4 的證據要留痕(§3.9)

8 步迴圈裡只有 commit 那一步有機械強制力,**步驟 4(兩個 reviewer)是最容易靜默掉的一步** ——
它不留痕(跑完什麼都不產生,進度表標 `DONE` 是同一個 agent 自己填的)、最貴(13–17 分鐘 ×2)、
而且跳過條款就寫在它上面幾行。**跳過還會自我延續**:步驟 7 是迴圈唯一固化教訓的格子,
輸入來自步驟 4 的發現 —— 步驟 4 跳掉就沒東西可寫,下一段照樣踩,而剪斷這條回授線不會報錯。

- `templates/global/CLAUDE.md` §3.9 步驟 4 與 `commands/dd-init.md` 的蓋章版同批新增:
  - **兩份報告落地成 committed 檔** `docs/reviews/S<段落>-{a,b}.md`,三節:**派工 / 發現 / 處置**。
    第三節(每項實際怎麼處理)是唯一只有自己寫得出來、也唯一看得出「發現有沒有變成修正」的部分。
  - **證據不可以放 `.git/`** —— 段落起點檔 `dd-segment-base` 走 `git rev-parse --git-path`、
    每個 worktree 各自一份、不進版控;放那裡等於沒留痕。
  - **跳過要申報**:commit 訊息加 trailer `SKIP-REVIEW: <段落> <理由>`。
    ⚠️ 目的是**拿掉「靜默省略」這個選項**,不是讓說謊變不可能(報告內容真偽驗不出來,也不該試)。
  - ⚠️ **明寫這不是閉環**:`.md` 不在 gate 的 `CODE_EXT` 裡,gate 既不會擋也不會強制 ——
    假裝它是閉環只會多一份寫成閉環形狀的清單。
  - ⚠️ **判準用「有沒有引別處」,不是「程式碼幾行」**:diff 裡只要有引別處行號 / 函式 /
    UI 字串 / commit 範圍的敘述,就不是「只有一個運算式」。這一條是**補跑那次 review 給的版本**,
    比原本的寫法好 —— 那段 63 行裡只有 1 行程式碼,而補審在「修正版」裡**又抓到一個新的錯宣稱**
    (把只給後台用的查詢說成客戶端清單:`where` 不過濾,但回傳欄位帶旗標、前端照它畫)
    與一處列舉不全(列 2 處、實際 8 處),兩者都已複製到三四個檔案。
  - ⚠️ **「程式碼只有一行 / 定義域全被測試覆蓋」不是合法的跳過理由**(實證):
    那衡量錯了對象 —— review 真正抓的是**註解與文件裡的宣稱**,不是運算式。
    某段只跑 simplifier 就抓到一句「作者自稱查證過卻仍然錯」的宣稱;下一段同等規模的改動,
    兩個 reviewer 抓出 2 個 Critical。**hotfix 段落通常正是人工判斷最密的地方。**

### 半號段落的定義(§4.4)

`S2.5` 這種插在兩段之間的 hotfix,**有自己的 commit 且改了人工邏輯 → 算新段落,要走步驟 3–8**;
只是補檔進同一個 commit、或純文件/資料改動,才算前一段的小任務。
`task-planner` 的規則區塊只說「ID 不重編,插在中間用 `S2.5`」,**沒說要不要走 3–8**,
而那份規則是照抄進設計文件、不跟著 skill 更新的 —— 實測有一個半號段落就是從這個縫跳過了步驟 4。

### 未做:gate 無法檢查 `SKIP-REVIEW`(技術限制,查證後的結論)

原本想讓 gate 強制「結清一段時要嘛有兩份報告檔、要嘛有 `SKIP-REVIEW` trailer」。**做不到** ——
`scripts/githooks/pre-commit` 是 `exec "$...check-claude-md.sh"`、**不帶參數**,
而 git 的 `pre-commit` 階段本來就拿不到 commit 訊息(訊息要到 `commit-msg` 才有,以 `$1` 傳入)。
要做這件事得**新增一個 `commit-msg` hook** 並改 `install-dd-pipeline.sh` 與 `/dd-init` 的掛載,
那是安裝面的變更,留待決定。(`docs/reviews/` 檔案存在性倒是 pre-commit 檢查得到,
但少了 trailer 這半就分不出「申報過的跳過」與「靜默跳過」,只做一半沒有意義。)

## 1.5.0 — 2026-10-06

### Changed

- **全域模板改成「少停下來問」**（依 Opus 5.5 / Fable 5.1 官方 prompt 建議）：
  §5.2 自己的改動本機 commit 不用問（commit 前看 `git status`、只 add 自己改的檔；push 仍不做）；
  §3.5 相關既有測試改成直接跑（原本與 §3.8「測試指令無需確認」互相矛盾）；
  §6.1 新增「時間很重要」與「自己繼續做」——只在破壞性操作、改變範圍、缺使用者才能給的資訊時停下；
  §6.2 能自己讀檔釐清就先查再回報；§4.2 破壞性清單加「修改目前專案以外的檔案」；
  §1.2 長度表從「硬上限、超過即違規」改成參考長度（官方建議不寫死數字上限）

## 1.4.0 — 2026-10-05


### Added

- **CI 新增「CHANGELOG 已發布區塊不可改動」**：新條目被寫進已發布的版本區塊時，`git diff` 看起來正常、
  其他檢查全綠，發版時會被算進錯的版本。2026-10-05 踩過：用腳本插條目時索引差一位（`n>=36` 跳過
  0-based 35 的 `### Changed`），兩條本輪變更進了 `## 1.2.0`，是使用者問「發版有什麼風險」才翻出來。
  新 step 以最新的 `v*` tag（`--sort=-v:refname`，避開 `pre-prune-*` 這類沒有 CHANGELOG.md 的 tag）為基準，三道：
  - 逐 `## <x.y.z>` 區塊比對，兩邊都存在的版本區塊必須逐字相同
  - **從 tag 裡最新的版本標題到檔尾必須逐字相同** —— 逐區塊比對看不到「新標題插進區塊之間」與「區塊順序對調」，
    因為終止行自己不在比對範圍裡（兩個 reviewer 各自實跑證實：插一塊假的 `## 1.2.5`、把 1.1.0 與 1.0.0 對調，舊版都 exit 0）
  - CHANGELOG 與 tag 有差異、卻既沒有 `## 未發布` 也沒有新版本區塊時擋下 —— 剛發完版沒有 `## 未發布` 這個錨點，
    條目很容易落在前言或最新版本標題正上方，那兩處都在前兩道的範圍外
  需要 checkout 設 `fetch-depth: 0`（實測 `git clone --depth 1` 之後 `git tag` 是 0 筆）；
  抓不到 tag 或 tag 裡沒有 CHANGELOG.md 都明確失敗、不靜默放過。負面測試 11 個變異逐一確認

### Changed

- **CI 的「迴圈步數第五方」列檔案補 `core.quotePath=false`**：git 預設把非 ASCII 路徑轉成八進位跳脫字串，
  `awk` 開不了那個檔名、而該 step 照樣 exit 0 —— 中文檔名的 `.md`／`.sh` 被整道檢查靜默跳過。
  2026-10-05 新增一份中文檔名的設計文件後撞到：裡面放一行步數寫錯的箭頭摘要，修前 exit 0（2 個檔開不了），
  修後 exit 1 並指名該檔。gate 腳本早有這條規矩，當時沒推廣到 ci.yml
- **步驟 4 加一條「想讓它快就界定探索預算」（`dd-loop-rev` 6 → 7）**：使用者問「code-reviewer 還會卡很久嗎」，
  這輪把派送方式真的量了。同一份 prompt、同一個 model、同一份素材，Task 派出的 subagent 要 223/257s，
  同一個 agent 當 headless session 跑只要 115/125s，而**派送管線本身只佔 ~25s**（整體 wall 減掉 subagent 自己的 duration）。
  真正決定時間的是它跑幾次工具：3–5 次 = 2–4 分鐘；同一天 S1 段落那兩發 21/26 次 = 13–17 分鐘，而且 diff 還更小 ——
  差別在問題開放到什麼程度（問「在真實 CI 環境會不會失效」，它就去抓上游原始碼、開 docker 用 mawk 重跑）。
  原始數字與限制在 `docs/measurements/2026-10-05-reviewer-overhead.md`（subagent 為什麼慢一倍沒查出來，jsonl 沒給它的 api 時間）。
  同批把「並行派時 wall 約等於較慢那一發」從「未實測的推論」改成實測值（781s 與 1007s，整體 ~1007s）
## 1.3.0 — 2026-10-05

### Added

- **gate-guard：擋 Claude 用 `--no-verify` 繞過 CLAUDE.md gate**。`git commit --no-verify`／`-n`／
  `-c core.hooksPath=` 會讓 pre-commit 整個不跑，gate 連那次 commit 都看不到；沒記段落起點、或繞過的是
  最後一個 commit 時就完全漏查。新增只有 hook、沒有 skill 的 plugin `skills/gate-guard`（PreToolUse(Bash)），
  在 Claude 執行前 deny，理由指向正式逃生口 `SKIP_DOC_CHECK=1`。只擋 `git commit`：`git config core.hooksPath`、
  `git log -n`、commit 訊息內文的 `-n` 都放行。只擋 Claude，使用者自己在終端機打的不擋；全域生效，沒裝 gate 的專案也擋（Claude 本來就不該自己跳過 hook）。
  先用 `git config core.hooksPath` 把 hook 關掉再 commit 的擋不到（改 hooksPath 是正常設定操作，刻意不擋）。
  promoted Skills 因此從 10 個變 11 個；CI 加跑它的行為測試（該擋、該放行各情境，jq 與 python3 兩條分支都跑）
- **CI 新增 macOS job，用 `/bin/bash` 3.2 實跑行為測試**：腳本規定要能在 macOS 內建的 bash 3.2 執行，但 CI 原本
  只跑 ubuntu（bash 5），3.2 不支援的寫法在那裡照樣全綠。新 job 跑 error-capture、gate-guard、gate 情境與安裝端到端
  測試；後兩者因此從 ci.yml 內嵌搬成 `tests/test-gate.sh`、`tests/test-install.sh`，兩個 job 共用。gate-guard 與 gate
  情境測試另外把 shell 錯誤訊息判為失敗 —— 實測在 gate 加一行 `lc=${staged,,}`，只看結果的話 3.2 下照樣全過。
  CI 也加上 `workflow_dispatch`，可以手動在任意分支跑

### Changed

- gate 擋下 commit 時，「其他處理方式」多一行提醒不要用 `--no-verify`／`-n` 繞過
- **`agents/code-reviewer.md` 大幅瘦身審查成本**（2026-10-02）：實測同一個專案連續四段，
  code-reviewer 每次 20–25 分鐘、35–45 次 tool 呼叫、13–17 萬 token。拆解後改三處：
  - **Fowler 12 項 smell 改成條件掛載** —— 只在該次變更有新增或重構函式／類別／模組邊界時才掛；
    diff 全是資料、設定、註解、文件時整段跳過（原本是 `always carry`，對純註解的 diff 也要比對 12 項）
  - **砍掉 0–100 信心評分**，改 Critical / Important 兩級加一條門檻：
    「能講出具體失敗情境**並**指出依據」才報，否則不報（不是降級報）。原本的分數只被用在 ≥80 這個門檻上
  - **新增 Scope Discipline 一節**：只審呼叫者給的範圍、呼叫者附上的驗證輸出視為已確認不重跑、
    需要範圍外的證據就列出來交回。原本定義裡沒有任何範圍紀律，實測它會自己 `git archive` 解兩棵樹、
    跑到別的 repo 查證
  - **Output Format 改成固定模板**：每條發現 ≤4 行（問題一句 + 失敗情境 + 依據），
    結尾必附「我實跑了什麼」清單（呼叫者靠它免於重做，不可省略），砍掉 fix suggestion 與推理敘述
  - `model: opus` **不動**（本 repo CLAUDE.md 規定官方備份維持上游設定）
- **全域 CLAUDE.md §3.9 步驟 4 加兩條**（2026-10-02）：prompt 要附已跑過的驗證輸出並寫明不要重跑；
  該段沒有「人工寫的程式碼」（diff 全是資料／設定／註解／文件，或改動已被專案的機械檢查完全覆蓋）時
  不派 agent，改成自己核對並附證據。判準是「有沒有正確性還沒被機械檢查證明的人工判斷」，不是 diff 長度
- **`/dd-init` 蓋章版同步上面那條，`dd-loop-rev` 4 → 5**（2026-10-02）：蓋章版步驟 4 補上
  「附驗證輸出、不要重跑」與「沒有人工寫的程式碼就不派 agent」兩條規則（實測敘述留在全域模板，蓋章版只放規則）。
  不跳 rev 的話已蓋章的專案跑 `/dd-init` 會被告知「已是現行版」而永遠拿不到這次修正 —— CI 只驗檔內 rev 前後一致，
  不驗「內容改了 rev 有沒有跳」。同批更新 `UPGRADING.md` 寫死的 rev 值
- 全域模板那條原本寫「在**進度表的執行紀錄**寫明跳過的理由」，但 `task-planner` 的進度表沒有這一欄；
  改成「設計文件『段落與小任務』該段底下」（該 skill 本來就是這樣放結果的）
- 兩份 README 的迴圈清單第 4 步補上「例外見下」，並在迴圈說明段寫出例外內容（原本清單只寫「全量跑」）
- **跳 rev 時第三處要改，`grep -n 'dd-loop-rev'` 抓不到**（2026-10-02）：Phase 1 緊接在「已是現行版」
  之後的「舊版/手寫版」判定線寫的是「有 `8step` 但 rev 比 N 舊」，不含 `dd-loop-rev` 字串。4 → 5 時只改前兩處，
  rev 4 的專案就既不等於 5（不算現行版）、也不比 4 舊（不算舊版），落在兩條分支之間；CI 只驗檔內
  `dd-loop-rev` 唯一性，看不到這行，照樣綠燈。已補上判定線、升級對話框的「rev 4 缺什麼」，
  並把這個第三處與查法寫進 repo CLAUDE.md
- **CI 補驗舊版判定線寫的 rev**（2026-10-02）：併進「迴圈步數四方一致」step。錨在分支標籤
  （`dd-init.md` 的「舊版/手寫版」、`UPGRADING.md` 的「判定為舊版」），取該行 `rev` 之後的第一個數字
  跟現行 rev 比 —— 不盯「rev 比 N 舊」這個措辭，因為措辭跟數字一起被改掉是真實情境，盯措辭的版本
  只會喊「抓不到」而放過數字錯誤。負面測試六個變異：N 改壞（兩檔各一次）、措辭改掉且 N 停在舊值、
  判定線不寫號碼、分支標籤改名 —— 五個紅燈且訊息各自指出病因；只改措辭但 N 正確的那個如預期放過，還原回綠
- 步驟 4 新規則的「跳過理由寫哪裡」補上沒有設計文件時的去處（寫在回報裡），模板與蓋章版同步
- **code-review 改派兩個 reviewer、報告取聯集（dd-loop-rev 5 → 6）**：單發 reviewer 只挖得到一部分。
  同一段 diff（claude-dd `48de43f`，3 個由後續 commit 認定的真錯誤）用 `claude -p --agent` 跑五發，
  每發都只命中 2 項、而且是不同的 2 項：兩發聯集平均 2.3/3，單發 1.8/3（10 組配對中 3 組達 3/3）。
  事後再補一發確認那個「漏抓」是不是系統性的，共六發：3 項中最難的那項命中 4/6，確認是擲硬幣、不是系統性漏抓
  （六發重算：單發 1.83/3、兩發聯集 2.27/3，15 組中 4 組達 3/3 —— 平均數與規則都不變，所以規則文案沿用五發那組數字）。
  同批加上「兩份報告講不一樣時讀程式碼判定、不要表決」—— 實測有一發看到真錯誤卻判成「既有問題」丟進
  Not reported，而那個錯誤寫法正是該次 diff 複製進新路徑的。全域模板 §3.9 步驟 4、`/dd-init` 蓋章版、
  兩份 README 迴圈說明段同批更新
- **`agents/code-reviewer.md` 新增 Work Order**：先讀 diff → 把每個可疑點寫成一行假設 → 能用讀程式碼
  解決的引行號收工 → 只對讀不出答案的合成一支腳本一次測完；並明寫「看得出來的缺陷附行號就夠，不需要重現」。
  動機是實測發現時間不是花在重跑呼叫端的指令（兩版都沒重跑），而是各自去 mktemp 建 repo 跑重現。
  **這條在 n=2、單一素材下量不出改善**（命中數與時間都在雜訊內），收下的理由是規則本身合理且無量測到的害；
  模型時間五發都是 58–84s，2–4 分鐘的 wall clock 幾乎全是非模型開銷，所以改 prompt 本來就動不了時間

### Fixed

- **`/dd-init` 遇到 hook 管理工具時，gate 會變成死碼或被默默洗掉**。舊規則只看既有 hook 的最後一行是不是
  `exit`／`exec`：pre-commit 套件產生的 hook 以 `fi` 結尾、每條路都在 `if … fi` 裡 `exec` 或 `exit`，gate 接在
  後面永遠不執行，之後「已含」的字串比對又一直回報已裝；husky v9（`.husky/_`）與 lefthook 產生的 hook 則會在
  下次 `npm install` 被重寫，gate 靜靜消失。現在：pre-commit 套件與 lefthook 不去改它們產生的檔，只刪掉舊版
  留下的死碼，改給一段 `.pre-commit-config.yaml`／`lefthook.yml` 設定（pre-commit 4.6.2、lefthook 2.1.15 實測；
  pre-commit 那段帶 `stages: [pre-commit]` 與 `verbose: true`，不在 push 時誤擋、放行訊息不被藏起來）；
  husky v9 改掛 `.husky/pre-commit`，husky v8 插在 `husky.sh` 那行之後（8.0.3、9.1.7 實測各跑一次、`HUSKY=0`
  一起跳過）；其他手寫 hook 一律把 gate 插在 shebang 之後，非 shell 的 hook 不插、改問使用者；「已含」改成看位置。
  用舊版裝過的專案重跑一次 `/dd-init`：手寫 hook 當場修好；pre-commit 套件與 lefthook 要等使用者把設定加進去並 commit
- `/dd-init` 裝的 gate 那行改成**找不到 gate 腳本時只警告、不擋**，警告寫明「這次 commit 沒檢查改到程式碼的目錄
  有沒有同批更新 CLAUDE.md」：hook 常會進版控，沒裝 claude-dd 的協作者、或解除安裝 claude-dd 之後，
  原本每次 commit 都會因為找不到腳本而失敗
- `/dd-init` 的掛載點改用 `git rev-parse --path-format=absolute --git-path hooks/pre-commit` 取得，在 monorepo
  子目錄執行也拿到正確的絕對路徑；`core.hooksPath` 是 `/dev/null`、在 repo 外或設在 global 時先告知或詢問

## 1.2.0 — 2026-09-12

### Changed

- **複雜任務動手前先估段落數，兩段以上 Claude 自己叫 task-planner**。原本只有使用者講「拆任務」這類
  關鍵字時一定會叫；沒講就只靠 Claude 讀 skill 說明自己判斷，而且看不出它有沒有判斷過。全域模板 §4.1
  加一條：複雜任務的計畫裡要寫出「預估 N 個功能段落」，N ≥ 2 就呼叫 `task-planner`，使用者沒提也一樣；
  task-planner 的說明補上具體訊號（一次交代好幾個功能、從頭做一個模組或系統、設計文件列了好幾個模組或頁面）。
  review 抓到的缺口一併補上：N 照功能數算（同一個功能的資料、API、畫面算一段），高風險工作不跟別的功能算同一段；
  根目錄 CLAUDE.md 已經有「進度以…為準」時照表接手、不再叫，N 只算表上沒有的新工作（不然換 session 接手可能又叫一次）；
  task-planner 只切出 1 段就停，說一圈做得完、不用拆。§4.4 沒有 task 工具時的進度表格式，改成直接指向
  `~/.claude/skills/task-planner/SKILL.md` 的「進度表格式」一節 —— 一段做得完的工作不會叫 skill，原本無從得知格式。
  裝好後用 `claude -p` 開全新的 session 實測，prompt 存在 jsonl 旁邊。這種 session 沒有寫檔工具、也叫不出
  AskUserQuestion，所以只測到「叫不叫、出不出得了草稿」，批准後寫檔、commit 那段沒測到。
  補例外之前：一次交代三個功能、不含關鍵字，第一句就寫出「預估要 3 個功能段落」並叫起 task-planner，照步驟 4
  出了草稿；只改一行字的要求沒有叫。補完之後：同樣三個功能仍叫起 task-planner（這次第一句寫的是「預估 ≥ 2 個功能段落」，
  沒寫確切段數，草稿切出 3 段）；已有進度表、根目錄有指路的專案說「照設計文件繼續做」，沒有叫，引用 §4.1 那句後照表判斷
  下一段是 S1；一個會動到資料、指令、help 的新功能（`tenant search`）寫出「預估：1 個功能段落」，沒有叫。
  兩份 README 同步
- **task-planner 改成功能段落規劃，進度表寫進設計文件**。原本拆的是「2–5 分鐘的微任務」，
  單位跟 8 步迴圈的功能段落對不上，還有三處跟全域規則衝突：每個微任務強制先寫測試（§3.5
  不主動新增測試）、不問人直接寫檔（§4.1 複雜任務先確認）、寫到 `docs/plans/`（跟
  design-brainstorm 的 `docs/designs/` 分成兩個資料夾，一個功能兩份檔）。它唯一實際跑出來的
  計畫檔也被刪掉了。改成兩層：段落（一圈 8 步，驗收寫「步驟 5 要看到什麼」；產生帳款、改帳款
  狀態、金額計算、改權限規則、批次或排程刪除這類高風險工作不跟其他功能混在同一段）與段落內的
  小任務（`S2-1` 編號，實作、驗證、commit，commit 訊息帶編號）；小任務 commit 了不等於段落完成，
  小任務全部做完、SKIP 欠下的 CLAUDE.md 補完，才整段跑步驟 3–8，跑完才標 `DONE`。進度表寫進
  設計文件（沒有設計文件就在 `docs/designs/` 開一份短的），規則區塊照抄進文件，換 session 只讀
  文件也照得做；先列要新增的測試與決策題，使用者批准後才寫檔並 commit；下一段固定照表上順序挑，
  有段落 `BLOCKED` 或冒出新工作都先停下來問。改寫時拿 rental-line 設計文件與 rental-management
  口頭需求各乾跑一次（只讀），抓到二十多處讀法不一或互相矛盾的地方一併改掉。全域模板 §4.4 的
  檔案式追蹤跟著改用這張表（沒有設計文件、就算只有一段也開一份短的；取代下面那條的 `docs/plans/`
  與 🚧 / ✅），design-brainstorm 的交接說明同步。改完再做一次完整乾跑：第二版重跑同樣兩次規劃，
  另外在拋棄式沙盒專案照規則真的做完三段（寫程式、commit、步驟 3–8），中途換一個沒讀 skill、
  只讀專案文件的 agent 接手做完。進度表、commit 編號、範圍、指路刪除逐項用指令核對都對得上，但又抓到
  只讀看不出來的問題：接手規則照字面會跳過還沒做的小任務；gate 在目錄同時有 staged 變更與 SKIP 欠帳時
  只印 staged 的理由，照訊息補會漏（規則改成看 `git diff <起點> -- <目錄>`）；「清單外的測試先問」
  沒進規則區塊；指路不空一行會併進上一段。規劃端的決策題界線、專案要求兩種驗法時怎麼寫、指路連結與
  舊進度宣告的衝突等 17 處一併改掉；review 又補上三件：接手時會對到別份文件的同編號 commit（改看
  表上起點之後的 log）、先補好 CLAUDE.md 就不會被 gate 擋（所以不論擋不擋都看整段 diff）、使用者
  中途要先做別的事沒有規則（比照 `BLOCKED`，回頭做時起點不改）。§4.4 的「沒有這列就先加」限定為
  使用者交代的段落並連同小任務一起補，不再跟「冒出新工作先問」衝突
- **全域模板 §4.4 補上「原生 Task 工具與 TodoWrite 都沒有」時的退化路徑**。原本只寫
  「新版用原生 Task 工具、舊版用 TodoWrite」,假設 harness 一定會提供其中一個 ——
  實際遇過兩組都不提供的 build(`ToolSearch` 找不到,關鍵字搜尋只回 `TaskOutput` /
  `TaskStop`,那是背景 job 的輸出與中止不是待辦)。沒寫退化路徑的後果是模型直接
  宣稱「沒有 task 工具可用」然後跳過追蹤。補的做法是**檔案式追蹤**:段落寫進設計文件
  或 `docs/plans/` 的段落表,開工標 🚧、收工改 ✅ 並補 commit 清單 —— 它跨 session
  留著也進 git,比工具式耐用,代價是沒人提醒更新,所以強調「開工就先加那一列」。

- **全域模板 §6.2 補上除錯的第一個分支：「跑的是不是你剛改的那份」**。原本只教
  「先分辨錯的是被測物還是測試本身」，漏掉熱重載（`node --watch`、nodemon、HMR、
  掛載進容器的 volume）還沒跟上這種情況 —— 錯誤訊息看起來完全合理，會讓人開始改
  沒問題的碼。判準是**錯誤訊息的行號對不對得上現在的檔案**。
- **全域模板 §2.6 第 1 點的觸發條件補上「含回傳形狀」**。原本寫「改既有函式/設定/
  介面前先 Grep 呼叫端」，但「回傳從陣列改成物件」不長得像簽章變更，觸發不了這條規則
  —— 而動態語言漏掉的呼叫點 lint 與單元測試都抓不到，只有跑到那一行才炸。
- **`dd-init` 樣板的 Playwright 段落補上瀏覽器端的判準**。原本只寫「看後端有沒有
  收到請求」，需要另外去翻 log；補上 `performance.getEntriesByType('resource')`
  數請求數，驗「前端擋下來、根本沒送出」時不必離開瀏覽器。

### Added

- **CI 新增「error-capture hook 行為測試」step**：`skills/self-improving-agent/hooks/test-error-capture.sh`
  （純 bash，整套跑兩輪 —— 一輪預設 PATH、一輪把 jq 藏起來逼它走 python3 後備，否則 ubuntu runner
  有 jq，後備那條分支在 CI 上永遠零覆蓋）。這支 hook 的失效是零輸出 exit 0，與「真的沒錯誤」
  外觀相同，shellcheck 完全無感。**它守的是逐行比對的語意，不是 pattern／exclusion 清單的完整性**
  —— 範圍寫在 `hooks/CLAUDE.md`，別當成全面防線
- **CI 新增「tech-diagram-gif 幾何閘門自我測試」step**：跑 `scripts/test-verify-geometry.py`
  （純標準庫，ubuntu runner 自帶 python3）。這支閘門自己會錯，而且全判通過（漏檢）與全判失敗
  （假陽性）外觀上都像正常結果 —— 在此之前它完全沒有 CI，現成可跑卻沒人跑。同批補進
  `DD_PIPELINE_ARCHITECTURE.md` 的 CI 防線表
- **README 新增「大工作怎麼跑」圖**（`diagrams/claude-dd-task-planner*.gif`，中英各一，放在兩份 README
  的 task-planner 段落下面）。那段文字有分岔（估出 1 段照一般迴圈、2 段以上交給 task-planner）、
  有繞回來的圈（每一段裡小任務一個個做，整段才跑 3–8，標 DONE 再做下一段），還有換 session 照表接手；
  原本兩張圖只順帶提一句。來源是新的產生器 `diagrams/src/gen_planner.py`，照 `verify-geometry.py` 畫：
  兩版幾何檢查 0 項不過（舊兩張各有 8/31 留下的未通過項），渲染後量到節點文字離框邊最少 15px，
  GIF 循環接點與相鄰幀的 PSNR 只差 0.04／0.03dB，四邊都是底色。為了過檢查的三個做法寫進
  `diagrams/src/CLAUDE.md`：節點文字的字級只寫在 `font-size` 屬性、CSS 不設（檢查腳本讀屬性，沒寫就依 class
  猜，猜得比實際大）、九個節點都放進容器、邊標籤底下墊 `data-role="mask"` 的底色塊。review 抓到「怎麼估段落數」
  把高風險講寬了：英文版寫成 billing or permission work，連 SKILL 說要跟功能放一起的「沿用既有的權限檢查」
  都包了進去，已照 §4.1 改成「產生帳款、改權限規則這類高風險工作」
- **`skill-creator` 納入 `OFFICIAL_PLUGINS`**（Anthropic 官方 plugin，走 `/plugin`
  路線，不 vendor 進本 repo）：補上「怎麼跑一輪 skill 開發」— 訪談 → 草稿 →
  同一批測試題跑「有 skill / 無 skill」兩組對照 → 評分 → 迭代，與既有
  `writing-great-skills`（純寫作觀念參考）互補而非重疊。
  連帶修 `install_plugins()` 三處：①`plugin.json` 缺 `version` 欄位時（skill-creator
  即如此）改讀 `installed_plugins.json` 裡 Claude Code 記的值（缺 version 時它填內容
  雜湊）②兩處讀取都加**型別護欄，只接受 JSON 字串** — 沒有它時 `"version": null` 在
  jq 印 `null`（被守衛擋下）、在 python3 印 `None`（**繞過守衛**，寫出
  `installPath=.../None` 這種指向不存在目錄的紀錄），兩路徑不等價 ③跳過訊息改為只陳述
  「兩個檔都取不到版本字串」並附上該跑的 `claude plugin install` 指令，不再宣稱成因 —
  走到那裡的情況有四種（未安裝過／檔案損毀／entry 是空陣列／entry 在但 version 非字串），
  腳本分辨不出時就不講死。**不自行編版本號** — `installPath` 用它組 cache 路徑，
  編錯會指向不存在的目錄。等價性以 26 個邊界案例實測（plugin.json 10 例 +
  installed_plugins.json 16 例），jq 與 python3 兩路徑 0 分歧

- **`tech-diagram-gif` 收編 diagram-design 的四項規則**（借鏡自
  [cathrynlavery/diagram-design](https://github.com/cathrynlavery/diagram-design)，MIT，
  概念改寫未 vendor 任何檔案，歸屬記在該 skill 的 `LICENSE.txt`）：硬閘門新增
  「先判斷該不該畫」、元素數量預算（節點 ≤9 / 連線 ≤12 / 強調色 ≤2 / 分組 ≤4 / 註解框 ≤2）、
  連線可量測規則（標籤間隙 ≥6px、port ≥12px、遮罩 z-order、不穿越非端點節點）、
  「產出前檢查清單（Taste Gate）」20 項。檢查清單**依判定時機與手段分五組**（第 1 步數清單 /
  第 4 步算座標 / 第 4 步看截圖 / 第 5、6 步交付），避免出現「該項要到後面步驟才有素材可判」
  或「第 4 步才發現數量超標只能整份重來」。未採用其 python 幾何驗證腳本（不塞 runtime 依賴）、
  HTML 靜態交付（本 skill 只交 GIF）與 39 型 reference（使用率盤點制）
- 同輪順帶定調：節點間距**取嚴為 80px**（`svg-layout-best-practices` 的 Universal
  Layout Rules），contract 表列的 40px 是上游 showcase 不及格線，不再出現在閘門裡
- **`tech-diagram-gif` 新增 `scripts/verify-geometry.py`**（純標準庫、無 pip 依賴、
  缺 python3 退化為人工算）：把 Taste Gate「版面幾何」組從「用眼睛看」變成可執行的閘門，
  第 4 步改為「先跑腳本再看截圖」。同批新增 `test-verify-geometry.py`（每種變異各弄壞
  一項確認抓得到，另有回歸案例確認不誤報；案例數見該檔與 `scripts/CLAUDE.md`，
  本文不寫死數字）與 `scripts/CLAUDE.md`。SVG 需標
  `data-role`（`node`/`container`/`edge`），無標記時腳本退化用畫法猜並印警告
- **修正一項翻譯錯誤**：邊標籤遮罩與連線的間隙原寫「6–10px」（讀成上下限），
  上游 diagram-design 原文是 minimum 6px、擁擠時 push to 8–10px —— **6 是下限不是區間**。
  照誤寫版判定，間隙 12px 的正常圖會被判不合格。已改為 ≥6px 並在 contract 記下原委
- **`diagrams/` 新增 5 張 GIF**，把 `tech-diagram-gif` 能畫的類型（4 種風格 × 2 種
  動畫模式）各出一張：Style 8 / Style 2 的傳播路徑圖、Style 11 事件流地鐵圖、
  Style 12 事故排查、以及建置→營運五幕敘事動畫。Style 11 / 12 需要 Kafka 拓撲與
  監控數據，claude-dd 沒有，用示範情境並在圖上標明非實況。
  手寫 SVG 來源進 `diagrams/src/`（與腳本產生的 SVG 不同，那是產物、這是來源），
  `diagrams/src/CLAUDE.md` 補上兩類來源的區分
- **vendor intake 清單補「只借概念、不抄檔案」的歸屬規則**：歸屬要精確到段落／項目，
  不可整節掛名。判準是「能逐條指出哪一段來自誰」。同輪把該 skill 的量化數字從三份手抄
  （第 1 步、第 3 步、Taste Gate）收成一份 —— contract 是唯一來源，SKILL.md 只留
  Taste Gate 這份操作用的逐項版本，其餘改為指路

- **CI 迴圈步數第五方檢查**：既有的四方一致只數**編號清單**，使用者實際看到的兩類
  文案不在範圍 — 安裝腳本印出的「N 步開發迴圈」，以及散落各處的一行式箭頭摘要。
  第五方補上這兩類：箭頭摘要先合併續行，箭頭 ≥3 且同時含 `commit` 與 `review`
  才認定為迴圈摘要；腳本部分排除註解行（那裡是有日期的歷史敘述），CHANGELOG 與
  UPGRADING 同理排除。上線當下就抓到人工逐檔翻仍漏掉的一處

### Fixed

- **`error-capture.sh` 的 exclusion 一票否決，真實的建置失敗被整段吞掉**：舊版拿整份輸出比對
  exclusion，輸出裡任何一處出現 `console.error` 或 `no error`，同一份輸出裡真正的失敗全部不報 ——
  而且是零輸出 exit 0，與「這次真的沒錯誤」外觀完全相同。兩個必踩的真實樣態：TS build 失敗夾帶
  原始碼片段（`console.error`），以及多服務輸出裡 `compiled with no errors` 與 `Build failed` 並存
  （`no error` 是 `no errors` 的子字串）。改成**逐行**比對：exclusion 只否決它所在的那一行。
  同批修正三份文件「成功時零開銷」的說法 —— hook 拿不到 exit code，它做的是文字比對，
  成功但印了 `failed` 的指令一樣會觸發
- **`verify-geometry.py` 從不讀 SVG 自己 `<style>` 宣告的字級**，一律查內建預設表，兩個方向都會錯：
  猜高了誤報（`gen_loop.py` 的 `.nm` 實際 15px 被當成 20px，英文版一次誤報 17 處文字溢出），
  猜低了**靜默漏檢**（只在 `<style>` 把字級放大的圖，文字爆框卻判通過、exit 0）。改成照瀏覽器的
  優先序取值（`<style>` 的 class 規則 > `font-size` 屬性 > 內建表 —— 依 SVG 1.1 §6.4，
  presentation attribute 的特異性為 0，所以 CSS 勝出），只認 px 字面值，同一區塊重複宣告取最後一個，
  並先剝掉 CSS 註解（否則「把舊值註解留在下面」這個常見習慣會讓註解裡的舊字級蓋掉真正生效的規則）。
  實測溢出誤報：`loop-zh-TW` 1→0、`loop-en` 17→2、`usage-en` 10→1
- **`/dd-init` Phase 3 的 gate 掛載有兩個靜默失效路徑**：①三條分支裡只有一條做 `chmod +x`，
  既有 hook 沒有執行位元時 gate 等於沒裝，git 只印一行 `hook was ignored` 的 hint 就過去了；
  ②既有 hook 以 `exit 0` 或 `exec` 結尾時，追加在檔尾的呼叫是死碼，而下一條分支的「已含」是純
  字串比對 —— 字串就在檔案裡，於是每次跑 `/dd-init` 都回報「已裝」，永遠不會修好
- **`--uninstall` 的移除預告漏列輔助腳本**（含 pre-commit gate，移除後各專案掛著的 hook 會失效），
  且 plugin 那行寫死一個名字、實際會取消登記兩個。改由 `OFFICIAL_PLUGINS` 陣列生成；完成訊息同病同治
- **`UPGRADING.md` 的「保留本地客製」做不到**：原本寫「最後一步改成不帶 `--force` 才會出 diff 選單
  讓你選 `k`」，但前面那個指令的 `--force` 已經先把全域 CLAUDE.md 覆蓋掉，等跑到最後一步兩邊內容
  一致、腳本直接 return，那個選單**永遠不會出現**（實跑驗證）。改成兩個指令都要拿掉 `--force`，
  並警告別選 `s`（舊腳本那個分支的裸 `diff` 在 `set -e` 下會中止安裝）。同節補上 `--prune` 掃不到
  `templates/`，要自己 `rm -rf ~/.claude/templates/dd`，以及「會印 7 行紅字『源檔案不存在』屬預期」
- **`/dd-init` 在沒有 `.gitignore` 的專案不會把 CLAUDE.md 送進版控**：Phase 5 原本寫
  `git add CLAUDE.md .gitignore 2>/dev/null || true`。`git add` 是全有全無，純後端/CLI 專案
  沒有 `.gitignore`（Phase 2 只在有前端 UI 時才建），整條以 exit 128 失敗、**staged 清單為空**，
  接著 `git commit` 也失敗，但 Phase 6 照樣印「✅ 初始化完成」—— 蓋章好的 CLAUDE.md 就留在 untracked。
  改成兩條獨立的 `git add`，並讓 `git commit` 與 guard 都帶 pathspec（`-- CLAUDE.md …`）：
  不帶 pathspec 的話提交的是整個 index，使用者做到一半、早就 staged 的程式碼會被一起掛進
  「初始化」這個 commit 而毫無提示（實測重現過）。帶了之後 hook 拿到的是臨時 index、只看得到這幾個檔，
  連誤擋都不會發生。同時把 `[ -f .gitignore ] && git add …` 改成 `if … fi`（前者在檔案不存在時整行回
  exit 1，agent 把區塊拆成一行一行跑時會看成失敗）。四種情境實測：無 .gitignore、有 .gitignore、
  零 staged、使用者另有無關的 staged 變更 —— CLAUDE.md 都進版控，使用者的檔案原封不動留在 index。
  第 158 行原本保證「此 commit 只動 CLAUDE.md/.gitignore，會通過 gate」也一併更正：gate 看的是整個 index
- **安裝腳本的「s) 顯示完整 diff 後再決定」選了會直接中止安裝**：全域 CLAUDE.md 互動選單（情境 4）的
  `s` 分支裡 `diff "$target" "$source"` 單獨成行，內容不同時回 exit 1，配上檔頭的 `set -e` 直接結束整個
  安裝行程，講好的「看完後要覆蓋嗎」永遠問不到，而且中止點之後的安裝步驟全部沒跑。補 `|| true`。
  同一函式上面的 `diff … | head -30` 反而沒事 —— 管線取的是 `head` 的結束狀態。
  `bash -n` 與 `shellcheck -S warning` 對修正前的版本都是全過的，這類錯只能靠帶 `set -e` 的隔離重現抓到；
  根目錄 CLAUDE.md 補上通則（`diff`／`grep`／`cmp` 回非 0 是正常結果，一律 `|| true` 或放進管線，
  後者以腳本沒開 `set -o pipefail` 為前提）
- **`self-improving-agent` 五個 sub-skill 算出的記憶體目錄一律不存在**：`extract`／`promote`／
  `remember`／`review`／`status` 都用 `sed 's|/|%2F|g; …'` 把 cwd 編成 `%2F` 形式，而 Claude Code 實際是
  **把解析後絕對路徑裡每一個非英數字元各換成一個 `-`**（`/`、`_`、`.`、空白、中文都算）。後果全部靜默且
  回報成功：`remember` 印「✅ Saved to auto-memory」但寫到不存在的路徑、`status` 讀到 0 個檔判為 healthy、
  `review` 判定「auto-memory may be disabled」。改用 `pwd -P | sed 's/[^a-zA-Z0-9]/-/g'`（`-P` 是因為
  Claude Code 記的是實體路徑，macOS 的 `/tmp` 就是 symlink）。中途採用過只換 `/` 與 `_` 的版本，被
  code-review 以 CLI bundle 內的 `replace(/[^a-zA-Z0-9]/g,"-")` 與真實 session 建出的目錄推翻；
  修正版拿 Claude Code 自己建的三個目錄對照全中，含 `測試 目錄/v1.2_x` → `-------v1-2-x` 這種。
  五處都補上驗證與 glob fallback：`LC_ALL=C`／`POSIX` 下 sed 會逐 byte 而非逐字元，非 ASCII 路徑會多出
  一堆 `-`，而這個 repo 是可攜設定庫，Linux 上踩得到。原本 `review` 唯一那條 fallback 也是壞的
  （拿未編碼的 basename 去比對已編碼的目錄名，`*my_project*` 無匹配）
- **gate 放行了「用 SKIP 跳過、之後也沒補」的 CLAUDE.md**：gate 原本只看「這一次 commit」
  staged 的檔案，檢查點 commit 用 `SKIP_DOC_CHECK=1` 跳過的目錄，只要最終 commit 沒再碰
  那些目錄的程式碼就不會被查。rental-line 段落 1 實際發生：第一個 commit 用 SKIP 建了
  `backend/src` 等 4 個沒有 CLAUDE.md 的程式碼目錄，最後一個 commit 沒動程式碼，gate 直接
  放行（約一小時後才手動補上）。用 gate 同一套規則重算 rental-line 的 commit，13 段裡有 8 段
  有 commit 是跳過檢查才進得去。修法：新增**段落起點**（`git rev-parse --git-path dd-segment-base`，
  worktree 各自一份）—— `--start-segment` 在段落開始前記下，忘了記時第一個 SKIP commit 自動記；
  之後每個正常 commit 沿著 commit 的祖先關係結算起點以來的欠帳（改程式碼記帳，要由看得到那段
  程式碼的後代 commit 更新該目錄 CLAUDE.md 才銷帳，merge commit 自己補的也算），所以起點再舊
  也不會變寬鬆，平行分支上的 CLAUDE.md 更新也抵不掉。起點被 amend／rebase 改寫時改從共同祖先算；
  目錄在 index 裡已經沒有程式碼就不再追討；還有欠帳時 `--start-segment` 拒絕重記；
  `--segment-base` 印出起點給迴圈步驟 3、4、8 算範圍，起點失效就失敗。整段一次掃完，
  起點到 HEAD 有 1000 個 commit 時約 0.08 秒。CI 新增 61 個情境檢查（含還沒有 HEAD 的第一個
  commit、舊起點、起點被改寫、merge、程式碼刪掉或搬走、只在工作目錄刪掉、根目錄與含空白的目錄名）
- **非 ASCII 路徑完全不檢查**（原始版本就有）：git 預設把中文路徑加引號跳脫（`"功能/\345…"`），
  結尾變成引號，副檔名永遠比對不到 —— staged `功能/a.js` 又沒有 CLAUDE.md，原始版本 exit 0 放行。
  列檔案的 git 指令改用 `core.quotePath=false`
- **迴圈步驟 3、4、8 只看最後一個 commit**：simplifier 包裝器預設 `git diff HEAD~1`、
  步驟 8 算範圍用 `git show HEAD`、本地 code-reviewer agent 不給範圍時只看還沒 staged 的改動，
  但一段常有好幾個 commit。rental-line 13 段裡有 11 段只看最後一個 commit 會漏掉 CLAUDE.md
  （全部 96 份只看得到 31 份；段落 1 算出來是空的，第一個 commit 建的 5 份都不在範圍內。
  該專案 2026-09-09 已在自己的 CLAUDE.md 改用 `<base>..HEAD`，這次回寫）。全域模板 §3.9、
  `/dd-init` 蓋章版、code-simplifier 包裝器改成段落開始前跑 `--start-segment`、範圍用
  `--segment-base` 算；蓋章版加 `dd-loop-rev`（目前是 `4`），標記是 `8step` 但 rev 比現行值舊
  （沒有 rev 標記或號碼更早）的專案跑 `/dd-init` 會提議升級。UPGRADING 補上這個升級步驟，
  並更正「`/dd-init` 會跳過既有區塊」的過期說法。
  連帶補上：步驟 4 依序跑時另附 `git ls-files --others --exclude-standard`（簡化新增、還沒 commit
  的檔案 `git diff` 看不到）；蓋章版補上並行時的範圍寫法；步驟 8 指令加 `core.quotePath=false`，
  抓未 commit 的用 `git diff --name-only HEAD` 加 `git ls-files --others --exclude-standard`
  （中文目錄、未追蹤新目錄裡的 CLAUDE.md 原本都會漏；**不要用 `status --porcelain -uall | awk '{print $NF}'`**，
  含空白的路徑 git 會加引號，`$NF` 從空白切開後比對不到，少列一份卻照樣 exit 0）；CI 檢查 dd-init 裡的
  dd-loop-rev 前後一致
- **`--check` 把停用中的 plugin 回報成「已啟用」**：`check_plugins()` 原本用
  `grep -q "\"$plugin_key\""` 判斷 settings.json，但 `enabledPlugins` 是
  `{key: bool}`，**停用是「鍵在、值為 false」**，grep 只看得到鍵在。實測本機
  `ralph-wiggum` 值為 `false` 卻被報成「✅ 已啟用」。新增 `plugin_enabled_state()`
  比照 `mcp_scope()` 的分級：`enabled` / `disabled` / `none` / `unparseable`
  （檔案損毀，無從判定）/ `unknown`（缺 jq 與 python3，只有字串證據、分不出
  true 與 false）。jq 與 python3 兩路徑以 15 例邊界測試驗過 0 分歧
- 六張 GIF 的循環接點會跳：球的 `begin` 是 `dur` 的整數倍時，「跑完一圈跳回起點」
  剛好落在 GIF 循環接點上。另外 `dev-loop` 的框間連線只有 20px，而球含光暈直徑 16px，
  停在終點時整個箭頭被蓋住 — 那 5 條短連線改為只留箭頭
- **8 步迴圈的文案殘留 9 處**：2026-08-31 迴圈擴充到 8 步時三類文字沒跟上 —
  安裝腳本印給使用者的訊息仍寫「6 步」（2 處）、標題宣稱 8 步但箭頭只列到第 6 步
  （6 處，含 `DD_PIPELINE_ARCHITECTURE.md` 停在 7 段）、`README.zh-TW.md` 把安裝腳本
  **自身進度**的 7 步誤寫為 8 步而括號內仍是 `1/7 … 7/7`（英文版同段本就正確）。
  本檔與 UPGRADING 的歷史敘述、`/dd-init` 的 `6step`／`7step` 版本標記均不動 —
  後者是舊專案升級偵測的判斷依據

### Removed

- **移除三層架構圖**（`claude-dd-architecture*.gif` 與 `gen_arch.py`）：它畫的是目錄
  清單而不是架構，13 個框寫的都是 `DD_PIPELINE_ARCHITECTURE.md` 已有的文字，
  卻多一份圖要隨每次改動重畫。README 保留 `usage-flow` 與 `dev-loop` 兩張

## 1.1.0 — 2026-08-31

### Changed

- **開發迴圈由 6 步改為 8 步**（同日兩階段擴充）：
  - **步驟 7「沉澱本輪所學」**（`claude-md-management:revise-claude-md`）— 本輪學到的
    踩雷／指令／慣例寫進 CLAUDE.md，會先列建議等使用者同意才寫檔；沒學到就跳過
  - **步驟 8「評分 & 修正本輪動過的 CLAUDE.md」**（`claude-md-improver`）— 補 pre-commit
    gate 的盲點：gate 只確認改碼目錄的 CLAUDE.md「有寫」、**不確認「寫得對」**。
    **第一個動作是算範圍**（`git show HEAD` 聯集 `git status`），因為該 skill 的 Phase 1
    是「find 全部」，實測有專案含 87 份 CLAUDE.md，不先算範圍會全 repo 掃。
    **步驟 7 跳過不代表步驟 8 跳過** — gate 逼出來的那些改動一樣要審
  - 步驟 1–6 編號與內容不變。先在 claude-dd dogfood 4 次抓到 2 個真錯誤才推全域。
    已用舊版 `/dd-init` 蓋章過的專案不會自動更新，重跑 `/dd-init` 會偵測舊版並提議升級
- 全域模板收緊回應風格與 task 粒度；巢狀 CLAUDE.md 的代價改寫為
  「代價 → 對策 → 殘餘風險」三段式
- 全域模板 §3.4 砍掉 `/goal` 的操作手冊（官方文件轉述，非行為規則），留一行指路
- `claude-mem` 由必要 MCP 改列「推薦第三方 Plugin」— 它走 hooks + plugin 系統，
  MCP 檢查對它永遠誤報未安裝

### Added

- 全域模板 **§2.6 動手前範圍盤點與佐證要求**：改既有介面前先 Grep 呼叫端並列出受影響
  檔案；病因要有第一手證據；結果只報實際跑過的
- 全域模板 **§4.1 停等語規則**：使用者說「先告訴我」「不要直接改」時，該輪只出計畫
- 全域模板 **§2.5 擴充**：skill / agent / 工具的 description 也算「名稱層級」資訊，
  要拿它的行為下判斷前先讀 SKILL.md 本體
- 全域模板 §7.2 觸發表新增 `revise-claude-md`（關鍵字刻意避開 improver 與
  self-improving-agent，避免撞列）
- **第三張圖表「8 步開發迴圈」**（`claude-dd-dev-loop*.gif`，中英各一）並嵌進兩份
  README — 先前兩張圖只把迴圈壓成一個框裡的一行字
- **`diagrams/src/` 納入版控** — 6 張 GIF 的產生器（零依賴 Python 手寫 SVG）與重出流程。
  先前只保存成品 GIF，改一個字就得整張重畫
- `tech-diagram-gif` 陷阱表補上 playwright 的工具層與瀏覽器層差異：`browser_navigate`
  擋 `file://` 但 `run_code` 裡的 `page.goto('file://…')` 不受限、`run_code` 裡拿不到 `fs`、
  `page.screenshot({path})` 可寫任意路徑
- **CI 新增兩道防線**：安裝 flag 三方對照（腳本 case 分支 ↔ `--help` ↔ 兩份 README）、
  迴圈步數四方一致（全域模板 §3.9 ↔ `/dd-init` 蓋章版 ↔ 兩份 README ↔ `dd-loop-version` 標記）

### Fixed

- **`/dd-init` 的版本標記停在 `6step`** — 判斷邏輯是「含 `6step` → 已是現行版」，
  導致已蓋章的專案永遠不會被提議升級。**靜默失效、不報錯**
- 兩份 README 的迴圈清單只列到第 7 步，與「8 步」標題自相矛盾
- `/dd-init` 蓋章版與兩份 README 原本把 `/revise-claude-md` 當成巢狀文件同步的工具，
  與其實際行為（回顧本 session 學到什麼）不符 — 已拆成兩件事分別說明
- `diagrams/src/gen_usage.py` 只產 `.svg` 不產 `.html`，與該目錄 CLAUDE.md 寫的
  「6 份 .svg 與 .html」不符，照文件做會在重出流程第 2 步斷掉
- README 與 CLAUDE.md 事實查核：13 處與實作對齊的修正

### Removed

- 可選 MCP 移除 `cipher` — 上游已 deprecated 改名 byterover-cli，本機使用紀錄已斷

## 1.0.0 — 2026-08-11

首次對外發布。版本號自本版起生效，`install-dd-pipeline.sh` 的 CLI flags 與
`~/.claude/` 佈局視為穩定介面，日後破壞性變更走 2.0.0。

### Added

- 雙語 README：`README.md`（英文，GitHub 預設顯示）與 `README.zh-TW.md`（繁體中文），
  兩份頂部各有一行語言切換列。英文版含 language note，說明規則本文仍是繁中
- 專案架構圖與使用流程圖（`diagrams/*.gif`，Style 8 Dark Luxury、8 秒循環、20fps），
  由 tech-diagram-gif skill 產出並納入版控，兩份 README 皆嵌入。雙語出圖：
  英文用原檔名（與 README 同一套慣例），繁中版加 `.zh-TW` 後綴
- 可選 MCP 新增 `context7` — 取版本正確的官方文件，支撐全域 CLAUDE.md §2.5
  「禁止從名稱推論 API」
- CHANGELOG 改採 semver，回溯補上 v0.2.0–v1.0.0 的 git tag

### Changed

- MCP 檢查改為真正解析 JSON 判斷 scope（jq → python3 → 退化標示），區分官方
  `user` 與 `local`；`~/.claude.json` 同時存放所有專案的設定，字串 grep 會把
  別的專案的設定誤判為已安裝
- 對外整備：清除客戶代號、升級指南與變更紀錄自 README 拆出為 UPGRADING.md / CHANGELOG.md
- CI 數字宣稱檢查改語言無關正規式，並同時驗兩份 README

### Removed

- `templates/*.template` 7 個文件模板（REQUIREMENTS / ARCHITECTURE / API_CONTRACT /
  EXAMPLES / ADR / PROJECT_STATE / CLAUDE.md）— 舊多階段流程的產出物，其消費者
  （`/dd-start` 等）已於 0.4.0 刪除，現行 `/dd-init` 直接生成內容，全 repo 無讀取路徑
  - 安裝步驟由 8 步減為 7 步，不再部署 `~/.claude/templates/dd/`
  - **既有安裝的 `~/.claude/templates/dd/` 不會被自動刪除**，需要時手動 `rm -rf` 或跑 `--uninstall`
  - 取回：`git checkout pre-prune-2026-08-04 -- templates/`

### Fixed

- MCP 檢查的假陽性；`~/.claude.json` 損毀時回報「無法判定」而非誤報未安裝；
  jq 與 python3 兩條路徑的型別護欄對齊，同一台機器裝不裝 jq 得到相同結論
- 文件死連結與 tag 目標錯誤

## 0.5.0 — 2026-08-10

### Added

- 自製 skill `tech-diagram-gif`：技術圖表繪製與 GIF 匯出（流程圖 / 架構圖 / 走向動畫），
  風格規範 vendored 自 [fireworks-tech-graph](https://github.com/yizhiyanhua-ai/fireworks-tech-graph)（MIT）
- 安裝腳本環境檢查加入 `ffmpeg` 可選項偵測：缺少時該 skill 退化交付 SVG，不中止安裝

### Changed

- Promoted skills 由 9 個增為 10 個

## 0.4.0 — 2026-08-04

單桶化：repo 改為單一部署清單，只保留有實證使用紀錄的元件並全數預設部署。
被刪內容可自 tag `pre-prune-2026-08-04` 取回（該 tag 落在本版範圍內），見 UPGRADING.md。

### Removed

- deprecated 桶：全歷史 0 次使用的 34 skills / 17 agents / 6 dd 指令 / 13 NS commands
- misc 桶：SRE 備援性質但零實際調用的 11 skills / 5 NS commands
- 安裝腳本的 `--prune`（單一清單後無桶可清）
- plugin marketplace 分發路線（`.claude-plugin/marketplace.json`）— 同批評估、實測可行後
  仍移除：plugin 機制無法部署全域 CLAUDE.md 與 pre-commit gate，只能交付元件子集，
  與「完整工作法」的定位不符，為維持單一安裝路線而不採用

### Changed

- 被刪的 6 個 dd 指令為舊版多階段流程的 `/dd-start`、`/dd-arch`、`/dd-approve`、
  `/dd-dev`、`/dd-test`，加上已停用的 `/dd-dx`；`/dd-init` 保留並改造

## 0.3.0 — 2026-07-31

### Changed

- 全域模板依 Claude 5 家族遷移指引調整：規則內容不變，僅語氣平述化
  （§3.1、§3.9、§7 開頭、§7.2 標題、§7.5），原 §7.6 的藉口逐條表濃縮為單一原則句

## 0.2.0 — 2026-07-23

### Changed

- 骨幹改為 6 步開發迴圈：原多階段 DD Pipeline（`dd-start` → `dd-arch` → `dd-approve`
  → `dd-dev` → `dd-test`）依實際使用率盤點後封存，改為經實際專案實戰驗證的功能段落迴圈
- `/dd-init` 改造：從產出設計文件骨架，改為蓋章開發迴圈到專案 CLAUDE.md
- 全域模板 §7.2 Skill 觸發表由 21 列瘦身至 8 列，只留預設部署元件對應項

### Removed

- §7.2 被移除列的目標已不再預設部署：senior-qa、test-engineer、tdd-guide、test-gen、
  senior-frontend、ui-design-system、ux-researcher-designer、landing-page-generator、
  senior-backend、dx-engineer、senior-fullstack、senior-secops、playwright-pro
