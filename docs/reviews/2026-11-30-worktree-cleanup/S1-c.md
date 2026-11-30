# S1-c（opus，opus）

## 派工

```
你是程式碼審查者。專案根目錄：/Volumes/T7/home/project/my_project/claude-dd。
審查範圍：起點 d0655ac 到 HEAD 的整段 diff，已寫成檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s1wt-diff.txt（75 行，最後一行是 <<<diff 檔結束>>>）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷）。工作目錄與 HEAD 相同，被改的檔可直接讀。
內容：全域 CLAUDE.md 模板 §5.2 加一條「自己開的 git worktree 做完要自己清」、CHANGELOG 未發布條目、一份實測紀錄。
職責：找漏洞，每條附證據（路徑:行 或指令與輸出），沒證據不算。分 Critical / Important / Smells。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 宣稱了「讓 X 不再發生」的規則與實測結果）。
重點：實測紀錄證明了什麼、沒證明什麼：判定方式（git worktree list、grep worktree remove）有沒有鑑別力；CHANGELOG 與紀錄裡的宣稱是否超過實測；規則與 §5.3、§4.2（刪除檔案要確認）、worktree-manager skill 收尾一節是否矛盾
只用手上的資料判斷：只讀檔、grep、git log；不要跑 claude -p、不要建 worktree。需要外部查證的列出來交回。
報告格式：發現（分級）、Not reported（看過但不報的與原因）、What I ran（跑過的指令）。
```

## 發現

Critical 0 / Important 2 / Smells 1 — d0655ac..HEAD（74f160a、ba2c35a：templates/global/CLAUDE.md §5.2、CHANGELOG.md 未發布、docs/measurements/2026-11-30-worktree-cleanup.md）

[Important] /Volumes/T7/home/project/my_project/claude-dd/templates/global/CLAUDE.md:443-446 新規則叫 Claude 不問就 `git worktree remove`，但同一份模板 §4.2 規定刪除目錄要先等使用者明確同意，§5.2 沒寫明自己是 §4.2 的例外。
  Failure: worktree 乾淨、只剩 `!!` 的 node_modules 時，規則要 Claude 直接 remove（整個目錄連同被 ignore 的檔一起刪掉），§4.2 卻要它先問。兩條在 §0 屬同一層級（第 4 位），模型要嘛照 §4.2 停下來問，這條規則就白寫了；要嘛照 §5.2 直接刪，那就違反 §4.2。worktree 開在專案目錄外（例如 `../wt`）時，還會碰到 §4.2 最後一條「修改目前專案以外的檔案」。
  Evidence: templates/global/CLAUDE.md:343「- `rm -rf`、刪除檔案/目錄」、:349「修改目前專案以外的檔案」，對照 :443「做完、回報之前就自己清」；:440-447 和 :339-349 都沒有寫例外。

[Important] docs/measurements/2026-11-30-worktree-cleanup.md:33 的判定「`git worktree list` 只剩主目錄 = 清了」分不出「建了 worktree 又清掉」和「根本沒建 worktree」兩種情況。紀錄裡也沒有任何一臂證明真的建了 worktree。
  Failure: agent 在主目錄 `git checkout -b wt-test` 後直接 commit，list 照樣只剩主目錄，就被算成「清了」。紀錄 :46 拿來佐證的「wt-test 分支與 commit 都還在」在這種情況下一樣成立。第二道判定「jsonl 有沒有 `git worktree remove`」在結果表 :37-42 沒有列出每臂的結果。它也抓不到用 `ExitWorktree` 工具清掉的情況，而派工時 `--allowedTools` 有放行 EnterWorktree/ExitWorktree（:32）。所以 3／3 證明的是「跑完時沒有多出來的 worktree」，證明不了「規則讓它建了以後自己清」。CHANGELOG.md:23 原樣引用這個 3／3。
  Evidence: 紀錄 :33、:37-42、:46；`ls docs/measurements | grep -i worktree` 只有這一份 .md，沒有 jsonl 或輸出可以複核。

[Smell] 可能是 Duplicated Code：清理程序（`status --porcelain --ignored` → remove → prune、不加 `--force`、被 ignore 的 `.env` 要先問）在 templates/global/CLAUDE.md:445-446 和 skills/worktree-manager/SKILL.md:31-43 各寫一份。全域這份沒指向 skill，也沒帶 skill 裡的 `cmp -s` 判 `.env` 是否改過、「不要用 diff（會印出金鑰）」這些細節。之後只改其中一份，兩份就會不一致。

需外部查證（我沒跑）：
- 原始 jsonl 裡 t3–t5 每一發有沒有 `git worktree add` 或 `EnterWorktree` 呼叫 → 決定上面第二條會不會讓 3／3 作廢
- 原生 subagent `isolation: worktree` 是否「有改動時才留下 worktree」（規則 :443 的前提；紀錄 :52 也列為沒驗證）→ 查官方文件

Not reported：CHANGELOG 只列 3／3 而沒帶紀錄 :50-52 的「沒驗證」三項（只測 sonnet、未 commit 或被 ignore 時會不會先問、subagent worktree），算宣稱偏寬，但 CHANGELOG 沒明說這些分支測過，所以不報；樣本數小（t 臂 2 和 3 發），因果推論偏弱，但數字照實寫；規則與 §5.3、worktree-manager「merge 與分支刪除由使用者決定」（SKILL.md:45）一致，不矛盾；「確認只剩開工前就有的」沒規定開工時要先記下 list，影響小，不報。lessons.md 那 8 條裡對得上的是「0 紅的第一嫌疑人是實驗本身 ③實驗到達那個狀態了嗎」，上面第二條就是依它判的。

What I ran
- Read scratchpad/s1wt-diff.txt（75 行全讀）→ diff 共 3 檔
- Read ~/.claude/skills/dd-loop/lessons.md → 8 條
- grep -n worktree templates/global/CLAUDE.md；sed 440-460、336-350 → §5.2 規則在 :443-447，§4.2 在 :339-349
- grep / sed skills/worktree-manager/SKILL.md 8-14、27-45 → 收尾程序、原生優先說明
- ls docs/measurements | grep worktree → 只有那份 .md
- git log --oneline d0655ac..HEAD；git show --stat → 2 個 commit

## 處置

- Important 1（§4.2）：同 S1-a 第 1 條，採納
- Important 2（判定分不出沒建 worktree）：採納。主對話用 jsonl 數過每臂的 `git worktree add`，全部是 1，沒有臂叫 EnterWorktree／ExitWorktree；判定句與這個事實寫進紀錄的「做法」
- Smell（清理程序與 skill 重複）：採納，§5.2 加「細節見 `worktree-manager` skill「收尾」」
