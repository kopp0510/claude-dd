# S1-c（sonnet-facts，sonnet（claude-sonnet-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審查範圍：段落 S1，git diff cb5b2b4..47ed0e8（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1r/diff.md。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段做的事：兩份 README「安裝會改到什麼」各加一條描述全域模板 §5.2 的 worktree 清理規則；根目錄 CLAUDE.md「注意事項」加一條同步點；CHANGELOG 未發布那條補一句；設計文件進度表標 IN_PROGRESS。
規則原文在 templates/global/CLAUDE.md §5.2（grep -n 'git worktree prune' templates/global/CLAUDE.md），清法細節在 skills/worktree-manager/SKILL.md「## 收尾」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：每句事實宣稱自己 grep 核對（檔名、節名、指令、日期），以及新加的句子跟同一節前後文有沒有矛盾或重複。

## 發現

Critical 0 / Important 0 / Smells 1 — S1，cb5b2b4..47ed0e8（只有 commit 47ed0e8，全是文件）

Smell（判斷題，不是違規）
- 可能 Divergent 的措辭：README.md:72 與 README.zh-TW.md:73 寫「回報前自己移除它開的 worktree（你叫它開的也算）」，沒提 subagent `isolation: worktree` 那條要等成果收進來（merge、cherry-pick 或使用者說不要）才清。
  Failure：讀者以為 subagent 一收工 worktree 就會被刪。
  Evidence：templates/global/CLAUDE.md:445 寫「等它的成果收進來…再清」。這兩條 README 本來就是「改寫過的說法」，CHANGELOG 與 CLAUDE.md 同步點也都有涵蓋，所以只算 Smell。

逐項核對事實宣稱，全部對得上
- 全域模板 §5.2 在 templates/global/CLAUDE.md:443-448，內容有 `status --porcelain --ignored`、`worktree remove`、`worktree prune`、`worktree list`、不加 `--force`、「先問使用者」的條件（還沒 commit 的改動與只存在那裡的被 ignore 檔，例如改過的 `.env`），以及預先同意只限這種 worktree 目錄。
- 「分支不刪」：模板只在 §5.3 禁止刪分支。README 寫 never deletes the branch，沒有矛盾。
- skills/worktree-manager/SKILL.md「## 收尾」在第 27 行。它的步驟 1 是 `status --porcelain --ignored`，步驟 2 是 `remove` 加 `prune`，所以 CLAUDE.md 新條寫的指向與三個指令都對得上。
- docs/measurements/2026-11-30-worktree-cleanup.md 存在。CHANGELOG 與 CLAUDE.md 都引用它。
- 兩份 README 的新條放在「安裝會改到什麼／What installing changes」那節，英文在 Worth knowing 清單內（README.md:72），繁中在 README.zh-TW.md:73。兩邊的語意一致：回報前自己移除、你叫它開的也算、不先問、有改動或被 ignore 檔先問、不刪分支。
- 同節前後沒有重複或矛盾：`grep -n worktree README*.md` 在這兩條之外只命中指令說明與 skill 表格。DD_PIPELINE_ARCHITECTURE.md 沒有提到 worktree，所以沒有要同步的對應處。
- 設計文件進度表 S1 標 IN_PROGRESS，commits 欄填 `cb5b2b4..`，格式符合該表自己的規則。S1-1 小任務條目存在，所以「沒有小任務條目的段落不得標 IN_PROGRESS」那條沒被違反。docs/reviews/ 目錄存在（目前只看到 S6 的檔），本段的報告落地照設計文件寫的 `docs/reviews/2026-11-30-readme-adhd/`，不是這次審查的範圍。

Not reported
- CLAUDE.md 新條裡的 `grep -n 'worktree' README.md README.zh-TW.md` 會多撈到 `/dd-stop` 與 skill 表格的行。這是排查用，不影響正確性。
- diff 檔第 ④ 節的 grep 斷言與 ci.yml lint job 照指示沒重跑。
- 步驟 4 其他審查者的報告沒看。

What I ran
- Read diff.md 第 1–77 行（全檔）→ 完整讀完
- `grep -n worktree templates/global/CLAUDE.md` → 命中 443-448
- `grep -n '收尾' skills/worktree-manager/SKILL.md` 加 `sed` 讀第 27–45 行 → 與 CLAUDE.md 同步點描述一致
- `ls docs/measurements/2026-11-30-worktree-cleanup.md` → 存在
- `grep -n worktree README.md README.zh-TW.md CLAUDE.md` → README 與 CLAUDE.md 各命中預期的新條
- `grep -n 'worktree' DD_PIPELINE_ARCHITECTURE.md` → 無命中
- `sed` 讀設計文件第 1–70 行 → 進度表與 S1-1 條目符合
- `git log --oneline cb5b2b4..HEAD` → 只有 47ed0e8

## 處置

- Smell 採納，與 S1-a、S1-b 同一處，一起改；它說「never deletes the branch 沒有矛盾」被 S1-a 的 §5.3 論點推翻（§5.3 是使用者明確要求才可），照 S1-a 改
