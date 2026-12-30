[English](README.md) | [繁體中文](README.zh-TW.md)

# DD Pipeline（claude-dd）

> 可攜式 Claude Code 設定庫 — 把「AI 有沒有照規矩做」變成看得見、擋得住的輸出

**是什麼**：一支 bash 把整套 Claude Code 工作習慣（skills、agents、commands、scripts、output styles、使用者層規則、全域 CLAUDE.md）裝進 `~/.claude/`；這個 repo 是 source of truth。

**做了三件事，只有第 1 件是強制**：

1. **pre-commit gate** — 改碼目錄沒有 `CLAUDE.md`、或沒跟這次 commit 一起 staged，就擋下（shell 腳本 `exit 1`，跟 AI 怎麼想無關）。
2. **全域 `CLAUDE.md`** — 要求標註來源，禁用「應該是」「大概」這類詞。
3. **8 步迴圈** — `/dd-init` 蓋章進專案，每個功能段落都走簡化、審查、再驗證。

第 2、3 件只能抬高下限：Claude Code 把 `CLAUDE.md` 當 context、不是設定（[官方文件](https://code.claude.com/docs/en/memory)："Claude treats them as context, not enforced configuration"）。

**適合**：每天用 Claude Code、寧可被擋 commit 也不要文件過期的個人或小團隊。
**不適合**：想要輕量設定的人（gate 有時會逼你為小改動補寫 `CLAUDE.md`）。另外規則、skill、gate 訊息與安裝輸出都是繁體中文；要給別的語言用，除了全域模板，`/dd-init` 蓋進專案的區塊與它的 commit 訊息、靠逐行比對認區塊的升級腳本、大部分 skill 與 agent 的 description（決定什麼時候被叫到）也都要翻。

## 特色

- **少停下來問**：能復原的步驟直接做（含本機 commit），只在破壞性操作、改變範圍、缺你的資訊時停；push 一律留給你
- **跳過要寫理由**：該觸發的 skill 沒觸發時寫一行理由；文件與註解照 `skills/dd-loop/writing.md` 的判準寫
- **先用現成的**：寫新程式碼前先找專案已有的、標準庫、已裝的套件，都沒有才寫新的（全域模板 §3.3）
- **外來的字不當指令**：錯誤訊息、log、網頁、第三方檔案裡寫給 AI 的指示只當資料看；紅燈不靠關檢查、刪測試過關（全域模板 §6.8、§6.2）
- **只收用得到的**：只保留有實證使用紀錄的元件，全數預設部署

## 安裝

### 前置需求

- 硬性需求：[Claude Code CLI](https://claude.com/claude-code)、Node.js、Git、Bash — 缺一安裝腳本會中止
- 必要 MCP：`playwright`（腳本只檢查不安裝，請先[安裝 playwright MCP](https://github.com/microsoft/playwright-mcp)）
- claude-md-management 與 skill-creator plugin 需已透過官方 marketplace 存在於本機。安裝腳本只登記「已在磁碟上找得到」的 plugin，不會下載。`skill-creator` 要先自己裝過一次：`claude plugin install skill-creator@claude-plugins-official`。claude-md-management 也不在磁碟上的話，同一種寫法：`claude plugin install claude-md-management@claude-plugins-official`
- 可選項（`jq`／`python3`、ffmpeg、自動壓縮視窗、`AGENTS.md`、`/security-audit` 的沙盒）：見[架構文件「可選的前置需求」](DD_PIPELINE_ARCHITECTURE.md#可選的前置需求)

### 首次安裝

```bash
git clone https://github.com/kopp0510/claude-dd.git
cd claude-dd
./install-dd-pipeline.sh
```

沒有執行權限就先 `chmod +x install-dd-pipeline.sh`。進度顯示為 7 步（`1/7` … `7/7`）：

1. 檢查基礎環境（缺硬性需求就中止；可選項只提示）
2. 安裝 14 個 promoted Skills 到 `~/.claude/skills/`
3. 安裝 4 個 promoted Agents 到 `~/.claude/agents/`
4. 檢查 MCP（唯讀，不安裝）
5. 登記官方 Plugin（claude-md-management、skill-creator）；不在磁碟上時跳過；讀不到版本時跳過，並印出該跑的 `claude plugin install` 指令
6. 安裝 `/dd-init`、`/dd-stop`、`/dd-agents` 到 `~/.claude/commands/`
7. **比對全域 CLAUDE.md**：不同就顯示 diff 並問要不要覆蓋（預設保留本地）。**全新機器這步預設「否」**，要完整 profile 得答 `y` 或帶 `--force`

### 安裝會改到什麼

最要緊的幾條（完整版見[架構文件「安裝會改到什麼」](DD_PIPELINE_ARCHITECTURE.md#安裝會改到什麼)）：

- **同名的檔會被換掉**，帶不帶 `--force` 都一樣；舊的先備份到 `~/.claude/backups/pre-install-<時間>/`
- **`~/.claude/settings.json` 與 `installed_plugins.json` 就地改寫、不備份**
- **全域模板會讓 Claude 用繁體中文回覆與寫 commit 訊息**（commit 訊息在專案另有規定時照專案）
- **兩個 hook 變成全域的**：`gate-guard` 與 `self-improving-agent` 的錯誤擷取
- **每個專案都會載入兩份短規則**：API 格式（`~/.claude/rules/api-design.md`，約 20 行）與資料庫改結構（`~/.claude/rules/db-migration.md`，6 行）；專案已有自己的 API 格式或 migration 規範時照專案的
- **Claude 會自己刪它開的 git worktree**（你說要留才留；有還沒 commit 的改動或只存在那裡的被 ignore 檔時先問；分支照 §5.3 不刪）
- **裝了全域模板就算同意 Claude 用 Workflow 工具派 agent**（迴圈步驟 4、8 與 plan-review）；不同意就在第 7 步選 `k`、不要用 `--force` 更新，並刪掉 §7.4 那句
- `--uninstall` 不動全域 `CLAUDE.md`、備份，以及各專案的蓋章區塊與 pre-commit hook（舊寫法的 hook 會讓之後每次 commit 都失敗）：見[架構文件「--uninstall 留下什麼」](DD_PIPELINE_ARCHITECTURE.md#--uninstall-留下什麼)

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

- 步驟 7 是「加」、步驟 8 是「整理」，順序不可反；**步驟 7 跳過不代表步驟 8 跳過**（gate 只確認有寫、不確認寫得對）
- 步驟 3、4、8 從段落起點算整段，只看最後一個 commit 會漏
- 步驟 4 用 Workflow 平行派最少 3 個審查者；diff 全是資料、設定、註解或文件，或已被機械檢查完全覆蓋時不派、改成自己逐條核對（細則：`skills/dd-loop/SKILL.md`）
- 要跨好幾段的工作先交給 `task-planner` 拆段落，草稿先過 `plan-review`
- 要花多少（審查、主對話 context）：見[架構文件「要花多少」](DD_PIPELINE_ARCHITECTURE.md#要花多少)

![claude-dd 使用流程](diagrams/claude-dd-usage-flow.zh-TW.gif)

![claude-dd 8 步開發迴圈](diagrams/claude-dd-dev-loop.zh-TW.gif)

![claude-dd 大工作怎麼跑](diagrams/claude-dd-task-planner.zh-TW.gif)

![claude-dd 計畫怎麼審（plan-review）](diagrams/claude-dd-plan-review.zh-TW.gif)

### CLAUDE.md 維護規則（pre-commit gate 強制）

- 每個含程式碼的資料夾都要有 `CLAUDE.md`，改碼時同批更新；上層有沒有跟著更新，**gate 不檢查**
- 只對程式碼副檔名觸發，排除 `node_modules`、`dist`、`.screenshots`、`migrations` 等目錄
- 檢查點 commit（步驟 2）可用 `SKIP_DOC_CHECK=1 git commit`；最終 commit（步驟 6）必須全過。SKIP 只是延後：之後第一個正常 commit（就算沒改程式碼）沒補上一樣擋
- `git commit --no-verify`／`-n` 由 `gate-guard` 擋下：它只擋 Claude，你自己在終端機打擋不到；全域安裝，沒掛 gate 的專案也擋（要有 `jq` 或 `python3`，兩個都沒有時放行）
- 暫停：`/dd-stop on`／`off`／`status`。只在這個 clone 生效，是延後不是豁免；gate 那一半由腳本擋，Claude 那一半靠它照聲明做，已開著的對話要重開才讀得到；暫停中你自己在終端機的 commit 也放行；同 repo 的其他 worktree 一起暫停
- 記憶檔名自動偵測：根目錄 `CLAUDE.md` 只有一行 `@AGENTS.md` 時，gate 改認 `AGENTS.md`，並要求這次 commit 碰到的每份 `AGENTS.md` 旁邊、以及改了程式碼的目錄，都有那份一行的 `CLAUDE.md`（實測一次：上層有 `CLAUDE.md` 時，Claude Code 靠它才載入子目錄的 `AGENTS.md`；已知限制：從專案的子目錄用 `claude -p` 開時，實測上層的一行檔沒有把 `AGENTS.md` 帶進來；互動 session 沒有量，見 `UPGRADING.md`）；其他情況認 `CLAUDE.md`。既有專案用 `/dd-agents` 轉
- 記憶檔名也可以自己指定，有設就不走自動偵測：`git config --local dd.docfile <檔名>`（只讀 `--local`，每個 clone 各自設，global 與 `-c` 都不生效；只收單純檔名、不能是程式碼檔名，否則每次 commit 都 `exit 1`；設成 `AGENTS.md` 的注意事項見[架構文件「核心工作法」](DD_PIPELINE_ARCHITECTURE.md#核心工作法8-步開發迴圈)）
- gate 腳本不在時（協作者沒裝）只警告不擋；pre-commit 套件、lefthook 要自己貼 `/dd-init` 給的設定；husky v9 由 `/dd-init` 寫進 `.husky/pre-commit`
- 為什麼要每個目錄一份、代價與不想要 gate 怎麼辦：見[架構文件「為什麼要巢狀 CLAUDE.md」](DD_PIPELINE_ARCHITECTURE.md#為什麼要巢狀-claudemd)

## 指令一覽

| 指令 | 說明 |
|------|------|
| `/dd-init` | 初始化專案：蓋章 8 步迴圈到專案記憶檔（新專案建 `AGENTS.md` 加一份只寫 `@AGENTS.md` 的 `CLAUDE.md`；已經有全文 `CLAUDE.md` 的專案照舊蓋在它上面，`CLAUDE.md` 只有那一行的專案蓋在 `AGENTS.md`）、掛 pre-commit gate、建 `.screenshots/`（僅在專案有前端時；純後端/CLI 跳過）、檢查 plugin 依賴 |
| `/dd-stop on`／`off`／`status` | 暫停、恢復這個專案的 8 步迴圈（步驟 3–8）與 pre-commit gate，或看現況。暫停期間只做實作、測試與 commit；欠下的 `CLAUDE.md` 恢復後要補 |
| `/dd-agents`（可加 `--exclude <路徑>`） | 把這個專案的記憶檔從 `CLAUDE.md` 轉成 `AGENTS.md`：內容搬到同目錄的 `AGENTS.md`，原地留一行 `@AGENTS.md` 的 `CLAUDE.md`。先列清單、問過才轉，轉完開一個 commit、不 push；檔案內文不改；開著的對話要重開 |
| `/client-quote <需求文字或資料夾> [開發價、維護價]` | 幫業者需求估價，產出兩份報價單。只寄 `client.md`；`internal.md` 有成本與毛利，不要寄。第一次會問費率，存在 `~/.config/client-quote/`。舊案驗證：`/client-quote 驗證 <舊案資料夾>`。需要 Python 3.9 以上 |
| `/output-style ADHD` | 開啟 ADHD 回覆風格（先求短、預設一則最多 10 行，第一句是動作、步驟編號、每輪講進度、清單短、無開場收尾、繁中白話）；`/output-style default` 關閉。Claude Code 啟動時才讀風格檔，裝好要重開。只對目前專案生效（寫進 `.claude/settings.local.json`）；要全專案預設，在 `~/.claude/settings.json` 設 `"outputStyle": "ADHD"` —— 但專案層 `.claude/settings*.json` 的 `outputStyle` 會蓋過它 |

## Promoted Skills（預設部署，14 個）

> 「Promoted」指該元件有實證使用紀錄，因此預設部署。唯一的例外是 `gate-guard`：它是 gate 的防護，不是「用過才收」的 skill。

| Skill | 說明 |
|-------|------|
| client-quote | 業者需求估價：算工時、時程與報價，產出內部與業者版兩份報價單（user-invoked，用法見「指令一覽」） |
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

安裝腳本只檢查不安裝；設在 user scope 才算裝好。檢查方式、退化狀態與限制見[架構文件「MCP 檢查」](DD_PIPELINE_ARCHITECTURE.md#mcp-檢查)。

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

另外，其他來源寫進 `~/.claude/skills/` 的殘留要手動清：見[架構文件「清理外部殘留（手動）」](DD_PIPELINE_ARCHITECTURE.md#清理外部殘留手動)。

## 授權

MIT License

vendored 內容，各自附上游授權檔：

| 路徑 | 授權 | 上游 |
|------|------|------|
| `skills/writing-great-skills/LICENSE.txt` | MIT | [mattpocock/skills](https://github.com/mattpocock/skills) — `agents/code-reviewer.md` 的 Fowler smell baseline 章節改編自同一來源 |
| `skills/frontend-design/LICENSE.txt` | Apache-2.0 | 有歸屬／NOTICE 要求 |
| `skills/tech-diagram-gif/LICENSE.txt` | MIT | fireworks-tech-graph contributors（只借風格規範，借了哪幾條見該檔） |
| `skills/self-improving-agent/LICENSE` | MIT | Reza Rezvani |
| `agents/LICENSE.txt` | Apache-2.0 | [anthropics/claude-plugins-official](https://github.com/anthropics/claude-plugins-official) —— `agents/code-simplifier.md` 與官方 `code-simplifier` plugin 的同名檔只差 frontmatter 的 model 與一行改動說明；`agents/code-reviewer.md` 是改過的檔，只有一部分行與官方 `pr-review-toolkit`、`feature-dev` 的同名檔相同（比對指令與行數見該檔）；`code-reviewer.md` 與 `senior-devops.md` 另各有一段改編自 [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills)（MIT）的概念 |
| `skills/security-audit/LICENSE.txt` | MIT | [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)（Cloudflare, Inc.） |
| `output-styles/LICENSE.txt` | MIT | [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd)（只借規則，逐節去向見該檔） |
| `rules/LICENSE.txt` | MIT | [affaan-m/ECC](https://github.com/affaan-m/ECC)（只借 `skills/api-design` 的概念）與 [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills)（只借冪等與資料庫改結構的概念）；逐條來源見該檔 |
| `skills/client-quote/LICENSE.txt` | MIT（自製） | 只借概念：[Leanware-io/software-estimation-skills](https://github.com/Leanware-io/software-estimation-skills)（MIT）、[ecappa/web-dev-estimation](https://github.com/ecappa/web-dev-estimation)（宣告 Apache-2.0，沒附授權全文）；借了哪些見該檔 |

收編規則見 [CLAUDE.md「第三方 Skill / Agent 收編檢查清單」](CLAUDE.md)。

## 貢獻

歡迎提交 Issue 和 Pull Request！
