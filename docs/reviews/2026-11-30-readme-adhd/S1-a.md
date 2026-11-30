# S1-a（opus-claims，opus（claude-opus-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審查範圍：段落 S1，git diff cb5b2b4..47ed0e8（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1r/diff.md。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段做的事：兩份 README「安裝會改到什麼」各加一條描述全域模板 §5.2 的 worktree 清理規則；根目錄 CLAUDE.md「注意事項」加一條同步點；CHANGELOG 未發布那條補一句；設計文件進度表標 IN_PROGRESS。
規則原文在 templates/global/CLAUDE.md §5.2（grep -n 'git worktree prune' templates/global/CLAUDE.md），清法細節在 skills/worktree-manager/SKILL.md「## 收尾」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：新加的每一句宣稱，逐句對照 §5.2 原文與 worktree-manager「收尾」，找意思被改掉、條件掉了或多了的地方（例如「不先問」「你叫它開的也算」「只限這種目錄」「分支不刪」、英文版與中文版是否同義）；以及 CLAUDE.md 新同步點列的指令與路徑是否存在、對得上。

## 發現

Critical 0 / Important 1 / Smells 0 — 段落 S1，git diff cb5b2b4..47ed0e8（README.md、README.zh-TW.md、CLAUDE.md、CHANGELOG.md、docs/designs/2026-11-30-readme-adhd-design.md）

[Important] /Volumes/T7/home/project/my_project/claude-dd/README.md:72 與 /Volumes/T7/home/project/my_project/claude-dd/README.zh-TW.md:73：兩份新加的條目都漏了 §5.2 的兩個條件，英文版另外還把一個條件講得比原文絕對。
  漏的條件：①「使用者說要留才留」（templates/global/CLAUDE.md:444）②「subagent `isolation: worktree` 有改動而留下的，等它的成果收進來（merge、cherry-pick 或使用者說不要）再清」（同檔:445）。英文版的 "it never deletes the branch" 比原文的「分支照 §5.3 不刪」更絕對：§5.3 寫的是「使用者明確要求才可」，不是永遠不刪；中文版「分支不刪」沒有這個問題。
  Failure：這一節叫「安裝會改到什麼」，是寫給安裝前的人看的揭露。讀者讀到的是「回報前一律刪、不先問」，看不出自己可以叫它留著；subagent 留下的 worktree 是等成果收進來才清，不是回報前就清，讀者會對不上自己看到的情形。
  Evidence：上面引的那幾行，跟 README.md:72 的 "remove each worktree directory it created ... before reporting back, without asking"、README.zh-TW.md:73 的「在回報之前，自己移除…不先問」對照。

逐句核過、沒有問題的：
- 「你叫它開的也算」：兩份 README 都有，對得上 :443。
- 「只限這種 worktree」：英文 "that one kind of deletion"、中文「這一種刪除」，對得上 :446。
- 先問的條件（還沒 commit 的改動、只存在那裡的被 ignore 檔、`.env` 舉例）：對得上 :448，也對得上 worktree-manager「收尾」的 `!!` 段。
- CLAUDE.md 新同步點：列的三個指令（`status --porcelain --ignored`、`worktree remove`、`prune`）在 §5.2 與 skills/worktree-manager/SKILL.md「## 收尾」都有；§5.2 :446 確實指向「收尾」；`grep -n 'worktree' README.md README.zh-TW.md` 跑得出那兩條；docs/measurements/2026-11-30-worktree-cleanup.md 這個檔存在。
- CHANGELOG 補的那句屬實。進度表那一列符合規則區塊的格式。

What I ran
- Read …/scratchpad/s1r/diff.md（77 行，整份讀完）→ 拿到 diff 與第 ④ 節已跑的驗證
- `grep -n 'worktree' templates/global/CLAUDE.md`；awk 抽 skills/worktree-manager/SKILL.md「## 收尾」那段；`grep -n 'worktree' README.md README.zh-TW.md`；`ls docs/measurements/2026-11-30-worktree-cleanup.md` → 都有結果，檔案存在
- `sed -n 440,450p templates/global/CLAUDE.md`；`grep -n '^## ' README.md`；`sed -n 60,70p README.md` → §5.2 原文與 README 上下文

Not reported
- §5.2 有「回報前跑 `git worktree list` 確認」，worktree-manager「收尾」沒有這一步。這是兩份既有檔案原本就不一致，不是這段 diff 改出來的；新同步點也沒把 `list` 列進要一起改的指令，所以不算錯。
- 沒重跑第 ④ 節的 grep 斷言與 lint job。

## 處置

- 採納：兩份 README 補上「你說要留才留」與 subagent 等成果收進來再清；英文的 never deletes the branch 改成 unless you ask (§5.3)，中文改「照 §5.3 不刪（你明確要求才刪）」。Not reported 的 `git worktree list` 不一致：既有兩檔原本就有，不在這段改
