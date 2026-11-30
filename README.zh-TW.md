[English](README.md) | [繁體中文](README.zh-TW.md)

# DD Pipeline（claude-dd）

> 可攜式 Claude Code 設定庫 — 把「AI 有沒有照規矩做」變成看得見、擋得住的輸出

**是什麼**：跨機器可攜的 Claude Code profile（skills / agents / commands / scripts / output styles / 全域 CLAUDE.md）。
`git clone` 後跑一支 bash，整套工作習慣就裝進 `~/.claude/`；此 repo 是 source of truth。

**實際做了什麼**：三件事，強度誠實地不一樣。

1. **一個會擋 commit 的 pre-commit hook** — 改碼目錄沒有 `CLAUDE.md`、或有但沒跟這次 commit 一起 staged，就擋下。這條是真的強制：一支 shell 腳本 `exit 1`，跟 AI 怎麼想無關。
2. **一份全域 `CLAUDE.md`** — 要求涉及 API 簽名、版本號、專案事實時標註來源，並把「應該是」「大概」列為禁用詞。
3. **一個 8 步迴圈** — 由 `/dd-init` 蓋章進各專案的 `CLAUDE.md`，每個功能段落都要走簡化 → 審查 → 再驗證才進最終 commit。

**只有第 1 條是強制**：Claude Code 把 `CLAUDE.md` 當 context 載入、不是設定（[官方文件](https://code.claude.com/docs/en/memory)："Claude treats them as context, not enforced configuration"），所以第 2、3 條只能抬高下限、留下可稽核的紀錄。必須每次都發生的事得寫成 hook。

**適合誰**：每天用 Claude Code、一直在重打同樣的糾正、希望換台機器後這些還在，而且寧可被擋下 commit 也不要文件跟程式碼對不上的個人或小團隊。

**不適合誰**：想要輕量設定的人（gate 會擋你，有時得為一個小改動補寫 `CLAUDE.md`）、還沒有「文件過期是真問題」共識的團隊。另外規則本文、skill 定義與安裝腳本輸出都是繁體中文。機制本身與語言無關，但要給別的語言用，要翻的不只全域模板：`/dd-init` 蓋進專案的那個區塊（與它用的 commit 訊息）、靠逐行比對認出那個區塊的升級腳本、gate 的訊息，以及大部分 skill 與 agent 的 description（它們決定什麼時候會被叫到）也都是中文。

## 特色

- **少停下來問** — 能復原的步驟直接做（含本機 commit、跑既有測試），只在破壞性操作、改變範圍、缺你才能給的資訊時才停；push 一律留給你
- **寫文件與註解的判準** — `skills/dd-loop/writing.md`（全域 CLAUDE.md §3.10 指路到它），沒跑迴圈的專案也適用：能列舉就不要寫數字、引用行號要把那一行印出來比對、修「同一件事講過 N 處」要拿判準去掃而不是拿第一處的句子
- **Skill 觸發顯性化** — 該觸發卻不觸發時要寫出一行具體理由，「跳過」變成可稽核的紀錄
- **使用率盤點制** — 只保留有實證使用紀錄的元件，全數預設部署
- **全域 CLAUDE.md 模板** — 上述守則的單一來源，互動比對後部署到 `~/.claude/CLAUDE.md`

## 安裝

### 前置需求

- [Claude Code CLI](https://claude.com/claude-code)、Node.js、Git、Bash — 四者皆為硬性需求，缺一安裝腳本會中止
- 必要 MCP：`playwright`（腳本只檢查不安裝，請先[安裝 playwright MCP](https://github.com/microsoft/playwright-mcp)）
- **`jq` 或 `python3`（擇一）** — 軟性依賴。兩者皆缺時 plugin 步驟整步跳過、MCP 檢查退化成字串比對，而安裝照樣成功
- 可選：`ffmpeg`（tech-diagram-gif 的 GIF 匯出用；缺少時該 skill 退化交付 SVG。macOS `brew install ffmpeg`）
- 可選：自動壓縮視窗 —— `/autocompact <token 數>` 只存給當下的模型（Claude Code v2.1.288 起），`~/.claude/settings.json` 最上層的 `"autoCompactWindow"` 對每個模型生效。環境檢查會報它在這個檔與環境變數 `CLAUDE_CODE_AUTO_COMPACT_WINDOW` 看到什麼（其他設定檔不讀）、不會改任何東西；為什麼要設見[主對話那一塊要花多少](#主對話那一塊要花多少)
- 可選：`AGENTS.md` 與 `CLAUDE.md` 一起讀 —— Claude Code 預設在工作目錄以上有 `CLAUDE.md`、`.claude/CLAUDE.md` 或 `CLAUDE.local.md` 時不讀 `AGENTS.md`；兩種都要讀就在 `/config` 把 Project instructions 設成 `claude-md-and-agents-md`（[官方文件](https://code.claude.com/docs/en/memory.md)）。環境檢查會報 `~/.claude/settings.json` 裡的值（其他設定檔不讀）、不會改任何東西
- 可選：給 `/security-audit` 用的 OS 層沙盒（上游要求它斷外網、只給白名單環境變數、限制資源、只准寫指定的 scratch 路徑）。沒有它時 full audit 不執行目標程式碼，要實跑才能確認的線索停在 `needs_validation`。Claude Code 自帶的 sandbox 能不能滿足這四項沒驗證
- claude-md-management 與 skill-creator plugin 需已透過官方 marketplace 存在於本機。安裝腳本只登記「已在磁碟上找得到」的 plugin，不會下載。`skill-creator` 要先自己裝過一次：`claude plugin install skill-creator@claude-plugins-official`。claude-md-management 也不在磁碟上的話，同一種寫法：`claude plugin install claude-md-management@claude-plugins-official`

### 首次安裝

```bash
git clone https://github.com/kopp0510/claude-dd.git
cd claude-dd
./install-dd-pipeline.sh
```

> 若 `install-dd-pipeline.sh` 沒有執行權限，先 `chmod +x install-dd-pipeline.sh`。

安裝腳本的進度顯示為 7 步（`1/7` … `7/7`）：

1. 檢查基礎環境（上述硬性需求，缺一即中止）。另外提醒 AGENTS.md 的載入設定與自動壓縮視窗有沒有設（可選，只提示、不中止）
2. 安裝 13 個 promoted Skills 到 `~/.claude/skills/`
3. 安裝 4 個 promoted Agents 到 `~/.claude/agents/`（code-simplifier / code-reviewer 官方備份 + senior-devops / security-auditor）
4. 檢查 MCP（唯讀 — 只回報 scope，不安裝任何東西）
5. 登記官方 Plugin（claude-md-management — 巢狀 CLAUDE.md 維護依賴；skill-creator — skill 撰寫與 eval 測試）。plugin 不在磁碟上時印「Plugin 檔案不存在」後跳過；讀不到版本時跳過，並印出該跑的 `claude plugin install` 指令；`installed_plugins.json` 或 `settings.json` 更新不了時（檔案是空的、壞掉、或內容不是剛好一個物件）印警告後跳過。先登記、再啟用，所以登記失敗時不會接著去啟用它
6. 安裝 `/dd-init`、`/dd-stop` 兩個 Command 到 `~/.claude/commands/`
7. **比對全域 CLAUDE.md**（`~/.claude/CLAUDE.md`）：若與 repo 模板不同，顯示 diff 並詢問是否覆蓋（預設保留本地）。**全新機器上本機還沒有全域 CLAUDE.md 時，這步是詢問是否安裝且預設「否」**（非互動環境同樣採預設值）— 要拿到完整 profile 得答 `y` 或帶 `--force`。`--force` 同時會跳過 diff 詢問直接覆蓋，見[升級](#升級)

另有不編號的附加步驟：步驟 2 結尾另把 `plan-review` 與 `dd-loop`（迴圈步驟 8）附帶的 Workflow 腳本複製到 `~/.claude/workflows/`（Workflow 工具只從那裡用 `name` 叫得到）；步驟 2 之前檢查每個 skill 的 `hooks.json` 指令路徑（有相對路徑就中止），步驟 6、7 之間部署 `check-claude-md.sh`（gate 本體）、`dd-init-upgrade.sh`（`/dd-init` 升級舊蓋章區塊時分出範本行與自己加的內容）與 `dd-stop.sh`（`/dd-stop` 的本體）到 `~/.claude/scripts/`、`adhd.md`（ADHD 回覆風格）到 `~/.claude/output-styles/`。

### 安裝會改到什麼

跑之前值得先知道的事：

- **同名的檔會被換掉，帶不帶 `--force` 都一樣。** `~/.claude/` 底下已經有跟這個 repo 同名、內容不同的 skill、agent、指令、腳本、輸出風格或 skill 附帶的 Workflow 腳本（`~/.claude/workflows/<skill>.<檔名>.workflow.js`）時，會換成 repo 的版本；舊的先備份到 `~/.claude/backups/pre-install-<時間>/`，結束時印出位置。安裝也會刪掉舊版這個 repo 部署過的指令檔（`~/.claude/commands/` 底下的 `dd-help.md`、`dd-docs.md`、`dd-revise.md`、`dd-status.md`），同樣先備份；你自己剛好有同名的檔也會被刪。`dd-stop.md` 以前也是其中一個，現在這個名字是新的 `/dd-stop`：舊的那份會被換成新版（先備份）。`--force` 多做的是全域 `CLAUDE.md`：不問直接覆蓋。
- **兩個設定檔是就地改寫、不備份**：`~/.claude/settings.json` 的 `enabledPlugins`，以及 `~/.claude/plugins/installed_plugins.json` 裡兩個官方 plugin 的登記。只改這幾個鍵，但整個檔會重新輸出，排版可能跟原本不同。
- **全域模板會改變 Claude 用的語言。** 模板一旦寫入（全新機器在第 7 步答 `y`；本機已有不同版本時選 `o`，或選 `s` 之後答 `y`；或帶 `--force`），它要求 Claude 用繁體中文回覆，commit 訊息也用繁體中文（專案另有規定時照專案）。`/dd-init` 也會用一筆中文訊息的 commit 把它的改動送進你的專案。
- **有兩個 hook 會變成全域的**，因為它們跟著 skill 一起裝：`gate-guard`（每次 Bash 呼叫之前；它要靠 `jq` 或 `python3` 讀出指令，兩個都沒裝時一律放行；見下方 gate 的規則）與 `self-improving-agent` 的錯誤擷取（每次 Bash 呼叫之後 —— 它比對的是指令輸出的文字、不是結束碼，所以成功的指令只要印了 `error:` 或 `failed`，也會被插一段提醒進對話）。
- **Claude 會自己刪它開的 git worktree。** 模板寫入後，§5.2 要 Claude 在回報之前，自己移除它開的 worktree 目錄（你叫它開的也算），不先問，你說要留才留 —— 模板就算你對這一種刪除的事先同意。subagent 有改動而留下的 worktree，等成果收進來（merge、cherry-pick 或你說不要）才清。worktree 裡還有還沒 commit 的改動、或只存在那裡的被 ignore 檔（例如改過的 `.env`）時會先問；分支照 §5.3 不刪（你明確要求才刪）。
- **在哪些環境跑過**：CI 在 `ubuntu-latest` 與 `macos-latest`（系統的 `/bin/bash` 3.2）上跑測試。Windows 沒有測過。Claude Code 比 2.1.154 舊時安裝腳本會警告、照樣繼續。

### 安裝選項

```bash
./install-dd-pipeline.sh --help              # 顯示幫助
./install-dd-pipeline.sh --check             # 只檢查環境（不安裝）
./install-dd-pipeline.sh --force             # 例行更新用：同一般安裝，另外全域 CLAUDE.md 不問直接覆蓋
./install-dd-pipeline.sh --commands-only     # 只安裝 Commands
./install-dd-pipeline.sh --update            # 更新 skills/agents
./install-dd-pipeline.sh --uninstall         # 解除安裝：移除本 repo 部署的檔案、取消登記兩個官方 plugin（細節見下方）
./install-dd-pipeline.sh --uninstall --yes   # 免確認解除安裝（自動化用；非互動環境的互動詢問一律採預設值）
```

`--check` 也會拿已部署的 skill、agent 跟這份 repo 比內容，比法跟安裝本身一樣。不同的那一行標「與 repo 不同」，代表重跑安裝會覆蓋它。部署的檔讀不到時改標「無法比對」。這項比對只提示：不改任何檔，也不影響結束碼。指令、腳本、輸出風格、`~/.claude/workflows/` 的 Workflow 腳本與全域 CLAUDE.md 不比。

`--uninstall` 移除這個 repo 部署的 skill、agent、指令、腳本與輸出風格，跟著 skill 一起裝的兩個全域 hook 與放進 `~/.claude/workflows/` 的 Workflow 腳本也一併移除。它只認現行的部署清單：這個 repo 後來退場的元件（`review` skill 與 `workflow-review` 指令）會留在原地，重跑安裝與 `--uninstall` 都不會清，手動清理見 [UPGRADING.md](UPGRADING.md)。另外它會把 claude-md-management 與 skill-creator 從 `settings.json` 的 `enabledPlugins` 與 `installed_plugins.json` 拿掉，就算是你在裝這個 repo 之前自己裝的也一樣；其他 plugin 不動。（這一步要有 `jq` 或 `python3`、而且檔案解析得了，否則只印出要你手動移除什麼。）

它留下什麼、留下之後會怎樣：

- **你的全域 `CLAUDE.md`** 不動。如果那份就是這個 repo 的模板，它仍然要求 Claude 跑迴圈（呼叫 `dd-loop` skill、執行 `~/.claude/scripts/check-claude-md.sh`），而這兩樣已經被移除了。請自己換掉或刪掉它。
- **`~/.claude/backups/`** 留著。安裝時被換掉的檔不會放回去，只在這裡面。
- **`/dd-init` 放進各專案的東西**留著：蓋章區塊與 pre-commit hook。v1.3.0 起的 `/dd-init` 掛的 hook，找不到 gate 腳本時只印警告、放行那次 commit。更早的寫法（單獨一行 `"$HOME/.claude/scripts/check-claude-md.sh" || exit 1`），或你自己在 hook 裡呼叫 gate、非 0 就失敗的寫法，會讓每次 commit 都失敗，要把那一行拿掉才行。

## 升級

日常更新：

```bash
git pull && ./install-dd-pipeline.sh --force
```

> **`--force` 會直接覆蓋你的全域 `CLAUDE.md`，不會問。** 上面說的互動 diff 只在**沒有** `--force` 時才走。
> 舊版會備份到 `~/.claude/backups/pre-install-<時間戳>/`，路徑印在完成訊息裡，所以救得回來 —
> 但若你的全域規則有在地修改想保留，先不帶 `--force` 跑一次、選 `k`（保留本地）。

從舊版部署升級、既有專案升級到 8 步迴圈、更新後清掉已退場的元件：見 [UPGRADING.md](UPGRADING.md)。
歷次結構性變更見 [CHANGELOG.md](CHANGELOG.md)。

## 核心工作法：8 步開發迴圈

每個**功能段落**必走（定義於全域 CLAUDE.md §3.9，專案具體版由 `/dd-init` 蓋章）：

```
1. 實作功能 + 首輪測試通過（不可帶紅燈進 commit）
2. commit（第一次 — 保留簡化前還原點）
3. code-simplifier（該段 diff）
4. code-review（該段 diff，全量跑，例外見下；修掉 Critical/Important 才續行）
5. 再測一次 — 重跑測試 + curl 打真實 API / playwright 真實瀏覽器操作（截圖存 .screenshots/）
6. commit（最終版本）
7. 沉澱本輪所學（有才做）— 踩雷、指令、慣例用 `/revise-claude-md` 寫進 `CLAUDE.md`
8. 評分 & 修正本輪動過的 `CLAUDE.md` — 先算範圍，再讓 `claude-md-improver` 只審那幾份
```

步驟 7 是「加」、步驟 8 是「整理」，順序不可反 —— 先跑 8 的話，7 會立刻把新東西塞進剛整理好的檔案。**步驟 7 跳過不代表步驟 8 跳過**：gate 逼著更新的 `CLAUDE.md` 一樣要審，gate 只確認「有寫」、不確認「寫得對」。步驟 3、4、8 都從段落起點算整段（步驟 1 之前用 `~/.claude/scripts/check-claude-md.sh --start-segment` 記下、`--segment-base` 取出；有 `task-planner` 進度表時以表上記的起點為準），只看最後一個 commit 會漏掉大半。用 `/dd-stop on` 暫停期間 `--start-segment` 不記新起點（印「迴圈暫停中」）：那時只做步驟 1、2。

三個品質機制各管一軸：simplifier 管可讀性、code-review 管正確性/合規（另有 12 項 Fowler 壞味道基準，只在該次變更有新增或重構程式碼時掛）、真實環境驗證管行為。步驟 4 有一個例外：該段 diff 全是資料、設定、註解或文件，或改動已被專案的機械檢查完全覆蓋時，不派 agent，改成自己逐條核對、在回報附證據。要派時，主對話**用 Workflow 工具直接平行派最少 3 個審查者**（全域 CLAUDE.md §7.4 有一句使用者同意步驟 4、8 與 plan-review 用 Workflow，裝了模板就算同意，不同意就在互動比對時選 k、不要用 `--force` 更新，並刪掉那句；沒有那句、或 Workflow 不能用時才退回用 Agent 工具在同一則訊息裡派，並告訴使用者走了退路）（一發只挖到一部分，五發實驗見 [CHANGELOG.md](CHANGELOG.md)，搜「兩發聯集平均」），全部回來後逐條讀程式碼查證；中間不另派裁決者（比較見 `docs/measurements/2026-10-23-reviewer-real-sessions.md`）。派工要附什麼、報告怎麼落地，見 `skills/dd-loop/SKILL.md`（全域 §3.9 只留步驟清單、關卡與驗證教訓，並明寫呼叫這個 skill）。

**要跨好幾段的工作**先交給 `task-planner`：拆成依序執行的段落，段落裡再列小任務，進度表寫進 `docs/designs/` 的設計文件。小任務只走步驟 1、2，全部 commit 完整段才跑步驟 3–8；草稿先交 `plan-review` 審過才寫檔，換 session 或 `/compact` 之後照表接手。不用你開口：複雜工作動手前要先估段落數，兩段以上就自己叫 `task-planner`（規則見 `templates/global/CLAUDE.md` §4.1 與 `skills/task-planner/SKILL.md`）。

![claude-dd 大工作怎麼跑](diagrams/claude-dd-task-planner.zh-TW.gif)

![claude-dd 計畫怎麼審（plan-review）](diagrams/claude-dd-plan-review.zh-TW.gif)

![claude-dd 8 步開發迴圈](diagrams/claude-dd-dev-loop.zh-TW.gif)

步驟 1 的測試證明「做出來是對的」，步驟 5 證明「簡化與修 review 沒把對的改壞」—— 目的不同，缺一不可。

從零到日常的完整路徑（裝一次、每個專案蓋章一次、複雜工作的計畫先過 `plan-review`、每個功能段落走同一個迴圈）：

![claude-dd 使用流程](diagrams/claude-dd-usage-flow.zh-TW.gif)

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

### CLAUDE.md 維護規則（pre-commit gate 強制）

- 每個含程式碼的資料夾都要有 CLAUDE.md；改碼時同批更新。逐層堆疊更新上層是 §3.9 的規則，**gate 不檢查** —— 它只看改到程式碼的那一層，上層過期不會有任何訊號
- gate 本體是 `~/.claude/scripts/check-claude-md.sh`，由 `/dd-init` 掛到 `.git/hooks/pre-commit`；專案設了 `core.hooksPath` 時改掛到那個目錄（本 repo 就是）。
  用 pre-commit 套件或 lefthook 管 hook 的專案，`/dd-init` 不會自動把 gate 加進去，而是給你一段設定，要你自己加進 `.pre-commit-config.yaml`／`lefthook.yml`；husky v9 則由 `/dd-init` 直接寫進 `.husky/pre-commit`。
  gate 腳本不在時（協作者沒裝 claude-dd）只印警告、不擋 commit；擋下時的錯誤訊息會告訴 AI 怎麼補
- **記憶檔名可設**：預設 `CLAUDE.md`，`git config --local dd.docfile GEMINI.md` 讓 gate 改認那個檔名，給只准放特定檔名的 repo 用。
  只讀 `--local`（存在 `.git/config`、不進版控，每個 clone 要各自設）：設成 global、`-c dd.docfile=…`、`GIT_CONFIG_PARAMETERS` 都不生效。只接受單純檔名（不能帶路徑或空白、不以 `-` 開頭），也不可以是程式碼檔名（副檔名在 gate 的程式碼清單裡，例如 `main.py`），否則每次 commit 都 `exit 1`
  設了之後，迴圈步驟 8 也照這個檔名算範圍；`claude-md-improver` 只找 `CLAUDE.md` 這類檔名（不找 `AGENTS.md`），那種專案的步驟 8 不用它，改照 `skills/dd-loop/writing.md` 的判準逐份審。
  設成 `AGENTS.md` 時注意：工作目錄以上又有 `CLAUDE.md`、`.claude/CLAUDE.md` 或 `CLAUDE.local.md` 的話，Claude Code 預設不讀 `AGENTS.md`，要在 `/config` 把 Project instructions 設成 `claude-md-and-agents-md`（[官方文件](https://code.claude.com/docs/en/memory.md)；環境檢查會報目前的值）
- 只對程式碼副檔名（`js|ts|py|go|rs|sh|…`）觸發，並排除 `node_modules`、`dist`、`.screenshots`、`migrations` 等目錄。只改 markdown 或設定檔**本身**不會觸發 —— 但見下一條：有 SKIP 欠帳時照樣擋
- 檢查點 commit（步驟 2）逃生口：`SKIP_DOC_CHECK=1 git commit`；最終 commit（步驟 6）必須全過。SKIP 不是豁免：gate 會追查段落起點以來跳過的目錄，之後第一個正常 commit（就算沒改程式碼）沒補上它們的 CLAUDE.md 一樣擋
- `git commit --no-verify`／`-n` 會讓 gate 整個不跑。Claude 這樣下指令時，`gate-guard` 會擋下並指向 `SKIP_DOC_CHECK=1`。它只擋 Claude，你自己在終端機打 `--no-verify` 擋不到；它是全域安裝，沒裝 gate 的專案也會擋
- 暫時不要 gate 擋、也不要 Claude 跑步驟 3–8：`/dd-stop on`，恢復用 `/dd-stop off`，`/dd-stop status` 看現況。只在這個 clone 生效（旗標在 `.git/config`，給 Claude 看的暫停聲明寫在沒進版控的 `CLAUDE.local.md`）。暫停是延後、不是豁免：暫停期間改了程式碼而沒更新 `CLAUDE.md` 的目錄，恢復時會列出來，之後的 commit 沒補上一樣擋。gate 那一半是腳本擋的；Claude 那一半靠它照聲明做，已經開著的對話要重開才讀得到。暫停中你自己在終端機的 commit 一樣放行；同一個 repo 的其他 worktree 的 gate 也會一起暫停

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

## 指令一覽

| 指令 | 說明 |
|------|------|
| `/dd-init` | 初始化專案：蓋章 8 步迴圈到 CLAUDE.md、掛 pre-commit gate、建 `.screenshots/`（僅在專案有前端時；純後端/CLI 跳過）、檢查 plugin 依賴 |
| `/dd-stop on`／`off`／`status` | 暫停、恢復這個專案的 8 步迴圈（步驟 3–8）與 pre-commit gate，或看現況。暫停期間只做實作、測試與 commit；欠下的 `CLAUDE.md` 恢復後要補 |
| `/output-style ADHD` | 開啟 ADHD 回覆風格（先求短、預設一則最多 10 行，第一句是動作、步驟編號、每輪講進度、清單短、無開場收尾、繁中白話）；`/output-style default` 關閉。Claude Code 啟動時才讀風格檔，裝好要重開。只對目前專案生效（寫進 `.claude/settings.local.json`）；要全專案預設，在 `~/.claude/settings.json` 設 `"outputStyle": "ADHD"` —— 但專案層 `.claude/settings*.json` 的 `outputStyle` 會蓋過它 |

## Promoted Skills（預設部署，13 個）

> 「Promoted」指該元件有實證使用紀錄，因此預設部署。唯一的例外是 `gate-guard`：它是 gate 的防護，不是「用過才收」的 skill。

| Skill | 說明 |
|-------|------|
| code-simplifier | 程式碼簡化（迴圈步驟 3 的 wrapper） |
| dd-loop | 8 步迴圈各步的做法細則（起點與範圍、步驟 4 派工與報告落地、步驟 8 範圍）；全域 §3.9 在段落開始與步驟 3、4、8 前明寫呼叫 |
| design-brainstorm | 蘇格拉底式設計對話（事實自己查、決策才問人） |
| frontend-design | 前端視覺設計 |
| gate-guard | 只有 hook、沒有 skill 的 plugin：擋 Claude 用 `git commit --no-verify`／`-n`／`-c core.hooksPath=` 繞過 CLAUDE.md gate（先用 `git config core.hooksPath` 把 hook 關掉的擋不到） |
| plan-review | 計畫的對抗式審查：用 Workflow 腳本平行派至少 3 個審查者（haiku）猛攻，裁決者（Opus）只留查證屬實的批評 |
| security-audit | 安全問答與漏洞審查；只有明確要求稽核時才跑完整流程（偵察 → 依覆蓋清單分波找漏洞 → 逐條獨立驗證 → 產出報告檔）（vendored 自 [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)，user-invoked，用 `/security-audit` 叫） |
| self-improving-agent | 記憶審計與知識沉澱 |
| task-planner | 功能段落規劃，進度表寫進設計文件 |
| tech-diagram-gif | 技術圖表繪製與 GIF 匯出（風格規範 vendored 自 [fireworks-tech-graph](https://github.com/yizhiyanhua-ai/fireworks-tech-graph)） |
| verification-gate | 完成前驗證閘門（宣稱完成須附新鮮證據） |
| worktree-manager | Git worktree 隔離 |
| writing-great-skills | skill 撰寫參考（vendored 自 [mattpocock/skills](https://github.com/mattpocock/skills)，user-invoked） |

## 官方 Plugins（安裝腳本管理）

| Plugin | 功能 |
|--------|------|
| claude-md-management | 巢狀 CLAUDE.md 稽核與更新（`claude-md-improver` skill + `/revise-claude-md`）— 8 步迴圈的文件維護依賴 |
| skill-creator | skill 撰寫與量測：訪談 → 草稿 → 同一批測試題跑「有 skill / 無 skill」兩組 → 評分 → 迭代。與 `writing-great-skills`（純寫作參考）互補。其 `scripts/quick_validate.py` 需要 PyYAML（`pip3 install pyyaml`），其餘功能不受影響 |

### 推薦第三方 Plugin（安裝腳本不管理）

| Plugin | 功能 | 安裝方式 |
|--------|------|----------|
| [claude-mem](https://github.com/thedotmack/claude-mem) | 跨對話記憶（以 lifecycle hooks 自動記錄 session，內附檢索工具） | `npx claude-mem install` |

> claude-mem 是 plugin、不是 MCP server，安裝腳本的 MCP 檢查不會看到它。

## MCP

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

### 必要

| MCP | 說明 | 來源 |
|-----|------|------|
| playwright | 瀏覽器自動化（迴圈步驟 5 前端驗證） | [playwright-mcp](https://github.com/microsoft/playwright-mcp) |

### 可選

| MCP | 說明 | 來源 |
|-----|------|------|
| context7 | 取版本正確的函式庫官方文件（支撐全域 CLAUDE.md §2.5「禁止從名稱推論 API」） | [@upstash/context7-mcp](https://github.com/upstash/context7) |
| sequential-thinking | 循序思考推理 | [@modelcontextprotocol/server-sequential-thinking](https://www.npmjs.com/package/@modelcontextprotocol/server-sequential-thinking) |
| serena | 智能程式碼助手 | [serena](https://github.com/oraios/serena) |
| google-docs | Google 文件整合 | [google-docs-mcp](https://github.com/a-bonus/google-docs-mcp) |
| googleDrive | Google 雲端硬碟整合 | [gdrive-mcp-server](https://github.com/felores/gdrive-mcp-server) |

## 清理外部殘留（手動）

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

MIT License

vendored 內容，各自附上游授權檔：

| 路徑 | 授權 | 上游 |
|------|------|------|
| `skills/writing-great-skills/LICENSE.txt` | MIT | [mattpocock/skills](https://github.com/mattpocock/skills) — `agents/code-reviewer.md` 的 Fowler smell baseline 章節改編自同一來源 |
| `skills/frontend-design/LICENSE.txt` | Apache-2.0 | 有歸屬／NOTICE 要求 |
| `skills/tech-diagram-gif/LICENSE.txt` | MIT | fireworks-tech-graph contributors（只借風格規範，借了哪幾條見該檔） |
| `skills/self-improving-agent/LICENSE` | MIT | Reza Rezvani |
| `agents/LICENSE.txt` | Apache-2.0 | [anthropics/claude-plugins-official](https://github.com/anthropics/claude-plugins-official) —— `agents/code-simplifier.md` 與官方 `code-simplifier` plugin 的同名檔只差 frontmatter 的 model 與一行改動說明；`agents/code-reviewer.md` 是改過的檔，只有一部分行與官方 `pr-review-toolkit`、`feature-dev` 的同名檔相同（比對指令與行數見該檔） |
| `skills/security-audit/LICENSE.txt` | MIT | [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)（Cloudflare, Inc.） |
| `output-styles/LICENSE.txt` | MIT | [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd)（只借規則，逐節去向見該檔） |

收編規則見 [CLAUDE.md「第三方 Skill / Agent 收編檢查清單」](CLAUDE.md)。

## 貢獻

歡迎提交 Issue 和 Pull Request！
