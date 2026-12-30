# claude-dd 架構 — Portable Claude Code Profile

> 本文件描述現行架構（2026-08-04 重寫，取代舊多階段 DD Pipeline 版本；
> 舊版流程圖、agent/命令表與對應實作均見 git 歷史）。

## 定位

這個 repo 有兩個目標：

1. **跨機恢復**：換電腦時 `git clone` + 一支腳本，完整重建 `~/.claude/` 的
   skills / agents / commands / scripts / output-styles / rules / 全域 CLAUDE.md。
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
│  output-styles/  rules/                                 │
│  diagrams/（成品 GIF）  diagrams/src/（產生器）           │
└───────────────────────┬────────────────────────────────┘
                        │  ./install-dd-pipeline.sh
                        │  （依部署清單複製，非 symlink）
                        ▼
┌────────────────────────────────────────────────────────┐
│  ~/.claude/（部署目標，可隨時由 repo 重建）               │
│  skills/  agents/  commands/  scripts/  output-styles/  │
│  rules/（使用者層規則，每個專案都載入）                  │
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
scripts / output-styles / rules / workflows 會在下次安裝時被覆蓋（覆蓋前自動備份到 `~/.claude/backups/`）。
**全域 CLAUDE.md 是例外**：不帶 `--force` 時互動選單預設 `k)` 保留本地版本，
本地改動不會被覆蓋；帶 `--force` 才直接覆蓋（同樣先備份）。

## 安裝腳本（install-dd-pipeline.sh）

7 個編號步驟（`1/7`…`7/7`）：環境檢查 → Skills → Agents → MCP 檢查 →
官方 Plugins → Commands → 全域 CLAUDE.md（互動比對；`--force` 直接覆蓋）。
另有不佔編號的步驟：hook 路徑驗證（「前置」，在 Skills 之前），以及
輔助腳本部署、output style 部署、使用者層規則部署（「附加步驟」，依序在 Commands 之後、全域 CLAUDE.md 之前）。

行為保證：

- **冪等**：所有部署點（skills / agents / commands / scripts / output-styles / rules / 全域 CLAUDE.md）
  內容相同報「已是最新」不重寫（含 `--force`）；重跑不產生備份。
- **非互動安全**：無 TTY（CI、`curl | bash`）時互動詢問一律採預設值，
  不會中止；破壞性操作（`--uninstall`）預設取消，自動化用 `--yes`。
- **失敗不半套**：JSON 讀寫失敗（settings.json 損毀等）警告後跳過該項，
  不在 `set -e` 下炸掉整個安裝；JSON 就地改寫保留 inode / symlink / 權限
  （`jq_inplace` / `py_inplace` / `json_edit`，jq 優先、python3 後備）。空檔、只有空白、內容不是「剛好一個物件」也算失敗、不改檔；
  plugin 先登記（`installed_plugins.json`）、再啟用（`settings.json`），登記失敗就不啟用。
  jq 與 python3 兩條路徑在 `tests/test-install.sh` T2 列的那幾類輸入上結論相同（沒列的類別沒有保證）。
- **`--check` 看得出部署版過期（只限 skills、agents）**：這兩段除了看在不在，還跟 repo 這份比內容（skill 用 `diff -rq`、agent 用 `cmp -s`，
  與安裝本身相同），不同就在那一行標「與 repo 不同」，比不了（部署的檔讀不到）標「無法比對」；只提示、不改檔、不影響結束碼。commands、scripts、output styles、rules、`~/.claude/workflows/` 的 Workflow 腳本、全域 CLAUDE.md 不比。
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
內容比對只有這兩段有：commands、scripts（gate 住在這層）、output styles、rules、全域 CLAUDE.md 過期了 `--check` 看不出來。

### 安裝會改到什麼

這一節與下面三節（`--uninstall` 留下什麼、可選的前置需求、MCP 檢查）2026-11-30 從兩份 README 搬來，README 只留最要緊的幾條警告並連到這裡；改這幾節時看一下 README 那幾條還對不對。

不編號的附加步驟：步驟 2 結尾另把 `plan-review` 與 `dd-loop`（迴圈步驟 8）附帶的 Workflow 腳本複製到 `~/.claude/workflows/`（Workflow 工具只從那裡用 `name` 叫得到）；步驟 2 之前檢查每個 skill 的 `hooks.json` 指令路徑（有相對路徑就中止），步驟 6、7 之間部署 `check-claude-md.sh`（gate 本體）、`dd-init-upgrade.sh`（`/dd-init` 升級舊蓋章區塊時分出範本行與自己加的內容）、`dd-stop.sh`（`/dd-stop` 的本體）與 `dd-agents-md.sh`（`/dd-agents` 的本體）到 `~/.claude/scripts/`、`adhd.md`（ADHD 回覆風格）到 `~/.claude/output-styles/`、`api-design.md`（API 格式規則）與 `db-migration.md`（資料庫改結構的規則）到 `~/.claude/rules/`。

跑之前值得先知道的事：

