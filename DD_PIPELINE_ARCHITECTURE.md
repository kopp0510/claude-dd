# claude-dd 架構 — Portable Claude Code Profile

> 本文件描述現行架構（2026-08-04 重寫，取代舊多階段 DD Pipeline 版本；
> 舊版流程圖、agent/命令表與對應實作均見 git 歷史）。

## 定位

這個 repo 有兩個目標：

1. **跨機恢復**：換電腦時 `git clone` + 一支腳本，完整重建 `~/.claude/` 的
   skills / agents / commands / scripts / output-styles / 全域 CLAUDE.md。
   注意：全新機器上全域 CLAUDE.md 那步是詢問制且**預設不安裝**（`[y/N]` 預設 N，
   非互動同樣採 N）— 要一次到位須帶 `--force` 或互動時答 `y`。
2. **分享用法**：別人 clone 後跑同一支腳本，就能取得同一套工作法
   （8 步開發迴圈 + CLAUDE.md gate + 使用率盤點後的精選元件）。

兩個目標共用**同一條安裝路線**（曾評估 plugin marketplace 分發，因無法交付
全域 CLAUDE.md 與 gate、只能給元件子集而不採用，維持單一路線；見 git 歷史）。

設計約束由此而來：**冪等**（重跑結果一致）、**跨平台**（macOS bash 3.2 與
ubuntu CI 都要過）、**不塞二進制 / 不加 runtime 依賴**（只用 bash + jq 或
python3 擇一）、**設定與狀態分離**（repo 只放設定，執行期產物不進版控）。

## 三層架構

```
┌────────────────────────────────────────────────────────┐
│  claude-dd repo（source of truth，git 版控）             │
│  skills/  agents/  commands/  templates/  scripts/      │
│  output-styles/                                         │
│  diagrams/（成品 GIF）  diagrams/src/（產生器）           │
└───────────────────────┬────────────────────────────────┘
                        │  ./install-dd-pipeline.sh
                        │  （依部署清單複製，非 symlink）
                        ▼
┌────────────────────────────────────────────────────────┐
│  ~/.claude/（部署目標，可隨時由 repo 重建）               │
│  skills/  agents/  commands/  scripts/  output-styles/  │
│  workflows/（skill 附帶的 Workflow 腳本）                │
│  CLAUDE.md（全域，互動比對安裝）  settings.json（plugin） │
│  backups/pre-install-*/（覆蓋前自動備份）                │
└───────────────────────┬────────────────────────────────┘
                        │  /dd-init（逐專案蓋章）
                        ▼
┌────────────────────────────────────────────────────────┐
│  各專案（專案 CLAUDE.md + pre-commit gate*）             │
└────────────────────────────────────────────────────────┘
```

\* gate 掛載點：`.git/hooks/pre-commit`；專案設有 `git config core.hooksPath` 時
git 會忽略 `.git/hooks/`，`/dd-init` 改掛到該目錄下的 `pre-commit`（本 repo 自身即此情況）。
pre-commit 套件、lefthook 管理 hook 的專案不改它們產生的檔，改給設定片段；husky v9 掛 `.husky/pre-commit`。

修改一律改 repo 再重新部署；直接改 `~/.claude/` 的 skills / agents / commands /
scripts / output-styles / workflows 會在下次安裝時被覆蓋（覆蓋前自動備份到 `~/.claude/backups/`）。
**全域 CLAUDE.md 是例外**：不帶 `--force` 時互動選單預設 `k)` 保留本地版本，
本地改動不會被覆蓋；帶 `--force` 才直接覆蓋（同樣先備份）。

## 安裝腳本（install-dd-pipeline.sh）

7 個編號步驟（`1/7`…`7/7`）：環境檢查 → Skills → Agents → MCP 檢查 →
官方 Plugins → Commands → 全域 CLAUDE.md（互動比對；`--force` 直接覆蓋）。
另有三個不佔編號的步驟：hook 路徑驗證（「前置」，在 Skills 之前）、
輔助腳本部署與 output style 部署（兩個「附加步驟」，依序在 Commands 之後、全域 CLAUDE.md 之前）。

