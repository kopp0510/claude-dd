# S1-b（sonnet-sync，sonnet（claude-sonnet-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審查範圍：段落 S1，git diff cb5b2b4..47ed0e8（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1r/diff.md。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段做的事：兩份 README「安裝會改到什麼」各加一條描述全域模板 §5.2 的 worktree 清理規則；根目錄 CLAUDE.md「注意事項」加一條同步點；CHANGELOG 未發布那條補一句；設計文件進度表標 IN_PROGRESS。
規則原文在 templates/global/CLAUDE.md §5.2（grep -n 'git worktree prune' templates/global/CLAUDE.md），清法細節在 skills/worktree-manager/SKILL.md「## 收尾」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：專案 CLAUDE.md 規定的同批同步點（grep 「同批」「同步」「手動同步」），這次改動有沒有漏改的地方（例如 DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md、其他講安裝會改到什麼的地方）；兩份 README 是否同批一致。

## 發現

Critical 0 / Important 1 / Smells 0 — S1, git diff cb5b2b4..47ed0e8（只有文件改動）

[Important] README.md:72 與 README.zh-TW.md:73 把「回報之前自己移除」寫成沒有條件，少了模板 §5.2 的 subagent 例外
  Failure: 模板 templates/global/CLAUDE.md:443 寫「subagent `isolation: worktree` 有改動而留下的，等它的成果收進來（merge、cherry-pick 或使用者說不要）再清」。兩份 README 只寫「回報之前自己移除它開的 worktree」。讀者會以為 subagent 留下的 worktree 也會在回報前被刪。實際上要等成果收進來才刪。
  Evidence: 兩份 README 都沒有 subagent、成果收進來之類的字樣。這個例外在 CHANGELOG.md:23 有寫，所以只有 README 漏。兩份 README 彼此一致，漏的是同一處。
  補充：兩份 README 都只寫「還沒 commit 的改動」，沒有明寫沒追蹤的檔（`??`）。skills/worktree-manager/SKILL.md:33 會把 `??` 一併列入要問的。這點可選擇補。

同批同步檢查（用 `git grep -n -i 'worktree'` 掃 README、CLAUDE.md、DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md、CHANGELOG.md）：
- 兩份 README 都有且意思對得上：README.md:72 與 README.zh-TW.md:73，位置同在「安裝會改到什麼」，內容一致。
- DD_PIPELINE_ARCHITECTURE.md 與 UPGRADING.md 沒有任何 worktree 或「安裝會改到什麼」的提及，沒有要同步的副本。
- CLAUDE.md:312-313 新增的同步點，指令（`status --porcelain --ignored`、`worktree remove`、`prune`）與模板 §5.2、SKILL.md「收尾」第 1 步一致。
- CHANGELOG.md:23 補的那句只動了未發布區塊。
- 專案 CLAUDE.md 那份「CI 不驗、只能手動同步的區塊」清單沒有列「安裝會改到什麼」這一節。新的同步點是另開一條，不在那份清單裡，我不認為構成漏改。

Not reported:
- CLAUDE.md:312-313 的同步點沒有提 subagent 條件。它只講指令與先問的條件，上面那條 README 缺口算在它的範圍內，所以不另報。
- 設計文件進度表 S1 標 IN_PROGRESS，commits 欄寫 `cb5b2b4..`，格式符合規則。
- diff 第 ④ 節已確認的 grep 斷言與 ci.yml lint，依你的指示沒有重跑。

What I ran:
- Read diff.md 第 1–77 行（全檔）→ 完成
- `grep -n 'git worktree prune' templates/global/CLAUDE.md` 加 `sed -n 436,452p` → 模板 §5.2 在 436-452 行，原文已讀
- `git grep -n 'worktree' -- README.md README.zh-TW.md CLAUDE.md DD_PIPELINE_ARCHITECTURE.md UPGRADING.md CHANGELOG.md` → 兩份 README 各 1 條，ARCHITECTURE 與 UPGRADING 無命中
- `grep -n -A14 '^## 收尾' skills/worktree-manager/SKILL.md` → 第 27-41 行，與 README 描述對照
- `git grep -n -i '安裝會改到\|Worth knowing'` 與 `'預先同意\|pre-consent'` → 找不到其他需同步的位置
- 沒跑其他驗證指令。

## 處置

- 採納 subagent 例外（同 S1-a 的改法）。`??` 未追蹤檔沒補：§5.2 原文只寫「還沒 commit 的改動」，README 照模板的說法
