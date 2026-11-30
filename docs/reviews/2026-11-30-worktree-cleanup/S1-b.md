# S1-b（sonnet-sync，sonnet（agent 定義））

## 派工

```
你是程式碼審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：起點 d0655ac 到 HEAD 的整段 diff，已寫成檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1wt-diff.txt（75 行，最後一行是 <<<diff 檔結束>>>）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷）。工作目錄與 HEAD 相同，被改的檔可直接讀。
內容：全域 CLAUDE.md 模板 §5.2 加一條「自己開的 git worktree 做完要自己清」、CHANGELOG 未發布條目、一份實測紀錄。
職責：找漏洞，每條附證據（路徑:行 或指令與輸出），沒證據不算。分 Critical / Important / Smells。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 宣稱了「讓 X 不再發生」的規則與實測結果）。
重點：專案文件規定要同批改的地方有沒有漏（根目錄 CLAUDE.md、DD_PIPELINE_ARCHITECTURE.md、README 兩份、UPGRADING.md、/dd-init 蓋章區塊、install 第 7 步；grep「同批」「手動同步」「全域模板」），以及 CHANGELOG 格式規則
只用手上的資料判斷：只讀檔、grep、git log；不要跑 claude -p、不要建 worktree。需要外部查證的列出來交回。
報告格式：發現（分級）、Not reported（看過但不報的與原因）、What I ran（跑過的指令）。
```

## 發現

Critical 0 / Important 0 / Smells 0。範圍：d0655ac..HEAD（全域模板 §5.2、CHANGELOG 未發布、docs/measurements/2026-11-30-worktree-cleanup.md）。沒有一條同時有失敗情境與證據，所以都不報。

發現：無。

「同批要改」的逐項核對：
- 根目錄 CLAUDE.md、DD_PIPELINE_ARCHITECTURE.md、兩份 README、UPGRADING.md：只動 §5.2 一條規則，沒有改部署陣列、元件數、步數或 §3.9。`git grep` 這幾份都沒有引用 §5.2 的文字，不用同批改。README 提到 worktree 的只有 `/dd-stop` 與 worktree-manager 表格，跟新規則不衝突。
- /dd-init 蓋章區塊：沒動 `commands/dd-init.md`，不用跳 `dd-loop-rev`。
- install 第 7 步：全域模板整份部署。`tests/test-install.sh` 用 `cmp` 比對模板與部署結果（140、598 行），不是寫死的內容。CI 只對模板的 §7.2、§3.9 做結構檢查，§5.2 不在範圍內。
- CHANGELOG：
  - 條目寫在 `## 未發布`，沒有動已發布區塊。最新 tag 是 v1.6.20，上一個 commit d0655ac 剛整理成 1.6.20，所以新開未發布區塊是對的。
  - 格式與既有條目同型（`### Changed`、粗體標題加日期）。
  - 條目裡的數字（沒有規則 0／2、第一版 0／2、第二版 3／3）與 measurements 檔表格一致。
- `skills/worktree-manager/SKILL.md` 的「收尾」與新規則一致：都用 `status --porcelain --ignored`，都不加 `--force`，分支都由使用者決定。

lessons.md 對照：
- 「0 紅／無輸出」那條：實測有負對照，舊模板且沒記憶的臂 n1、n2 為 0／2，所以不是實驗自己造成的假綠。
- 「識別符 grep」那條：`git grep` 查過 §5.2、`isolation: worktree`、`git worktree`，沒有 HEAD 上不成立的敘述。
- 「機制三件事」那條：規則是給模型讀的文字，不是檔案機制，三件都不適用。

Not reported（看過但不報）：
- 規則寫進 §5.2「Commit 時機」小節，主題是 worktree 清理，位置略偏。純放置問題，沒有後果。
- 規則與 CHANGELOG 都寫「含 subagent `isolation: worktree` 留下的」，但測量檔「沒驗證」那節自己寫了這項沒測。這是誠實揭露，不算過度宣稱。
- opus、haiku 沒測，worktree 內有未 commit 改動時會不會先問也沒測。已在「沒驗證」揭露。

需外部查證，我沒做（交回）：
- 測量檔的「t 臂 permission_denials 都是 0」「每發約 0.14–0.17 美元」，repo 內沒有原始輸出。查證要看 scratchpad 的臂輸出（stream-json）。
- 測量檔列的 `claude -p` 旗標（含 `--max-budget-usd`、`--no-session-persistence`）是否合法。我只讀檔，沒跑 claude。

What I ran：
- Read 診斷檔與 `~/.claude/skills/dd-loop/lessons.md` → 讀完整份
- `git grep -n 'git add -A\|不主動 push\|§5\.2'`（排除 docs/reviews、docs/measurements）→ §5.2 只在模板與 CHANGELOG 歷史條目，沒有別處引用
- `git grep -n worktree`（templates、commands、兩份 README、UPGRADING、ARCHITECTURE、根目錄 CLAUDE.md、dd-loop）→ 無衝突敘述
- `git grep -n 'templates/global/CLAUDE.md' -- .github tests` → CI 只檢查 §7.2、§3.9，測試用 cmp
- `git show --stat HEAD~1 HEAD`、`git tag`、`sed -n 1,16p CHANGELOG.md`、`git log -3 -- CHANGELOG.md` → 確認未發布區塊位置與 v1.6.20 已發版
- `sed -n 5,80p skills/worktree-manager/SKILL.md` → 與新規則一致
- 一個 `ls -d` 因我的參數寫錯回 "No such file or directory"，與本次審查無關。

## 處置

- 無發現；需外部查證的兩項（denials、費用、旗標）主對話用 scratchpad 的 jsonl 核過，見 S1-judge.md