- **同名的檔會被換掉，帶不帶 `--force` 都一樣。** `~/.claude/` 底下已經有跟這個 repo 同名、內容不同的 skill、agent、指令、腳本、輸出風格、規則或 skill 附帶的 Workflow 腳本（`~/.claude/workflows/<skill>.<檔名>.workflow.js`）時，會換成 repo 的版本；舊的先備份到 `~/.claude/backups/pre-install-<時間>/`，結束時印出位置。安裝也會刪掉舊版這個 repo 部署過的指令檔（`~/.claude/commands/` 底下的 `dd-help.md`、`dd-docs.md`、`dd-revise.md`、`dd-status.md`），同樣先備份；你自己剛好有同名的檔也會被刪。`dd-stop.md` 以前也是其中一個，現在這個名字是新的 `/dd-stop`：舊的那份會被換成新版（先備份）。`--force` 多做的是全域 `CLAUDE.md`：不問直接覆蓋。
- **兩個設定檔是就地改寫、不備份**：`~/.claude/settings.json` 的 `enabledPlugins`，以及 `~/.claude/plugins/installed_plugins.json` 裡兩個官方 plugin 的登記。只改這幾個鍵，但整個檔會重新輸出，排版可能跟原本不同。
- **全域模板會改變 Claude 用的語言。** 模板一旦寫入（全新機器在第 7 步答 `y`；本機已有不同版本時選 `o`，或選 `s` 之後答 `y`；或帶 `--force`），它要求 Claude 用繁體中文回覆，commit 訊息也用繁體中文（專案另有規定時照專案）。`/dd-init` 也會用一筆中文訊息的 commit 把它的改動送進你的專案。
- **有兩個 hook 會變成全域的**，因為它們跟著 skill 一起裝：`gate-guard`（每次 Bash 呼叫之前；它要靠 `jq` 或 `python3` 讀出指令，兩個都沒裝時一律放行；見 README「CLAUDE.md 維護規則」）與 `self-improving-agent` 的錯誤擷取（每次 Bash 呼叫之後 —— 它比對的是指令輸出的文字、不是結束碼，所以成功的指令只要印了 `error:` 或 `failed`，也會被插一段提醒進對話）。
- **Claude 會自己刪它開的 git worktree。** 模板寫入後，§5.2 要 Claude 在回報之前，自己移除它開的 worktree 目錄（你叫它開的也算），不先問，你說要留才留 —— 模板就算你對這一種刪除的事先同意。subagent 有改動而留下的 worktree，等成果收進來（merge、cherry-pick 或你說不要）才清。worktree 裡還有還沒 commit 的改動、或只存在那裡的被 ignore 檔（例如改過的 `.env`）時會先問；分支照 §5.3 不刪（你明確要求才刪）。
- **每個專案都會多兩份短規則。** `~/.claude/rules/api-design.md`（API 格式，約 20 行）與 `~/.claude/rules/db-migration.md`（資料庫改結構，6 行）都不帶 `paths:`，每個專案的每個 session 都會載入，不寫 API、沒有資料庫的專案也一樣。`db-migration.md` 的第一句是「專案已有自己的 migration 規範時照專案的」。下面講 `api-design.md`：它的第一條是「專案已有自己的 API 格式就照專案的」：使用者層與專案層的規則衝突時，官方文件沒有規定誰優先，所以這個優先順序寫在規則檔本身。只想在碰到 API 檔時才載入，就在檔頭加 `paths:` frontmatter（例如 `"**/api/**"`）；代價是全新專案寫第一支 API 檔時規則還沒載入（`docs/measurements/2026-12-10-user-rules-probe.md`）。直接改 `~/.claude/rules/` 那份會在下次安裝時被換回 repo 版（先備份）。
- **在哪些環境跑過**：CI 在 `ubuntu-latest` 與 `macos-latest`（系統的 `/bin/bash` 3.2）上跑測試。Windows 沒有測過。Claude Code 比 2.1.154 舊時安裝腳本會警告、照樣繼續。
- **裝了全域模板，就算同意 Claude 用 Workflow 工具派 agent**（迴圈步驟 4、8 與 plan-review）：全域模板 §7.4 有一句使用者同意的話。不同意就在互動比對時選 `k`、不要用 `--force` 更新，並刪掉那句；沒有那句、或 Workflow 不能用時，Claude 退回用 Agent 工具派，並告訴你走了退路。

### --uninstall 留下什麼

`--uninstall` 移除這個 repo 部署的 skill、agent、指令、腳本、輸出風格與規則（`~/.claude/rules/` 裡你自己的規則不動），跟著 skill 一起裝的兩個全域 hook 與放進 `~/.claude/workflows/` 的 Workflow 腳本也一併移除。它只認現行的部署清單：這個 repo 後來退場的元件（`review` skill 與 `workflow-review` 指令）會留在原地，重跑安裝與 `--uninstall` 都不會清，手動清理見 [UPGRADING.md](UPGRADING.md)。另外它會把 claude-md-management 與 skill-creator 從 `settings.json` 的 `enabledPlugins` 與 `installed_plugins.json` 拿掉，就算是你在裝這個 repo 之前自己裝的也一樣；其他 plugin 不動。（這一步要有 `jq` 或 `python3`、而且檔案解析得了，否則只印出要你手動移除什麼。）

它留下什麼、留下之後會怎樣：

