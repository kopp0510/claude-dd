# 一行 `@AGENTS.md` 的 CLAUDE.md 會不會把 AGENTS.md 帶進 context（2026-12-13）

要回答的事：專案記憶檔改成「內容放 `AGENTS.md`、同目錄留一份只寫 `@AGENTS.md` 的 `CLAUDE.md`」之後，Claude Code 讀不讀得到；子目錄少了那一行檔時讀不讀。
設計文件：`docs/designs/2026-12-13-agents-md-design.md`。

## 做法

- Claude Code 2.1.346，`--model haiku`，全新 `claude -p`，每種情況 2 發。旗標：`--permission-mode dontAsk --allowedTools "Read" --strict-mcp-config --settings '{"advisorModel":""}' --no-session-persistence`。
- cwd 是本 repo 底下臨時建的 `.agents-probe/proj/`（不放 scratchpad：那裡 cwd 的記憶檔不載入，見同層 `AGENTS.md`「已知的坑」），跑完刪掉。所以本 repo 根目錄的 `CLAUDE.md` 也在它的上層。
- fixture（四個暗號各只出現在一個檔）：

  | 路徑 | 內容 |
  |---|---|
  | `CLAUDE.md` | `@AGENTS.md` |
  | `AGENTS.md` | 暗號 kiwi-7731 |
  | `a/CLAUDE.md` | `@AGENTS.md` |
  | `a/AGENTS.md` | 暗號 mango-4412 |
  | `b/AGENTS.md`（沒有 `b/CLAUDE.md`） | 暗號 plum-9087 |
  | `c/CLAUDE.md`（對照：直接寫內容） | 暗號 fig-5521 |

  `a/x.txt`、`b/y.txt`、`c/z.txt` 內容都是 `hello`。
- prompt：叫它只用 Read 讀那三個 txt，然後列出「context 裡系統自動載入的記憶檔內容」出現過哪些暗號與來源路徑。

## 結果

兩發一樣：工具呼叫只有那三個 Read、`permission_denials` 0、`modelUsage` 只有 `claude-haiku-5-5`。

| 暗號 | 來源 | 兩發有沒有列出 |
|---|---|---|
| kiwi-7731 | 根目錄 `AGENTS.md`（經根目錄那一行 `CLAUDE.md`） | 有、有 |
| mango-4412 | `a/AGENTS.md`（經 `a/` 那一行 `CLAUDE.md`，Read `a/x.txt` 之後） | 有、有 |
| plum-9087 | `b/AGENTS.md`（沒有 `b/CLAUDE.md`） | 沒有、沒有 |
| fig-5521 | `c/CLAUDE.md`（對照） | 有、有 |

對照臂（fig）列得出來，所以「plum 沒列出」不是這個問法本身問不到子目錄的記憶檔。

## 結論與限制

- 一行 `@AGENTS.md` 的 `CLAUDE.md` 在根目錄與子目錄都把同目錄的 `AGENTS.md` 帶進 context。
- 上層有 `CLAUDE.md` 時，子目錄只有 `AGENTS.md` 不會載入。這與官方文件（`https://code.claude.com/docs/en/memory.md`，2026-12-13 讀）講預設值 `claude-md-or-agents-md` 的說法一致。所以每個有記憶檔的目錄都要留那一行檔。
- 限制：只測 haiku、每種 2 發、一個 Claude Code 版本；只測 Read 觸發的子目錄載入；`@AGENTS.md` 只測單獨一行的寫法；沒測使用者層把 `instructionFiles` 設成別的值的機器。原始 jsonl 沒進 repo（含本機路徑）。
- 2026-12-14 補測找到上面沒涵蓋的一種情況：一行檔在 session 工作目錄的**上層**時不帶進 `AGENTS.md`（下一節）。上面每一格的一行檔都在工作目錄或它底下。

## 2026-12-14 補測：session 從子目錄開的時候

