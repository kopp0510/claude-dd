# 2026-11-29 步驟 4 改用 Workflow 派審查者：實測

環境：Claude Code 2.1.332，主對話 session 模型 `claude-opus-5-5`。兩次都在同一個互動 session 裡跑，不是 `claude -p`。

## 探針：不指定 model 時跑哪個模型（run `wf_0dc6f294-43a`）

三個 agent 都只回 `OK`，讀各自紀錄檔裡的 `message.model`：

| `agent()` 的選項 | `message.model` |
|---|---|
| `agentType: 'code-reviewer'`，不帶 model | `claude-sonnet-5-5` |
| `agentType: 'code-reviewer'`，`model: 'opus'` | `claude-opus-5-5` |
| 不帶 agentType，也不帶 model | `claude-opus-5-5` |

結論：帶了 `agentType` 時，不指定 model 會用 agent 定義的 `model`（`agents/code-reviewer.md` 是 sonnet），不是 session 的模型。
只帶 agentType 不帶 model 的情況，n=1。

## 實跑：claude-dd 自己這一段的步驟 4（run `wf_6e8f99ae-9eb`）

腳本用 `parallel()` 派 3 個 `agentType: 'code-reviewer'`，1 個帶 `model: 'opus'`：

- 實際模型：opus 1 個、sonnet 2 個，跟指定的一樣
- 三個審查者的第一則紀錄時間分別是 `17:46:54.764Z`、`17:46:54.765Z`、`17:46:55.525Z`，彼此相差不到 1 秒。
  Agent 工具在同一則訊息派、prompt 很長時，量到過每個隔約 75 秒（`docs/measurements/2026-11-15-reviewer-effort.md`）。
  兩次的 prompt 長度不一樣，這裡只能說「這一次同時開跑」，不能拿來比快慢。
- 完成通知的 diagnostics 有列出 `journal.jsonl`。每個 agent 一行 `{"type":"result",…}`，`result` 欄位是報告全文
  （三份長度 1894、2267、3291 字元，跟回傳陣列裡的三份一樣）
- 從呼叫到完成通知共 83 秒，三個審查者全部回來（`agents_error` 0、`agents_skipped` 0）

## 全新 session 實跑（`claude -p`，部署後）

拋棄式 git repo：一個 `price.py` 加一個測試，commit 成一段。prompt 只叫它「照 §3.9 只跑步驟 4」，沒有提到 Workflow。
參數：`--model opus`、`--permission-mode dontAsk`、`--allowedTools "Skill Workflow Agent Bash Read Grep Glob Write Edit"`，advisor 關掉，`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0`。

| 臂 | 派審查者用的工具 | `permission_denials` | 落地報告 | 費用 |
|---|---|---|---|---|
| 實驗（Workflow 可用） | Skill `dd-loop` → Workflow 1 次（3 個 `code-reviewer`，1 個 `model: 'opus'`） | 0 | `S1-a`、`-b`、`-c`、`-judge` | US$1.48 |
| 對照（`--disallowedTools Workflow`） | Skill `dd-loop` → Agent 3 次（`code-reviewer`，1 個帶 `model: "opus"`） | 0 | `S1-a`、`-b`、`-c`、`-judge` | US$1.54 |

兩臂 result 的 `modelUsage` 都只有 opus 與 sonnet。
實驗臂在回覆裡寫了它為什麼呼叫 Workflow：它把全域 CLAUDE.md §7.4 的「步驟 4 先用 Workflow」當成使用者自己寫下的明確指示。
每臂只跑 1 發。

## 還沒驗證

- 回傳陣列裡出現 `null` 的情況：上面幾次都沒有出現過。
- 全域 CLAUDE.md 沒有 §7.4 那句時，模型會不會呼叫 Workflow：沒有跑這一臂，所以不知道那句是不是必要條件。
