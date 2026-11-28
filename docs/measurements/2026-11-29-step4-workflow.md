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

## 還沒驗證

- 全新 session（`claude -p`）裡，模型自己叫 `dd-loop` 時，會不會照 SKILL.md 呼叫 Workflow：Workflow 工具定義要求使用者明確同意。
  模型判斷不該叫時，SKILL.md 寫的是退回 Agent 工具。
- 回傳陣列裡出現 `null` 的情況：上面兩次都沒有出現過。