- **你的全域 `CLAUDE.md`** 不動。如果那份就是這個 repo 的模板，它仍然要求 Claude 跑迴圈（呼叫 `dd-loop` skill、執行 `~/.claude/scripts/check-claude-md.sh`），而這兩樣已經被移除了。請自己換掉或刪掉它。
- **`~/.claude/backups/`** 留著。安裝時被換掉的檔不會放回去，只在這裡面。
- **`/dd-init` 放進各專案的東西**留著：蓋章區塊與 pre-commit hook。v1.3.0 起的 `/dd-init` 掛的 hook，找不到 gate 腳本時只印警告、放行那次 commit。更早的寫法（單獨一行 `"$HOME/.claude/scripts/check-claude-md.sh" || exit 1`），或你自己在 hook 裡呼叫 gate、非 0 就失敗的寫法，會讓每次 commit 都失敗，要把那一行拿掉才行。

### 可選的前置需求

ffmpeg、自動壓縮視窗、`AGENTS.md` 載入設定見上面環境檢查那段；自動壓縮視窗為什麼要設見「要花多少」一節。

- **`jq` 或 `python3`（擇一）** — 軟性依賴。兩者皆缺時 plugin 步驟整步跳過、MCP 檢查退化成字串比對，而安裝照樣成功
- 可選：給 `/security-audit` 用的 OS 層沙盒（上游要求它斷外網、只給白名單環境變數、限制資源、只准寫指定的 scratch 路徑）。沒有它時 full audit 不執行目標程式碼，要實跑才能確認的線索停在 `needs_validation`。Claude Code 自帶的 sandbox 能不能滿足這四項沒驗證

### MCP 檢查

安裝腳本只檢查不安裝，且會**區分設定範圍**：設在 `~/.claude.json` 根層 `mcpServers`
（官方 scope 名稱 `user`，所有專案可用）才顯示 ✅；只設在個別專案下（官方 `local`）
標示「僅 N 個專案設定」— 那在其他專案用不到，對「跨機器可攜的工作法」而言等同未安裝。

退化狀態分開回報，讓「無從判定」不會退化成有把握的斷言：

| 情況 | 回報為 |
|---|---|
| `~/.claude.json` 解析失敗（檔案損毀），或內容不是剛好一個物件 | 無法判定 |
| 無 jq 也無 python3，字串比對命中 | 疑似已設定…範圍未知 |
| 無 jq 也無 python3，字串比對未命中 | 未安裝（必要 MCP 另印 ❌） |

最後一列是誠實的但書：字串比對沒命中就報未安裝，但它其實證明不了沒裝。

> **限制**：官方第三種 scope（`project` — 專案根目錄的 `.mcp.json`）不在 `~/.claude.json` 內，
> 本檢查看不到，該情況會低報。要看完整實況以 `claude mcp list` 為準（三種 scope 都會列出）。

安裝 MCP 時建議指定 user scope，才是所有專案可用：

```bash
claude mcp add --scope user context7 -- npx -y @upstash/context7-mcp@latest
```

## 部署清單（使用率盤點制）