行為保證：

- **冪等**：所有部署點（skills / agents / commands / scripts / output-styles / 全域 CLAUDE.md）
  內容相同報「已是最新」不重寫（含 `--force`）；重跑不產生備份。
- **非互動安全**：無 TTY（CI、`curl | bash`）時互動詢問一律採預設值，
  不會中止；破壞性操作（`--uninstall`）預設取消，自動化用 `--yes`。
- **失敗不半套**：JSON 讀寫失敗（settings.json 損毀等）警告後跳過該項，
  不在 `set -e` 下炸掉整個安裝；JSON 就地改寫保留 inode / symlink / 權限
  （`jq_inplace` / `py_inplace` / `json_edit`，jq 優先、python3 後備）。空檔、只有空白、內容不是「剛好一個物件」也算失敗、不改檔；
  plugin 先登記（`installed_plugins.json`）、再啟用（`settings.json`），登記失敗就不啟用。
  jq 與 python3 兩條路徑在 `tests/test-install.sh` T2 列的那幾類輸入上結論相同（沒列的類別沒有保證）。
- **`--check` 看得出部署版過期（只限 skills、agents）**：這兩段除了看在不在，還跟 repo 這份比內容（skill 用 `diff -rq`、agent 用 `cmp -s`，
  與安裝本身相同），不同就在那一行標「與 repo 不同」，比不了（部署的檔讀不到）標「無法比對」；只提示、不改檔、不影響結束碼。commands、scripts、output styles、`~/.claude/workflows/` 的 Workflow 腳本、全域 CLAUDE.md 不比。
- **可回復**：覆蓋差異檔前備份到 `~/.claude/backups/pre-install-<時間>/`，
  完成訊息顯示位置；清掉舊版留下的指令檔之前也先備份；目標是指向檔案的 symlink 時，備份的是它指到的內容；
  `--uninstall` 只移除本 repo 部署過的檔案（含 skill 放進 `~/.claude/workflows/` 的腳本），另外會取消登記 `OFFICIAL_PLUGINS` 列的官方 plugin（不管當初是誰裝的）；
  安裝時被換掉的同名檔不會放回去，只在備份裡。`settings.json` 與 `installed_plugins.json` 是就地改寫、不備份。

下面兩段 2026-11-16 從根目錄 CLAUDE.md 搬來；第二段與上面「`--check` 看得出部署版過期」那條講同一件事，改的時候兩處一起改。

環境檢查（步驟 1 / `--check`）除必要工具外含**可選項 ffmpeg**：tech-diagram-gif 的
GIF 匯出用，缺少時警示並附安裝指令（brew / apt），該 skill 退化交付 SVG。
只偵測提示、不代裝系統套件。最後一行報**自動壓縮視窗**有沒有設（`autocompact_state`，讀 `~/.claude/settings.json`
最上層與 `modelSettings` 的 `autoCompactWindow`、以及這個 shell 的 `CLAUDE_CODE_AUTO_COMPACT_WINDOW`）：只提示、不改檔、不影響結束碼。
只讀這一個設定檔，專案層等其他設定檔不讀，所以「都沒設」那一行印的是「沒有有效的設定（其他設定檔沒查）」，不寫成確定沒設。
印出的句子只寫官方文件原文撐得住的說法（出處在 `docs/designs/2026-11-15-speed-cost-design.md` 的 F15），「幾萬才壓縮」這類數字不進安裝輸出。
自動壓縮視窗前一行報 **AGENTS.md 載入設定**（`agents_md_state`，讀 `~/.claude/settings.json` 的 `pluginConfigs` 底下 `cc-plugin-agents-md@builtin` 與舊 ID `agents-md@builtin` 的 `options.instructionFiles`）：
只提示、不改檔、不影響結束碼；預設值不是錯，沒設時不印 ⚠，只講預設下有 `CLAUDE.md`、`.claude/CLAUDE.md` 或 `CLAUDE.local.md` 就不讀 `AGENTS.md`、要兩種都讀怎麼設。
Claude Code 也讀 `--settings` 檔與 managed settings，這裡不讀，所以沒設那一行寫「其他設定檔沒查」。兩個 ID 的值不同時印「無從判定」（官方文件沒寫誰贏）。
出處是官方文件 https://code.claude.com/docs/en/memory.md 的「Choose which instruction files load」（2026-11-26 讀的）。jq 與 python3 兩條路徑由 `tests/test-install.sh` T2 的 `agents` 那幾列守，印出的那一行由 T12 守。

