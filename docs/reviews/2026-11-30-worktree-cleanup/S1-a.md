# S1-a（sonnet-claims，sonnet（agent 定義））

## 派工

```
你是程式碼審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：起點 d0655ac 到 HEAD 的整段 diff，已寫成檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1wt-diff.txt（75 行，最後一行是 <<<diff 檔結束>>>）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷）。工作目錄與 HEAD 相同，被改的檔可直接讀。
內容：全域 CLAUDE.md 模板 §5.2 加一條「自己開的 git worktree 做完要自己清」、CHANGELOG 未發布條目、一份實測紀錄。
職責：找漏洞，每條附證據（路徑:行 或指令與輸出），沒證據不算。分 Critical / Important / Smells。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 宣稱了「讓 X 不再發生」的規則與實測結果）。
重點：新規則每一句的事實宣稱：引用的指令行為（git worktree remove 遇到未 commit 或被 ignore 的檔）、isolation: worktree 沒改動自動刪、§5.3 不刪分支，對照 skills/worktree-manager/SKILL.md 與 repo 內其他文件；措辭有沒有自相矛盾或條件漏掉
只用手上的資料判斷：只讀檔、grep、git log；不要跑 claude -p、不要建 worktree。需要外部查證的列出來交回。
報告格式：發現（分級）、Not reported（看過但不報的與原因）、What I ran（跑過的指令）。
```

## 發現

Critical 0 / Important 2 / Smells 0 — d0655ac..HEAD（模板 §5.2 新增項、CHANGELOG 未發布、docs/measurements/2026-11-30-worktree-cleanup.md）

[Important] templates/global/CLAUDE.md:441-447 新規則叫 Claude 自己 `git worktree remove`（刪整個目錄），卻沒說明它與 §4.2 的關係
  Failure: §4.2 規定「刪除檔案/目錄」執行前必須等使用者明確同意，而 §0 的排序是 §2、使用者對話指示、專案 CLAUDE.md、§3–§6。規則放在 §5.2，沒寫「這是 §4.2 的預先授權例外」。讀的模型可能照 §4.2 每次都停下來問，規則因此落空。也可能反過來，把「自己清」擴大解讀到其他目錄刪除。
  Evidence: §4.2 清單第一行是「`rm -rf`、刪除檔案/目錄」；§5.2 新項（447 行）只引用 §5.3，沒提 §4.2。實測的 5 臂都沒碰到這個衝突：prompt 是使用者叫它開 worktree，且沒有測「被擋」的情況。

[Important] templates/global/CLAUDE.md:441-446 對 `isolation: worktree` 的說明不完整，又與 worktree-manager 的收尾範圍不一致
  Failure: 規則叫 Claude「做完、回報之前就自己清」，範圍含 subagent 有改動而留下的 worktree。subagent 的成果通常是 worktree 裡還沒 commit 的改動，或是等主對話 review、merge 的分支。照「不加 --force」，`remove` 對 ` M` 與 `??` 會被 git 拒絕，規則只寫「還沒 commit 的改動先問使用者」，沒說誰來決定 commit 還是丟棄。主對話也可能在 review 前就把 subagent 的成果清掉。
  Evidence: `skills/worktree-manager/SKILL.md:9-11` 寫原生 `isolation: worktree` 已涵蓋「自動清理」，但只有沒改動的才會自動刪（diff 第 52 行 measurements 的「沒驗證」也承認「subagent isolation: worktree 留下的 worktree」沒測）。規則把這一類寫進去，卻零實測。
  另：`worktree-manager/SKILL.md:42` 說它自己步驟 6 寫的 `WORKTREE_INFO.md` 每次都會出現在 `??`。照這份新規則，用該 skill 開的 worktree 收尾一定會先問使用者，規則沒提這個預期。

Smells: 無（無新程式碼結構）。

Not reported:
- 「不加 --force、`??` 與 `!!` 的處理」：與 `skills/worktree-manager/SKILL.md:31-43` 一致（remove 對 ` M`/`??` 會拒絕，對 `!!` 不提示直接刪），未發現矛盾。
- 「回報前 `git worktree list` 確認只剩開工前就有的」：規則沒要求開工前先記錄 worktree 清單，只要求回報前核對。這是措辭小缺口，沒有失敗情境，所以不列。
- 「分支照 §5.3 不刪」：§5.3 有「刪除分支」，一致。
- 實測表的算術（m 2/2、n 0/2、t1-2 0/2、t3-5 3/3）與 CHANGELOG 說法一致；「沒驗證」節已揭露只測 sonnet、沒測「先問」分支、沒測 isolation。
- 實測數字（每發約 0.14–0.17 美元、`permission_denials` 次數）是 agent 自述，我沒有原始 jsonl 可核。
- 實測 `git worktree remove` 遇到 ignore 檔的行為，我引的是 SKILL.md 寫的實測紀錄（git 2.42.0 與 2.54.0，2026-10-19），沒有自己跑。

要外部查證（我不能做）：
1. 原生 `isolation: worktree` 有改動時會留下 worktree，還是自己處理。查 Claude Code 官方文件，或在拋棄式 repo 裡實跑一次，再看 `git worktree list`。
2. 規則引用 `git -C <path> status --porcelain --ignored` 的輸出格式，我只讀到 SKILL.md 的實測，沒有自己跑。

What I ran:
- Read /private/tmp/.../scratchpad/s1wt-diff.txt → 75 行，讀完
- Read ~/.claude/skills/dd-loop/lessons.md → 讀完整份，適用「diff 動到的每一個識別符各跑一次 git grep」那條
- `grep -n -i worktree skills/worktree-manager/SKILL.md` + Read 8-52 行 → 取得 SKILL 的收尾規則與原生優先說明
- `git grep -n -i isolation -- . ':!docs/reviews'` → 只有 CHANGELOG、measurements 與 worktree-manager 提到 `isolation: worktree`，沒有別處的矛盾敘述
- `grep -n '5\.3' -A8 templates/global/CLAUDE.md` → §5.3 禁止「刪除分支」，與新規則一致

## 處置

- Important 1（§4.2 衝突）：採納，§5.2 加一句「這是使用者對 §4.2「刪除檔案/目錄」的預先同意，只限這種 worktree 目錄」
- Important 2（subagent worktree 會在收成果前被清；`WORKTREE_INFO.md` 每次都會問）：前半採納，改成「等它的成果收進來（merge、cherry-pick 或使用者說不要）再清」；`WORKTREE_INFO.md` 照 skill 原本的「問的時候可以建議刪掉」，不另訂例外（另訂會跟 skill 衝突）
