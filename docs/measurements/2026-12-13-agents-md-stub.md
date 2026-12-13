# 一行 `@AGENTS.md` 的 CLAUDE.md 會不會把 AGENTS.md 帶進 context（2026-12-13）

要回答的事：專案記憶檔改成「內容放 `AGENTS.md`、同目錄留一份只寫 `@AGENTS.md` 的 `CLAUDE.md`」之後，Claude Code 讀不讀得到；子目錄少了那一行檔時讀不讀。
設計文件：`docs/designs/2026-12-13-agents-md-design.md`。

## 做法

- Claude Code 2.1.346，`--model haiku`，全新 `claude -p`，每種情況 2 發。旗標：`--permission-mode dontAsk --allowedTools "Read" --strict-mcp-config --settings '{"advisorModel":""}' --no-session-persistence`。
- cwd 是本 repo 底下臨時建的 `.agents-probe/proj/`（不放 scratchpad：那裡 cwd 的記憶檔不載入，見同層 `CLAUDE.md`「已知的坑」），跑完刪掉。所以本 repo 根目錄的 `CLAUDE.md` 也在它的上層。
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