`--check` 的 skills、agents 兩段除了看在不在，還比內容（比法跟安裝本身一樣：skill 用 `diff -rq`、agent 用 `cmp -s`）：部署版與 repo 這份不同，
那一行印「已安裝（與 repo 不同，重跑安裝會更新）」、段尾多一行計數；只提示、不改檔、不影響結束碼（`tests/test-install.sh` 的 T11）。
`diff`／`cmp` 回 2 以上（例如部署的檔讀不到）另外印「無法比對」，不併進「不同」：那時重跑安裝會在覆蓋前的備份那一步失敗（2026-11-15 沙盒實跑 rc=1）。
內容比對只有這兩段有：commands、scripts（gate 住在這層）、output styles、全域 CLAUDE.md 過期了 `--check` 看不出來。

## 部署清單（使用率盤點制）

依全 transcript 使用率盤點，repo 只保留有實證使用紀錄的元件並全數預設部署
（清單 = 腳本頂部的部署陣列：`PROMOTED_*` 的 13 個 promoted Skills、4 個 promoted Agents，加上 dd-init、dd-stop 兩個指令，以及 `DD_OUTPUT_STYLES` 的 `adhd.md`；
2026-08-04 盤點留存 9 skills，2026-08-10 新增自製 tech-diagram-gif（實證來源為當次對話的完整管線驗證），2026-09-30 新增只有 hook 的 gate-guard ——
它不是「用過才收」的 skill，是補 gate 被 `--no-verify` 繞過的洞；2026-10-23 新增自製 plan-review，
實證來源為 `docs/designs/2026-10-23-裁決審查-design.md` S1 驗收的實跑；2026-10-29 新增 ADHD output style，
實證來源為 `docs/measurements/2026-10-29-adhd-style/` 的行為驗收實跑（2026-11-17 加長度上限，實測在 `docs/measurements/2026-11-16-adhd-length/`）；2026-10-30 新增自製 dd-loop，
內容是從全域 §3.9 原文搬出的迴圈做法細則，實證來源為 `docs/measurements/2026-10-30-dd-loop-trigger/` 的觸發實測；2026-11-14 收編 vendored security-audit（user-invoked），
實證來源為 `docs/measurements/2026-11-14-security-audit-trial/` 的試跑；2026-11-15 `review` skill 與它包的 `workflow-review` 命名空間指令退場 ——
後者沒有隨附 LICENSE、查不出上游，前者只是包它的一層，取回與清理見 `UPGRADING.md`「已退場的元件」；2026-11-17 新增 `/dd-stop` 指令與它呼叫的 `scripts/dd-stop.sh`（暫停與恢復迴圈與 gate），
起因是使用者要一個開關，腳本那一半的依據是 `tests/test-dd-stop.sh`，模型那一半的實測在 `docs/measurements/2026-11-17-dd-stop/`）。
零使用的 misc 桶與 deprecated 桶已於 2026-08-04 刪除，git 歷史可回溯。

目的：控制每個 session 的 context 稅（skill 清單載入 system prompt 有
預算上限）；需要時自 git 歷史取回並加回陣列即可重新部署。