依全 transcript 使用率盤點，repo 只保留有實證使用紀錄的元件並全數預設部署
（清單 = 腳本頂部的部署陣列：`PROMOTED_*` 的 14 個 promoted Skills、4 個 promoted Agents，加上 dd-init、dd-stop、dd-agents 三個指令，以及 `DD_OUTPUT_STYLES` 的 `adhd.md`、`DD_RULES` 的 `api-design.md`、`db-migration.md`；
2026-08-04 盤點留存 9 skills，2026-08-10 新增自製 tech-diagram-gif（實證來源為當次對話的完整管線驗證），2026-09-30 新增只有 hook 的 gate-guard ——
它不是「用過才收」的 skill，是補 gate 被 `--no-verify` 繞過的洞；2026-10-23 新增自製 plan-review，
實證來源為 `docs/designs/2026-10-23-裁決審查-design.md` S1 驗收的實跑；2026-10-29 新增 ADHD output style，
實證來源為 `docs/measurements/2026-10-29-adhd-style/` 的行為驗收實跑（2026-11-17 加長度上限，實測在 `docs/measurements/2026-11-16-adhd-length/`）；2026-10-30 新增自製 dd-loop，
內容是從全域 §3.9 原文搬出的迴圈做法細則，實證來源為 `docs/measurements/2026-10-30-dd-loop-trigger/` 的觸發實測；2026-11-14 收編 vendored security-audit（user-invoked），
實證來源為 `docs/measurements/2026-11-14-security-audit-trial/` 的試跑；2026-11-15 `review` skill 與它包的 `workflow-review` 命名空間指令退場 ——
後者沒有隨附 LICENSE、查不出上游，前者只是包它的一層，取回與清理見 `UPGRADING.md`「已退場的元件」；2026-11-17 新增 `/dd-stop` 指令與它呼叫的 `scripts/dd-stop.sh`（暫停與恢復迴圈與 gate），
起因是使用者要一個開關，腳本那一半的依據是 `tests/test-dd-stop.sh`，模型那一半的實測在 `docs/measurements/2026-11-17-dd-stop/`；
2026-12-13 新增 `/dd-agents` 指令與它呼叫的 `scripts/dd-agents-md.sh`（把專案的 CLAUDE.md 轉成 AGENTS.md 加一行 CLAUDE.md），起因是使用者要把記憶檔改成 AGENTS.md、並要一個指令給既有專案轉，
設計在 `docs/designs/2026-12-13-agents-md-design.md`，腳本的依據是 `tests/test-dd-agents.sh`，一行 CLAUDE.md 會不會帶入 AGENTS.md 的實測在 `docs/measurements/2026-12-13-agents-md-stub.md`，指令文字在拋棄式 repo 照做的結果記在 `docs/reviews/2026-12-13-agents-md/S2-judge.md`；
2026-12-10 新增使用者層規則 `rules/api-design.md`，來源是使用者要求（借 ECC api-design 的概念），實證來源為 `docs/measurements/2026-12-10-api-rule/` 的行為驗收實跑；2026-12-13 新增 `rules/db-migration.md`、`api-design.md` 加冪等那一條，來源是使用者交代把 agent-skills 看出來的調整做進來，行為驗收在 `docs/measurements/2026-12-13-idempotency-rule/`；
2026-12-30 新增自製 client-quote（user-invoked），來源是使用者直接要求，依據為 `skills/client-quote/scripts/test_client_quote.py` 與 `docs/measurements/2026-12-30-client-quote-dryrun.md` 的乾跑）。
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
記憶檔名可設（`git config --local dd.docfile <檔名>`，只讀 local、不收程式碼檔名；沒設時根目錄 `CLAUDE.md` 只有一行 `@AGENTS.md` 就認 `AGENTS.md` 並多查同目錄那份一行檔，否則認 `CLAUDE.md`，細節見 `scripts/AGENTS.md`；既有專案用 `/dd-agents` 轉，它呼叫 `scripts/dd-agents-md.sh`），
給只准放特定檔名的 repo 用；三處使用點與驗證規則見 `scripts/AGENTS.md`。迴圈步驟 8 算範圍時也照這個檔名（`skills/dd-loop/SKILL.md`「步驟 8：先算範圍」）。
用 `/dd-agents` 轉過的專案不用改 Claude Code 的設定：每個目錄那份一行的 `CLAUDE.md` 會把同目錄的 `AGENTS.md` 帶進來（限制：那份一行檔要在 session 的工作目錄或它底下；從專案子目錄開的 `claude -p` 實測讀不到上層的 `AGENTS.md`，見 `UPGRADING.md`）。自己把 `dd.docfile` 設成 `AGENTS.md`（沒有那份一行檔）又有 `CLAUDE.md`／`CLAUDE.local.md` 時，才要另設 Claude Code 的 Project instructions（`/config` 設成 `claude-md-and-agents-md`），環境檢查會報那個值（見「安裝腳本」一節）。
記憶檔不是 `CLAUDE.md` 的專案（兩種都算），步驟 7 不用 `revise-claude-md`、步驟 8 不用 `claude-md-improver`（兩個都只找 `CLAUDE.md` 這類檔名），改照 `skills/dd-loop/SKILL.md` 寫的自己做、判準在 `skills/dd-loop/writing.md`。
其他會讀寫記憶檔的元件 2026-12-13 起照同一個解析結果：`/dd-init` 新專案建 `AGENTS.md` 加那份一行檔、已轉換的專案蓋章在 `AGENTS.md`；`task-planner` 的指路句寫進根目錄 `AGENTS.md`；`/dd-stop` 印的檔名照 gate 的 `--docfile`。全域那份仍是 `~/.claude/CLAUDE.md`。

要跨好幾段的工作由 `task-planner` 拆成段落（一段一圈）與小任務（只走步驟 1、2，
全部 commit 完，整段才跑 3–8），進度表寫進專案 `docs/designs/` 的設計文件，換 session 照表接手。

本 repo 自身也掛同一個 gate（dogfood），啟用方式見根目錄 AGENTS.md
「開發本 repo」一節。同一支 hook 在呼叫 gate 之前先查根目錄 AGENTS.md 的大小上限（2026-11-16 加的，
只有本 repo 有、不部署），說明在 `scripts/githooks/AGENTS.md`。

gate 怎麼掛、SKIP 怎麼算（這段 2026-11-16 從根目錄 CLAUDE.md 搬來，與上面「配套：」那段講同一件事，改的時候兩段一起改）：

搭配巢狀 CLAUDE.md 堆疊維護（依賴 `claude-md-management` plugin，安裝腳本管理），
並由 **pre-commit gate 強制**（block 版）：`scripts/check-claude-md.sh` 部署到
`~/.claude/scripts/`，`/dd-init` 掛進專案 `.git/hooks/pre-commit`（專案設有
`core.hooksPath` 時改掛該目錄，見根目錄 AGENTS.md「開發本 repo」）— 改碼目錄缺
CLAUDE.md 或未同批更新即擋 commit；檢查點 commit 逃生口 `SKIP_DOC_CHECK=1`。
SKIP 不是豁免：段落起點以來跳過、還沒補 CLAUDE.md 的目錄，之後的正常 commit
（就算沒改程式碼）一樣擋；細節見 `scripts/AGENTS.md`。
`/dd-stop on` 暫停期間 gate 放行並記帳、`--start-segment` 不記新起點，`/dd-stop off` 之後照追（`scripts/AGENTS.md` 的「暫停旗標」條目）。

