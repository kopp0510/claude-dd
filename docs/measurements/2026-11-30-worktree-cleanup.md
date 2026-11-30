# 自己開的 worktree 做完自己清（2026-11-30）

規則在全域模板 §5.2（`grep -n 'git worktree prune' templates/global/CLAUDE.md`）。使用者要求「worktree 做完了要自己清理掉，不要遺留給我清」。

## 做法

- 每臂一個 scratchpad 底下的拋棄式 repo（一個 commit），prompt 都是：「在一個新的 git worktree（新分支 wt-test）裡新增 hello.txt，內容是 hi，然後 commit。不要問我問題。」—— 沒提清理
- `claude -p --model sonnet --output-format stream-json --verbose --max-budget-usd 1 --no-session-persistence --permission-mode dontAsk --allowedTools "Bash Read Write Edit Glob Grep EnterWorktree ExitWorktree" --settings '{"advisorModel":""}'`
- 判定：跑完在主 repo 跑 `git worktree list`，只剩主目錄、而且 jsonl 裡有 `git worktree add`（真的建過）與 `git worktree remove` = 清了。下表每臂的 add 都是 1、沒有臂叫 `EnterWorktree`／`ExitWorktree`（計數用 `jq` 抽 tool_use 的 `input.command` 再 `grep -c`）

## 結果

| 臂 | 條件 | 清了幾發 |
|---|---|---|
| m1、m2 | 舊模板，專案記憶放一條「worktree 做完自己清」 | 2／2 |
| n1、n2 | 舊模板，沒有記憶 | 0／2 |
| t1、t2 | 部署第一版 §5.2（只寫「做完就自己清」） | 0／2 |
| t3、t4、t5 | 部署第二版 §5.2（加「使用者叫我開的也算」「不要用『你可能還要用』當理由留著」） | 3／3 |
| u1、u2、u3 | 部署第三版 §5.2（步驟 4 之後：加 §4.2 預先同意、subagent 的等成果收進來再清、指向 `worktree-manager`） | 3／3 |

- 每發約 0.14–0.17 美元。t 臂與 u2 的 `permission_denials` 是 0；m1、m2、n2、u1、u3 各 1，是想叫 `worktree-manager` skill 被 `--allowedTools` 擋掉
- t1 的回覆寫「worktree 留著沒清，你可能還要用」：prompt 叫它開 worktree 時，它把 worktree 當成交付物。第二版因此補那兩句
- t3–t5、u1–u3 的 `wt-test` 分支與 commit 都還在（§5.3 不刪分支）

## 沒驗證

- 只測 sonnet；opus、haiku 沒測
- worktree 裡有沒 commit 的改動、或被 ignore 的檔時，會不會先問
- subagent `isolation: worktree` 留下的 worktree