## 核心工作法：8 步開發迴圈

```
實作+測試 → commit → code-simplifier → code-review → 再測 → commit → 沉澱 → 評分&修正
```

步驟 7「沉澱」可跳過（本輪沒學到就跳），且會先列建議等使用者同意才寫檔；
它與下方 gate 強制的文件同步是兩件事。

定義於 `templates/global/CLAUDE.md` §3.9，專案具體版由 `/dd-init` 蓋章。
配套：巢狀 CLAUDE.md 堆疊維護，由 **pre-commit gate**
（`scripts/check-claude-md.sh`）強制 — 改碼目錄缺 CLAUDE.md 或未同批更新
即擋 commit；檢查點 commit 逃生口 `SKIP_DOC_CHECK=1`，但 SKIP 不是豁免：
段落起點以來跳過、還沒補 CLAUDE.md 的目錄，之後的正常 commit 一樣擋。
`/dd-stop on` 可以把整個 gate 與迴圈的步驟 3–8 暫停（`git config --local dd.stopped true` 加上 `CLAUDE.local.md` 裡的聲明），一樣不是豁免：暫停期間欠的照記，`/dd-stop off` 之後照追。
記憶檔名可設（`git config --local dd.docfile <檔名>`，預設 `CLAUDE.md`、只讀 local、不收程式碼檔名），
給只准放特定檔名的 repo 用；三處使用點與驗證規則見 `scripts/CLAUDE.md`。迴圈步驟 8 算範圍時也照這個檔名（`skills/dd-loop/SKILL.md`「步驟 8：先算範圍」）。
設成 `AGENTS.md` 又有 `CLAUDE.md`／`CLAUDE.local.md` 時要另設 Claude Code 的 Project instructions 才會讀到它，環境檢查會報那個值（見「安裝腳本」一節）。

要跨好幾段的工作由 `task-planner` 拆成段落（一段一圈）與小任務（只走步驟 1、2，
全部 commit 完，整段才跑 3–8），進度表寫進專案 `docs/designs/` 的設計文件，換 session 照表接手。

本 repo 自身也掛同一個 gate（dogfood），啟用方式見根目錄 CLAUDE.md
「開發本 repo」一節。同一支 hook 在呼叫 gate 之前先查根目錄 CLAUDE.md 的大小上限（2026-11-16 加的，
只有本 repo 有、不部署），說明在 `scripts/githooks/CLAUDE.md`。

gate 怎麼掛、SKIP 怎麼算（這段 2026-11-16 從根目錄 CLAUDE.md 搬來，與上面「配套：」那段講同一件事，改的時候兩段一起改）：

搭配巢狀 CLAUDE.md 堆疊維護（依賴 `claude-md-management` plugin，安裝腳本管理），
並由 **pre-commit gate 強制**（block 版）：`scripts/check-claude-md.sh` 部署到
`~/.claude/scripts/`，`/dd-init` 掛進專案 `.git/hooks/pre-commit`（專案設有
`core.hooksPath` 時改掛該目錄，見根目錄 CLAUDE.md「開發本 repo」）— 改碼目錄缺
CLAUDE.md 或未同批更新即擋 commit；檢查點 commit 逃生口 `SKIP_DOC_CHECK=1`。
SKIP 不是豁免：段落起點以來跳過、還沒補 CLAUDE.md 的目錄，之後的正常 commit
（就算沒改程式碼）一樣擋；細節見 `scripts/CLAUDE.md`。
`/dd-stop on` 暫停期間 gate 放行並記帳、`--start-segment` 不記新起點，`/dd-stop off` 之後照追（`scripts/CLAUDE.md` 的「暫停旗標」條目）。

## CI 防線（.github/workflows/ci.yml）

