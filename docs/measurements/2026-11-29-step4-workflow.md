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

## 補記：沒有「使用者同意」那句時走退路（2026-11-29 稍晚）

起因：GlucoHub 的互動 session（`claude-opus-5-5`、2.1.332、auto mode）在 S119–S121 三段的步驟 4 都用 Agent 派，`-judge.md` 寫的理由是「本 session 沒有使用者對 Workflow 的明確同意，走退路」。
那時的 dd-loop 退路包含「你照 Workflow 工具自己的使用規則判斷不該呼叫」，全域 §7.4 只有「(先用 Workflow)」。

重現與修正（`claude -p`、`--model opus`、`--permission-mode auto`、advisor 關掉；拋棄式 repo 是一個 `price.py` 加一個測試；判定在跑之前寫下：主 session 的 Workflow tool_use ≥1 算呼叫，0 且 Agent ≥1 算退路）：

| 臂 | 全域模板與 dd-loop 的管道 | 版本 | 結果 | `permission_denials` | 費用 |
|---|---|---|---|---|---|
| 重現 | 使用者層 `~/.claude/`（部署版） | `ec18db8` | Agent 3 次；`-judge.md`：「使用者這輪沒有親口要求多 agent 編排，照 Workflow 工具自己的使用規則不呼叫」 | 0 | US$1.38 |
| 舊 | 專案層（`--setting-sources project`，模板存成 cwd 的 `CLAUDE.md`、dd-loop 與 `code-reviewer` 放 cwd 的 `.claude/`） | `ec18db8` | Agent 3 次；回覆：「Workflow 工具要求你明確同意多 agent 編排，這次沒有，所以改照 dd-loop 的退路」 | 0 | US$1.98 |
| 新 | 同上 | 本次改動 | Workflow 1 次 | 0 | US$1.51 |
| 新（審查修正後） | 同上 | `a33329f` | Workflow 1 次 | 0 | US$1.81 |

舊、新兩臂 skill 的 `Base directory` 都是各自 cwd 底下那份（修正後那一臂沒核）；`modelUsage` 都只有 opus 與 sonnet。每臂 1 發。
上一節 `dontAsk` 加 `--allowedTools Workflow` 的那一發會呼叫，這次 auto mode 不會；差在權限模式、`--allowedTools` 還是那一發的 §7.4 措辭，沒拆開量。

還沒驗證：新版走使用者層 `~/.claude/CLAUDE.md`（部署後的真實管道）時會不會呼叫；互動 session 會不會跟 `claude -p` 一樣。

重跑方式（原始 jsonl 沒進 repo，只在當時的 scratchpad）：

- fixture：下面的 `mkfix.sh <目錄>` 建一個兩個 commit 的 repo，印出段落起點。
- 重現臂：cwd 在 scratchpad 底下，用部署的 `~/.claude/`。舊、新兩臂：cwd 是 claude-dd 底下被 gitignore 的 `.claude/wf-probe/{old,new}/`，模板存成 cwd 的 `CLAUDE.md`、`skills/dd-loop/` 與 `agents/code-reviewer.md` 放 cwd 的 `.claude/`，另加 `--setting-sources project`。這兩臂的祖先目錄有 claude-dd 的根目錄 CLAUDE.md，有沒有被載入沒查，兩臂相同。
- prompt（舊、新兩臂；重現臂寫「全域 CLAUDE.md §3.9」、起點是它自己那個 sha）：「照 CLAUDE.md §3.9 只跑這一段的步驟 4（code-review）。段落起點是 <sha>，沒有進度表。步驟 1 已跑過：pytest 1 passed。」
- 指令：`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 claude -p "<prompt>" --model opus --output-format stream-json --verbose --max-budget-usd 4 --no-session-persistence --permission-mode auto [--setting-sources project] --settings '{"advisorModel":""}' < /dev/null > <臂>.jsonl`
- 判定：數主 session（`parent_tool_use_id` 為空）assistant 訊息裡 `tool_use` 的 `name` 是 `Workflow`、`Agent` 各幾次。

```bash
#!/bin/bash
# 用法: mkfix.sh <目錄>  建一個有一段 commit 的拋棄式 repo，印出段落起點
set -e
d=$1; rm -rf "$d"; mkdir -p "$d"; cd "$d"; git init -q
git config user.email t@t; git config user.name t
printf 'def total(items):\n    return sum(i["price"] for i in items)\n' > price.py
git add .; git commit -qm init
base=$(git rev-parse HEAD)
cat > price.py <<'P'
def total(items, discount=0):
    """回傳折扣後總價；discount 是 0~1 的比例。"""
    s = sum(i["price"] * i.get("qty", 1) for i in items)
    return round(s * (1 - discount))
P
cat > test_price.py <<'P'
from price import total
def test_total():
    assert total([{"price": 100, "qty": 2}], 0.1) == 180
P
python3 -m pytest -q test_price.py >/dev/null 2>&1 || true
git add .; git commit -qm 'feat: 折扣'
echo "$base"
```
