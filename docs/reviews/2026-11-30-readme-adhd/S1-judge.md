# S1 查證（主對話）

範圍：`cb5b2b4..47ed0e8`（兩份 README「安裝會改到什麼」加 §5.2 worktree 那條、根目錄 CLAUDE.md 注意事項加同步點、CHANGELOG 未發布補一句、設計文件進度表標 IN_PROGRESS）。進度表：`docs/designs/2026-11-30-readme-adhd-design.md`。

## 派工

- Workflow 工具 `parallel()` 派 3 個 `code-reviewer`：1 個 opus（每句宣稱對照 §5.2 與 worktree-manager「收尾」）、2 個 sonnet（同批同步點；事實宣稱與前後文）。diff 只有 5 個文件檔、幾行，3 個夠
- 實際 model（`agent-*.meta.json`）：S1-a opus-claims `opus`（pickedEffortModel `claude-opus-5-5`）、S1-b sonnet-sync 與 S1-c sonnet-facts `claude-sonnet-5-5`。字母照 Workflow 回傳陣列的順序
- 步驟 3 沒跑：diff 沒有程式碼

## 發現

- 讀檔檢查：3 份都引了 `templates/global/CLAUDE.md` §5.2 的行（443–448）與 `skills/worktree-manager/SKILL.md`「## 收尾」，與檔對得上
- 採納（Important，S1-a）：README 漏了 §5.2 的「使用者說要留才留」與 subagent 例外；英文 `never deletes the branch` 比 §5.3「使用者明確要求才可」絕對
- 採納（Important，S1-b；S1-c 標 Smell，同一處）：subagent `isolation: worktree` 的例外漏寫
- 駁回：S1-c 說 `never deletes the branch` 與模板沒有矛盾 —— §5.3 標題是「禁止行為(使用者明確要求才可)」，所以不是永遠不刪，照 S1-a 改
- 不改（S1-b 的補充，可選）：`??` 未追蹤檔沒明寫 —— §5.2 原文只寫「還沒 commit 的改動」，README 照模板的說法
- 需使用者決定：無

## 處置

- 兩份 README 那條補上「你說要留才留／unless you tell it to keep one」、subagent 等成果收進來（merge、cherry-pick 或你說不要）再清、分支照 §5.3 你明確要求才刪
- 改完重跑 lint job 與 grep 斷言（結果在步驟 5 的回報）

## 重疊與獨有項

- 重疊：subagent 例外漏寫（S1-a、S1-b、S1-c 三份都抓到）
- 獨有：「說要留才留」漏寫、英文 never 過於絕對（S1-a，opus）