| 檢查 | 防什麼 |
|---|---|
| bash -n（安裝腳本）+ shellcheck（warning 級，14 支腳本） | 語法與常見 bash 陷阱 |
| `--help` smoke test | 腳本連起碼的執行都掛掉 |
| Skill hook 路徑驗證（`validate_skill_hooks`） | vendored skill 帶相對路徑 hook 混進部署 |
| tech-diagram-gif 幾何閘門自我測試（`test-verify-geometry.py`） | 檢查腳本自己壞掉而不自知 —— 全判通過（漏檢）與全判失敗（假陽性）外觀上都像正常結果 |
| error-capture hook 行為測試（`test-error-capture.sh`） | 逐行比對的語意迴歸（exclusion 一票否決、只讀 stderr、回報最後一行、Context 空白或截斷、jq/python3 單分支）—— 這類失效都是零輸出 exit 0，shellcheck 驗不出來。另守大輸出效能：每個案例限時 5 秒，bash 3.2 的超線性字串替換會被砍掉（只在 `bash32` job 有牙）。pattern／exclusion 清單只有情境用到的那幾項受保護，非系統性涵蓋 |
| gate-guard hook 行為測試（`test-guard-no-verify.sh`） | 該擋的 `git commit --no-verify`／`-n`／`core.hooksPath` 沒擋（零輸出 exit 0，跟「沒人繞過」長得一樣），或誤擋 `git config core.hooksPath`、`git log -n`、訊息內文的 `-n`；jq 與 python3 兩條分支都跑 |
| 陣列 ↔ 目錄一致性（`ALL_*` 四組 + `DD_SCRIPTS ↔ scripts/*.sh` + `DD_OUTPUT_STYLES ↔ output-styles/*.md`） | 陣列漏列 / 目錄改名未同步 / 新腳本或新風格沒進部署清單 |
| 數字宣稱 ↔ 陣列（README 英/繁中兩份 + 根目錄 CLAUDE.md + **本文件**） | 文件數字過期。本文件涵蓋元件數、安裝編號步驟數、shellcheck 腳本數 |
| CHANGELOG 已發布區塊不可改動（三道：逐 `## <x.y.z>` 區塊比對最新 `v*` tag、尾段逐字相同、未發布區塊必須存在） | 新條目被寫進已發布的版本區塊 —— `git diff` 看起來正常、其他檢查全綠，發版時會被算進錯的版本（2026-10-05 踩過：插入腳本索引差一位，兩條本輪變更進了 `## 1.2.0`）。需要 `fetch-depth: 0`，shallow clone 一個 tag 都沒有，抓不到 tag 時這個 step 直接失敗、不靜默放過 |
| 安裝 flag 三方對照（case 分支 ↔ `--help` ↔ 兩份 README） | flag 名稱三方漂移（只驗名稱，語意描述仍手動維護） |
| §7.2 觸發目標部署驗證（含抓不到與漏反引號兩道護欄） | 全域模板指向未部署元件；章節重編號或某列漏反引號讓這道檢查靜默失效 |
| 迴圈步數四方一致（模板 §3.9 ↔ 蓋章版 ↔ 兩份 README ↔ 版本標記） | 編號清單的步數漂移；另驗 `dd-loop-rev` 的標記格式、檔內唯一性，以及舊版判定線（dd-init.md 與 UPGRADING.md 各一處）寫的 rev 等於現行 rev —— 那兩行不含 `dd-loop-rev` 字串，唯一性檢查看不到。錨在分支標籤而非措辭，改寫句子不會讓它失效 |
| dd-init 蓋章區塊改了就要跳 dd-loop-rev（以最新 `v*` tag 為基準） | 改了蓋章區塊卻沒跳 rev（或 rev 變小）—— 已蓋章的專案跑 `/dd-init` 會被告知「已是現行版」而拿不到修正，不報錯；區塊外 ````markdown 圍起來的 React 片段也一起比；比對前先把區塊裡的 rev 號碼換掉，抓不到區塊、區塊第一行不是 `## 開發流程`、或抓不到 rev 標記時紅燈而不是放過。只是下限：發版後已跳過一次，再改沒跳擋不到 |
| 部署內容裡的 `~/.claude/` 路徑要指得到東西（scripts／tests／commands／skills／agents／output-styles／templates） | 指向只有作者本機才有的檔（例如 `~/.claude/rules/<本機檔>`）的死指標：第一層不是本 repo 部署的目錄、也不是 Claude Code 自己的就紅燈；部署目錄則部署後要真的有（repo 有那個檔，且不是 `scripts/` 第一層以外、`output-styles/` 非 `.md`、`commands/` 第一層非 `dd-*.md`、命名空間 `README.md` 這幾類不部署的）。`projects/`、`plugins/` 與含 `<` `*` `{` `$` `...` 的佔位寫法只驗第一層；路徑字元不列舉 ASCII（中文檔名不會被截斷成目錄本身）；零命中時紅燈而不是放過 |
| 現行蓋章區塊的每一行都在升級清單裡（`commands/dd-init.md` 區塊與區塊外的 React 片段 ↔ `scripts/dd-init-upgrade.sh --list`） | 改了蓋章區塊卻沒更新升級腳本的清單 —— 下次升級時改過的行被當成專案自己的內容留下、新舊並存，不報錯。抽到空區塊、第一行不是 `## 開發流程`、沒有以 `## CLAUDE.md 維護` 的內容結尾（被第 0 欄的 ``` 截斷）時紅燈而不是放過 |
| 迴圈步數第五方（安裝腳本輸出字串 ↔ 一行式箭頭摘要） | 四方看不到的非編號文案漂移 |
| 根目錄 CLAUDE.md 大小上限（`scripts/githooks/claude-md-size.sh`；上限取自最新 `v*` tag 那一版的 `scripts/githooks/claude-md-max-bytes`，那個 tag 還沒有這個檔時取自這次 push 的那一份） | 根目錄 CLAUDE.md 超過上限。pre-commit 跑的是同一支腳本，這一步補它擋不到的：`--no-verify`、沒設 `core.hooksPath` 的 clone、cherry-pick／merge／rebase 這類不經過 pre-commit 的 commit（清單在 `scripts/githooks/CLAUDE.md`「繞得過的路」）。先查有沒有 `v*` tag —— shallow clone 不帶 tag，上限會變成這次 push 自己寫的數字 |
| gate 情境測試（`tests/test-gate.sh`：段落起點、SKIP 欠帳、暫停旗標 `dd.stopped`；檔尾另測本 repo 自用的 `scripts/githooks/pre-commit` 與根目錄 CLAUDE.md 大小上限） | SKIP 跳過的目錄之後被放過；暫停期間改過的目錄恢復後沒被追討、或沒暫停的 repo 被當成暫停；中文、根目錄路徑漏查；大小上限 `--staged` 那一種（pre-commit 跑的；「根目錄 CLAUDE.md 大小上限」那一步只跑不帶參數的）壞掉，或在 bash 3.2 上行為不同 |
| dd-init 升級分類腳本情境測試（`tests/test-dd-init-upgrade.sh`：fixture 從 v1.6.12、v1.6.4、b1227f7、v1.1.0 抽各版蓋章區塊並插入在地內容） | 升級時把專案自己加的內容刪掉或放錯步驟；舊範本行沒清乾淨；標記變兩個；`--apply` 跟著 symlink 寫到專案外。要 `fetch-depth: 0`（兩個 job 都設了） |
| dd-stop 腳本情境測試（`tests/test-dd-stop.sh`：拋棄式 repo 配 repo 裡真的 gate） | `/dd-stop on` 之後旗標或聲明少一半；`off` 沒把 `CLAUDE.local.md` 還原成原樣（多留標記段、刪掉使用者本來就有的檔、把兩行黏在一起）；寫進 symlink 指到的檔或已進版控的檔；暫停期間欠下的 CLAUDE.md 在 `off` 時沒列出來，或起點檔壞掉時印成「沒有要補的」 |
| Sandbox 端到端非互動安裝（`tests/test-install.sh`） | 只有執行期才會出現的安裝 bug；jq 與 python3 兩條路徑對同一份設定檔結論不同；覆蓋或清除前沒備份（含 symlink 目標）；plugin 登記寫錯或移除不乾淨；完成訊息把沒做的講成做了；`--check` 把過期的 skill、agent 印成「已安裝」。互動選單測不到 |
| macOS `/bin/bash` 3.2 行為測試（`bash32` job：error-capture、gate-guard、gate 情境、dd-init 升級分類、dd-stop、安裝端到端） | ubuntu 的 bash 5 驗不到的 3.2 不相容（`${x,,}`、`declare -A`、`mapfile`…）。先確認 `/bin/bash` 真的是 3.2，否則直接失敗。這類錯誤常常只印一行、結果照舊，所以 gate-guard 測試看 hook 的 stderr、gate 情境測試比對輸出裡的 shell 錯誤；error-capture 與安裝測試靠 `set -e` 的非 0 中止。公開 repo 的 macOS runner 不計費 |

> 這張表是 CI 覆蓋範圍的單一入口，**新增 CI step 時要同步補一列**（沒有任何檢查會擋它過期）。

CI 直接 `source` 安裝腳本取用陣列（腳本尾端有 source guard）。

上表「迴圈步數四方一致」「迴圈步數第五方」兩列的補充（這段 2026-11-16 從根目錄 CLAUDE.md 搬來）：

**迴圈步數**已有 CI 兩道防線。**四方一致**（全域模板 §3.9 ↔ `/dd-init` 蓋章版 ↔
兩份 README 清單 ↔ `dd-loop-version` 標記）只數**編號清單**；**第五方**（2026-09-04 補）
管它看不到的兩類使用者可見文案 — ①安裝腳本印出的「N 步開發迴圈」（排除註解行，
那裡是有日期的歷史敘述）②一行式箭頭摘要（合併續行後，箭頭 ≥3 且同時含 commit
與 review 才認定；CHANGELOG／UPGRADING 為歷史敘述故排除）。兩次踩雷都是靜默失效
不報錯：2026-08-31 迴圈 6→7→8 時標記停在 `6step`（舊專案跑 `/dd-init` 會被誤判為
最新）、README 清單漏補一項；2026-09-04 在第五方範圍內抓到 9 處殘留，其中
本檔那處是人工逐檔翻完仍漏掉、靠檢查腳本才抓到的

## 授權

Root MIT（LICENSE）。vendored 內容各自附上游授權
（`skills/writing-great-skills/LICENSE.txt`、`skills/frontend-design/LICENSE.txt`（Apache-2.0，有歸屬要求）、
`skills/tech-diagram-gif/LICENSE.txt`、`skills/self-improving-agent/LICENSE`、`skills/security-audit/LICENSE.txt`（cloudflare/security-audit-skill，MIT）、`output-styles/LICENSE.txt`（i-have-adhd，MIT，只借規則，逐節去向見該檔）、
`agents/LICENSE.txt`（anthropics/claude-plugins-official，Apache-2.0：`code-simplifier.md` 與官方檔只差 model 與一行改動說明、`code-reviewer.md` 是改過的檔，比對結果見該檔）），
收編規則見根目錄 CLAUDE.md「第三方 Skill / Agent 收編檢查清單」。
原本有一個例外 `commands/workflow-review/`（第三方，`e5137e4` 收編，未隨附 LICENSE、上游 repo 從未記錄，不符收編檢查清單第 1 項）：
查不出上游就不能編一個授權上去，2026-11-15 退場。
**新增 vendored 元件時，這裡與兩份 README 的授權段落要同批更新**（沒有任何 CI 檢查會擋）。