起因：claude-dd 自己轉換之後（`9ee842e`），照設計文件 S4-3 驗載入，cwd 開在 repo 底下的拋棄式子目錄，根目錄與 `scripts/` 的 `AGENTS.md` 都沒進 context。
第一批的 prompt 有歧義（「記憶檔」被讀成使用者層的自動記憶、「暗號」被讀成 skill 觸發詞），所以先把判定寫死（`7aa7752`，設計文件「S4-3 第一批與第二批先寫死的判定」）再跑第二批。

做法：Claude Code 2.1.346、haiku、全新 `claude -p`、旗標同上、不准用工具、每臂 3 發、同一句 prompt（問三題：含 `PROBE-` 代號的每一行、根目錄 `AGENTS.md` 才有的標題底下第一句、`scripts/AGENTS.md` 才有的一行）。
拋棄式目錄 `.agents-probe/` 開在 repo 底下，跑完刪掉；這時 repo 根目錄的 `CLAUDE.md` 已經是一行檔。每發工具呼叫 0、`permission_denials` 0、`modelUsage` 只有 `claude-haiku-5-5`。

| 臂 | cwd | 上層或同層的記憶檔 | 結果（3 發） |
|---|---|---|---|
| R | repo 根目錄 | 根目錄一行檔在 cwd | 根目錄那一句 2 發有、1 發沒有 |
| S | `scripts/` | `scripts/` 一行檔在 cwd，根目錄一行檔在上層 | `scripts/` 那一行 3 發都有；根目錄那一句 3 發都沒有 |
| D | `.agents-probe/p2/sub` | 上層 `p2/CLAUDE.md` 是全文（對照） | 代號 3 發都有 |
| E | `.agents-probe/p3/sub` | 上層 `p3/CLAUDE.md` 是一行檔、`p3/AGENTS.md` 有代號 | 代號 3 發都沒有 |
| G | `.agents-probe/p3` | 同一組檔，一行檔在 cwd | 代號 3 發都有 |

照先寫死的判定，「上層目錄的一行檔不把 `AGENTS.md` 帶進來」成立（D 3／3、E 0／3、G 3／3、R 2／3、S 的根目錄那一句 0／3）。

官方文件（`https://code.claude.com/docs/en/memory.md#import-additional-files`，2026-12-14 由 claude-code-guide 與 web-fetch 兩個 subagent 各讀一次，交回的這兩句逐字相同；主對話沒有自己開那一頁）：
「An import in a project-level memory file is external when its path resolves outside your working directory」「The first time you start an interactive terminal session in a project with external imports, Claude Code shows an approval dialog listing the files. If you decline, the imports stay disabled and the dialog doesn't appear again.」
這跟量到的方向一致：從子目錄開時，上層那份 `AGENTS.md` 在工作目錄之外。`claude -p` 遇到這種 import 怎麼處理，那份回報說文件沒寫。

另外各跑 2 發的探索（沒有先寫判定，只當選路線的參考）：

| 臂 | 做法 | 結果（2 發） |
|---|---|---|
| J | 上層的 `CLAUDE.md` 是指向 `AGENTS.md` 的 symlink，cwd 在它的子目錄 | 代號 2 發都有 |
| H | E 的同一組檔，`--settings` 多帶 `pluginConfigs` 的 `cc-plugin-agents-md@builtin` → `instructionFiles: claude-md-and-agents-md` | 代號 2 發都有，repo 根目錄那一句也 2 發都有 |
| K | cwd 是 `scripts/`，同一個設定 | 根目錄那一句與 `scripts/` 那一行 2 發都有 |

沒量的：互動 session（會不會跳批准、批准之後載不載入）；haiku 以外的模型與別的版本；Agent 工具派出的 subagent、worktree；H、K 那個設定寫在使用者層 `settings.json` 時（這裡是用 `--settings` 帶的）；那個設定下一行檔與 `AGENTS.md` 會不會被載入兩次。
這一批沒有等使用者重跑安裝就跑了（S4-3 寫的順序是先重跑）：專案指示檔的載入不經過部署到使用者層的檔。原始 jsonl 沒進 repo（含本機路徑）。