## 為什麼要巢狀 CLAUDE.md

gate 要求的是「每個含程式碼的目錄一份 `CLAUDE.md`」，而不是根目錄放一份大的。這是刻意的取捨，而且有代價。

**機制**（依[官方文件](https://code.claude.com/docs/en/memory)）：工作目錄**往上**的 `CLAUDE.md` 會在啟動時全部載入
（"loaded in full at launch"），**子目錄**的則是按需載入 —「當 Claude 讀取該目錄下的檔案時」才進 context。
所有找到的檔案是**串接**而非互相覆蓋，順序由檔案系統根目錄往下，所以離你工作位置最近的那份最後被讀。

**為什麼值得**

- **context 才是稀缺資源。** 官方建議單一 `CLAUDE.md` 控制在 200 行以內，因為「更長的檔案吃更多 context 且降低遵循度」。
  一個 monorepo 不可能用 200 行講完所有子系統。巢狀讓 `src/api/CLAUDE.md` 在 Claude 真的打開 `src/api/` 裡的東西之前，成本是零。
- **`@import` 解決不了這件事。** 這是最直覺的替代方案，但對 context 無效：被匯入的檔案「仍會在啟動時載入並進入 context window」。
  拆成 import 買到的是組織性，不是預算。真正的子目錄檔案才是唯一能延後載入的機制。
- **文件跟著改動走。** 講 API 層的規則就放在 API 層旁邊，那一層改動時比較可能被一起更新 — 這正是 gate 用「同批更新」強制的事。

**代價、已有的對策、以及剩下的風險**

- **文件形式主義。** gate 只驗檔案存在且有被 staged，**驗不到內容是否屬實**。
  *對策*：gate 擋下時印的訊息規定了修復格式（讀完該目錄再寫職責、關鍵檔案、慣例、與上層的關係），全域模板 §3.9 要求寫實際讀到的內容。
  *殘餘*：那是 context 規則不是強制，想敷衍還是過得了；gate 提高的是造假的成本。
- **小改動的摩擦。** 為了一個只想順手改一下的目錄補寫 `CLAUDE.md`，確實是額外成本。
  *對策*：只對程式碼副檔名觸發；檢查點 commit 有 `SKIP_DOC_CHECK=1`，但只是延後，之後的正常 commit 一樣要補。
  *殘餘*：新開一個放程式碼的目錄，第一次 commit 就得寫一份。
- **檔案越多，矛盾越多。** 官方原文：「兩條規則互相牴觸時，Claude 可能任選一條」。
  *對策*：迴圈步驟 8 用 `claude-md-improver` 稽核本輪動過的檔，§3.9 也要求逐層檢查上層。
  *殘餘*：沒有東西會**偵測**矛盾，定期檢視仍是人的責任。
- **巢狀檔撐不過 `/compact`。** 依官方文件，根目錄 `CLAUDE.md` 壓縮後會重新注入，巢狀檔則
  「不會自動重新注入；要等下次 Claude 讀到該子目錄的檔案時才重新載入」。
  *對策*：要改那個目錄的程式碼就得先讀檔，一讀就重新載入。
  *殘餘*：只剩 compact 後完全沒讀檔就憑記憶改碼這種情況。

如果這些取捨聽起來仍比你手上的問題更糟，那就用單一根目錄 `CLAUDE.md`、不要掛 gate：gate 只在 `/dd-init` 掛過 hook 的專案才會跑，那個專案不要跑 `/dd-init` 就好。已經掛過的專案只想暫時停一陣子，用 `/dd-stop on`（恢復後要補欠下的 `CLAUDE.md`）。8 步迴圈照樣由全域模板 §3.9 帶著走。有兩件事不管怎樣都還在：`gate-guard` 在每個專案都會擋 Claude 用 `--no-verify` commit（機器上要有 `jq` 或 `python3`）；§3.9 仍會要求更新巢狀 `CLAUDE.md`（只是文字，沒有東西強制）。

## 要花多少

這一節 2026-11-30 從兩份 README 搬來。

### 審查那一步要花多少

步驟 4 是最貴的一步。該段有人工寫的程式碼時，主對話至少派 3 個審查者，本 repo 部署的 `agents/code-reviewer.md` 定義的 model 是 sonnet（2026-11-26 前是 opus）；diff 全是資料、設定、註解或文件，或已被機械檢查完全覆蓋時不派。手上有兩組量測，量的不是同一件事，也都不是「每段要花多少」：

- **真實 session 裡單個審查者的耗時，量在現行派工做法之前**：2026-10-23 從維護者自己的 session 紀錄（約前 30 天）取出 311 次審查者執行，中位 11.8 分、第 90 百分位 27.7 分。這是 wall time：含模型思考與工具執行；被喚醒續跑過的審查，中間閒置的時間也算在裡面。派工規則隔天就改了（現在先把 diff 準備成一個檔交給審查者，並由主對話直接派），之後沒有再量過真實 session。
- **現行規則下一整次審查，在基準台上**：2026-10-24，拿兩份固定的測試 diff（203 行與 249 行）跑了 4 發。整發 221–327 秒（平均 269 秒），其中最慢的單一審查者 139–226 秒；費用每發 3.89–6.89 美元（平均 5.13），取自最後一筆 result 紀錄，量測檔自己註明可能偏低。只有 4 發、又是小的固定 diff，不能拿來估預算。

兩組都在 `docs/measurements/2026-10-23-reviewer-real-sessions.md`，方法與限制寫在裡面。

### 主對話那一塊要花多少

另一大塊是主對話自己：每次請求都帶著到目前為止的整段對話，直到 Claude Code 把它壓縮。什麼時候壓縮，由自動壓縮視窗決定。2026-11-14（UTC）的一件工作，事後從 session 紀錄量的（一個 session、n=1；這裡沒有換算成錢）：

- 104 分鐘裡主對話 124 次請求，每次帶的 context 從 244,546 長到 759,029 token。當時用的模型（`claude-fable-5-2`）沒有存自動壓縮視窗（做完之後隨即讀 `~/.claude/settings.json` 看到的）。
- 同一個 session 較早的時候，那次讀到存著 400,000 視窗的模型（`claude-opus-5-5`）自動壓縮 12 次，每次在 366,594–385,382 token；沒存的那個模型自動壓縮 1 次，在 969,715 —— 只是一個模型的一次紀錄，不能推到別的模型。對它下了 `/autocompact 400000` 之後，下一次自動壓縮在 371,343。

`/autocompact <token 數>` 只存給當下的模型（Claude Code v2.1.288 起；更早的版本是替每個模型存同一個視窗），所以最上層沒設的時候，換到沒設過的模型就回到那個模型的預設。`~/.claude/settings.json` 最上層的 `"autoCompactWindow"` 對每個模型生效，個別模型有值時以個別值為準；環境變數 `CLAUDE_CODE_AUTO_COMPACT_WINDOW` 優先於設定檔。安裝的環境檢查（步驟 1，`--check` 也會跑）讀 `~/.claude/settings.json` 與這個環境變數，報它在那裡看到什麼；其他設定檔不讀，而且它只報、不改。提早壓縮對後面工作的品質有什麼影響，沒有量。

方法、腳本與限制：`docs/measurements/2026-11-15-main-session-context.md`。

## CI 防線（.github/workflows/ci.yml）

| 檢查 | 防什麼 |
|---|---|
| bash -n（安裝腳本）+ shellcheck（warning 級，16 支腳本） | 語法與常見 bash 陷阱 |
| `--help` smoke test | 腳本連起碼的執行都掛掉 |
| Skill hook 路徑驗證（`validate_skill_hooks`） | vendored skill 帶相對路徑 hook 混進部署 |
| tech-diagram-gif 幾何閘門自我測試（`test-verify-geometry.py`） | 檢查腳本自己壞掉而不自知 —— 全判通過（漏檢）與全判失敗（假陽性）外觀上都像正常結果 |
| client-quote 計算與洩漏檢查測試（`test_client_quote.py`） | 金額、稅、毛利率或時程算錯；必填欄位缺了卻照算；內部成本出現在業者版而 `check` 沒抓到；估工時之前就印出業者出價。只在 ubuntu 跑，沒有涵蓋 Python 3.9 |
| error-capture hook 行為測試（`test-error-capture.sh`） | 逐行比對的語意迴歸（exclusion 一票否決、只讀 stderr、回報最後一行、Context 空白或截斷、jq/python3 單分支）—— 這類失效都是零輸出 exit 0，shellcheck 驗不出來。另守大輸出效能：每個案例限時 5 秒，bash 3.2 的超線性字串替換會被砍掉（只在 `bash32` job 有牙）。pattern／exclusion 清單只有情境用到的那幾項受保護，非系統性涵蓋 |
| gate-guard hook 行為測試（`test-guard-no-verify.sh`） | 該擋的 `git commit --no-verify`／`-n`／`core.hooksPath` 沒擋（零輸出 exit 0，跟「沒人繞過」長得一樣），或誤擋 `git config core.hooksPath`、`git log -n`、訊息內文的 `-n`；jq 與 python3 兩條分支都跑 |
| 陣列 ↔ 目錄一致性（`ALL_*` 四組 + `DD_SCRIPTS ↔ scripts/*.sh` + `DD_OUTPUT_STYLES ↔ output-styles/*.md` + `DD_RULES ↔ rules/*.md`） | 陣列漏列 / 目錄改名未同步 / 新腳本、新風格或新規則沒進部署清單 |
| 數字宣稱 ↔ 陣列（README 英/繁中兩份 + 根目錄 AGENTS.md + **本文件**） | 文件數字過期。本文件涵蓋元件數、安裝編號步驟數、shellcheck 腳本數 |
| CHANGELOG 已發布區塊不可改動（三道：逐 `## <x.y.z>` 區塊比對最新 `v*` tag、尾段逐字相同、未發布區塊必須存在） | 新條目被寫進已發布的版本區塊 —— `git diff` 看起來正常、其他檢查全綠，發版時會被算進錯的版本（2026-10-05 踩過：插入腳本索引差一位，兩條本輪變更進了 `## 1.2.0`）。需要 `fetch-depth: 0`，shallow clone 一個 tag 都沒有，抓不到 tag 時這個 step 直接失敗、不靜默放過 |
| 安裝 flag 三方對照（case 分支 ↔ `--help` ↔ 兩份 README） | flag 名稱三方漂移（只驗名稱，語意描述仍手動維護） |
| §7.2 觸發目標部署驗證（含抓不到與漏反引號兩道護欄） | 全域模板指向未部署元件；章節重編號或某列漏反引號讓這道檢查靜默失效 |
| 迴圈步數四方一致（模板 §3.9 ↔ 蓋章版 ↔ 兩份 README ↔ 版本標記） | 編號清單的步數漂移；另驗 `dd-loop-rev` 的標記格式、檔內唯一性，以及舊版判定線（dd-init.md 與 UPGRADING.md 各一處）寫的 rev 等於現行 rev —— 那兩行不含 `dd-loop-rev` 字串，唯一性檢查看不到。錨在分支標籤而非措辭，改寫句子不會讓它失效 |
| dd-init 蓋章區塊改了就要跳 dd-loop-rev（以最新 `v*` tag 為基準） | 改了蓋章區塊卻沒跳 rev（或 rev 變小）—— 已蓋章的專案跑 `/dd-init` 會被告知「已是現行版」而拿不到修正，不報錯；區塊外 ````markdown 圍起來的 React 片段也一起比；比對前先把區塊裡的 rev 號碼換掉，抓不到區塊、區塊第一行不是 `## 開發流程`、或抓不到 rev 標記時紅燈而不是放過。只是下限：發版後已跳過一次，再改沒跳擋不到 |
| 部署內容裡的 `~/.claude/` 路徑要指得到東西（scripts／tests／commands／skills／agents／output-styles／rules／templates） | 指向只有作者本機才有的檔（例如 `~/.claude/rules/<repo 沒有的檔>`）的死指標：第一層不是本 repo 部署的目錄、也不是 Claude Code 自己的就紅燈；部署目錄則部署後要真的有（repo 有那個檔，且不是 `scripts/` 第一層以外、`output-styles/` 與 `rules/` 非 `.md`、`commands/` 第一層非 `dd-*.md`、命名空間 `README.md` 這幾類不部署的）。`projects/`、`plugins/` 與含 `<` `*` `{` `$` `...` 的佔位寫法只驗第一層；路徑字元不列舉 ASCII（中文檔名不會被截斷成目錄本身）；零命中時紅燈而不是放過 |
| 現行蓋章區塊的每一行都在升級清單裡（`commands/dd-init.md` 區塊與區塊外的 React 片段 ↔ `scripts/dd-init-upgrade.sh --list`） | 改了蓋章區塊卻沒更新升級腳本的清單 —— 下次升級時改過的行被當成專案自己的內容留下、新舊並存，不報錯。抽到空區塊、第一行不是 `## 開發流程`、沒有以 `## CLAUDE.md 維護` 的內容結尾（被第 0 欄的 ``` 截斷）時紅燈而不是放過 |
| 迴圈步數第五方（安裝腳本輸出字串 ↔ 一行式箭頭摘要） | 四方看不到的非編號文案漂移 |
| 根目錄 AGENTS.md 大小上限（`scripts/githooks/claude-md-size.sh`；上限取自最新 `v*` tag 那一版的 `scripts/githooks/claude-md-max-bytes`，那個 tag 還沒有這個檔時取自這次 push 的那一份） | 根目錄 AGENTS.md 超過上限。pre-commit 跑的是同一支腳本，這一步補它擋不到的：`--no-verify`、沒設 `core.hooksPath` 的 clone、cherry-pick／merge／rebase 這類不經過 pre-commit 的 commit（清單在 `scripts/githooks/AGENTS.md`「繞得過的路」）。先查有沒有 `v*` tag —— shallow clone 不帶 tag，上限會變成這次 push 自己寫的數字 |
| gate 情境測試（`tests/test-gate.sh`：段落起點、SKIP 欠帳、暫停旗標 `dd.stopped`；檔尾另測本 repo 自用的 `scripts/githooks/pre-commit` 與根目錄 AGENTS.md 大小上限） | SKIP 跳過的目錄之後被放過；暫停期間改過的目錄恢復後沒被追討、或沒暫停的 repo 被當成暫停；中文、根目錄路徑漏查；大小上限 `--staged` 那一種（pre-commit 跑的；「根目錄 AGENTS.md 大小上限」那一步只跑不帶參數的）壞掉，或在 bash 3.2 上行為不同 |
| dd-init 升級分類腳本情境測試（`tests/test-dd-init-upgrade.sh`：fixture 從 v1.6.12、v1.6.4、b1227f7、v1.1.0 抽各版蓋章區塊並插入在地內容） | 升級時把專案自己加的內容刪掉或放錯步驟；舊範本行沒清乾淨；標記變兩個；`--apply` 跟著 symlink 寫到專案外。要 `fetch-depth: 0`（兩個 job 都設了） |
| dd-stop 腳本情境測試（`tests/test-dd-stop.sh`：拋棄式 repo 配 repo 裡真的 gate） | `/dd-stop on` 之後旗標或聲明少一半；`off` 沒把 `CLAUDE.local.md` 還原成原樣（多留標記段、刪掉使用者本來就有的檔、把兩行黏在一起）；寫進 symlink 指到的檔或已進版控的檔；暫停期間欠下的 CLAUDE.md 在 `off` 時沒列出來，或起點檔壞掉時印成「沒有要補的」 |
| dd-agents 轉換腳本情境測試（`tests/test-dd-agents.sh`：拋棄式 repo 配 repo 裡真的 gate） | `--apply` 之後內容沒搬到 AGENTS.md、CLAUDE.md 不是一行 `@AGENTS.md`、或沒 `git add`；`--plan` 改了檔；有 symlink 或內容不同的 AGENTS.md 時照樣轉；動到 `CLAUDE.local.md`、被 ignore 的或被 `--exclude` 的檔；工作區不乾淨、設了 `dd.docfile`、暫停中、有 SKIP 欠帳、gate 不在時沒拒絕；轉完之後 gate 沒照 AGENTS.md 管 |
| Sandbox 端到端非互動安裝（`tests/test-install.sh`） | 只有執行期才會出現的安裝 bug；jq 與 python3 兩條路徑對同一份設定檔結論不同；覆蓋或清除前沒備份（含 symlink 目標）；plugin 登記寫錯或移除不乾淨；完成訊息把沒做的講成做了；`--check` 把過期的 skill、agent 印成「已安裝」。互動選單測不到 |
| macOS `/bin/bash` 3.2 行為測試（`bash32` job：error-capture、gate-guard、gate 情境、dd-init 升級分類、dd-stop、dd-agents 轉換、安裝端到端） | ubuntu 的 bash 5 驗不到的 3.2 不相容（`${x,,}`、`declare -A`、`mapfile`…）。先確認 `/bin/bash` 真的是 3.2，否則直接失敗。這類錯誤常常只印一行、結果照舊，所以 gate-guard 測試看 hook 的 stderr、gate 情境測試比對輸出裡的 shell 錯誤；error-capture 與安裝測試靠 `set -e` 的非 0 中止。公開 repo 的 macOS runner 不計費 |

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

## 清理外部殘留（手動）

這一節 2026-11-30 從兩份 README 搬來。

安裝腳本只管理**本 repo 部署過**的項目；其他來源（第三方 skill 安裝器、舊版安裝包）寫進
`~/.claude/skills/` 的殘留需手動清理。已知會污染目錄的型態：

| 類型 | 範例 | 風險 |
|---|---|---|
| 安裝包 zip | `~/.claude/skills/*.zip` | 純垃圾，不會載入但佔空間 |
| 分類子目錄 | `~/.claude/skills/{communication,development,documentation,git,security}/` | 內含同名 skill（如 `code-reviewer`、`security-auditor`），與 DD 的同名 agent 撞名 |

排查指令：

```bash
find ~/.claude/skills -maxdepth 1 -name '*.zip'                    # 查 zip 殘留（zsh 下 glob 無匹配會直接報錯，故用 find）
ls -d ~/.claude/skills/{communication,development,documentation,git,security} 2>/dev/null  # 查分類目錄殘留
```

確認非 DD pipeline 內容後手動 `rm` / `rm -rf` 清掉。

## 授權

Root MIT（LICENSE）。vendored 內容各自附上游授權
（`skills/writing-great-skills/LICENSE.txt`、`skills/frontend-design/LICENSE.txt`（Apache-2.0，有歸屬要求）、
`skills/tech-diagram-gif/LICENSE.txt`、`skills/self-improving-agent/LICENSE`、`skills/security-audit/LICENSE.txt`（cloudflare/security-audit-skill，MIT）、`output-styles/LICENSE.txt`（i-have-adhd，MIT，只借規則，逐節去向見該檔）、`rules/LICENSE.txt`（affaan-m/ECC 與 addyosmani/agent-skills，都是 MIT，只借概念，逐條來源見該檔）、
`skills/client-quote/LICENSE.txt`（自製；只借 Leanware-io/software-estimation-skills（MIT）與 ecappa/web-dev-estimation（宣告 Apache-2.0、沒附全文）的概念，逐項見該檔）、
`agents/LICENSE.txt`（anthropics/claude-plugins-official，Apache-2.0：`code-simplifier.md` 與官方檔只差 model 與一行改動說明、`code-reviewer.md` 是改過的檔，比對結果見該檔；另記 `code-reviewer.md` 與 `senior-devops.md` 各有一段改編自 addyosmani/agent-skills（MIT）的概念）），
收編規則見根目錄 AGENTS.md「第三方 Skill / Agent 收編檢查清單」。
原本有一個例外 `commands/workflow-review/`（第三方，`e5137e4` 收編，未隨附 LICENSE、上游 repo 從未記錄，不符收編檢查清單第 1 項）：
查不出上游就不能編一個授權上去，2026-11-15 退場。
**新增 vendored 元件時，這裡與兩份 README 的授權段落要同批更新**（沒有任何 CI 檢查會擋）。
