---
description: 把這個專案的記憶檔從 CLAUDE.md 轉成 AGENTS.md — 內容搬到 AGENTS.md，每個有記憶檔的目錄留一份只寫 @AGENTS.md 的 CLAUDE.md
argument-hint: "[--exclude <路徑>]..."
---

# DD Agents — CLAUDE.md 轉 AGENTS.md

把專案裡每一份 `CLAUDE.md` 的內容搬到同目錄的 `AGENTS.md`，原地留一份只有一行 `@AGENTS.md` 的 `CLAUDE.md`
（Claude Code 靠那一行載入同目錄的 AGENTS.md）。轉完之後 CLAUDE.md gate 改認 `AGENTS.md`。

使用者給的參數：`$ARGUMENTS`

檢查與改檔都在 `~/.claude/scripts/dd-agents-md.sh` 裡，這份指令只負責呼叫它、把結果講給使用者。**不要自己
`git mv`、不要自己寫 `@AGENTS.md` 來代替它，也不要改檔案內文。**

---

## 執行步驟

1. **確認腳本在**：`[ -x ~/.claude/scripts/dd-agents-md.sh ] && echo 在 || echo 不在`。
   不在 → 告訴使用者：到 claude-dd 的 clone 跑 `git pull && ./install-dd-pipeline.sh --force` 之後再下一次指令。停下，不做後面的步驟。

2. **整理參數**：只收 `--exclude <路徑>`（可以好幾組；路徑從 repo 根目錄算起，底下的 CLAUDE.md 都不轉）。
   沒給參數就不排除任何東西（下面指令裡的 `<… --exclude>` 整段不寫）。給了別的字 → 不要猜意思；回覆用法（`/dd-agents`、`/dd-agents --exclude <路徑>`），停下。
   下面兩次呼叫帶同一組 `--exclude`。

3. **先看清單**：`~/.claude/scripts/dd-agents-md.sh --plan <步驟 2 的 --exclude>`（在專案裡跑；它自己會找到 repo 根目錄）。
   不管 exit code 是多少，都把它印出來的內容整份原樣貼給使用者。這一步不改任何檔。
   - exit code 不是 0 → 貼完之後指出它印的原因，停下。不要重試、不要自己動手把它沒做的事做完
     （例如它說某份 CLAUDE.md 是 symlink、或同目錄已有內容不同的 AGENTS.md：那要使用者自己決定怎麼併，
     或下一次指令時用 `--exclude` 排除那個目錄 —— 值填目錄的路徑，例如擋住的是 `src/AGENTS.md` 就是 `/dd-agents --exclude src`。
     擋住的是根目錄那一份（它印的路徑沒有目錄，就是 `AGENTS.md` 或 `CLAUDE.md`）時沒有 `--exclude` 這條路：根目錄不轉，整個專案就不能轉，
     只能請使用者先把根目錄的兩份併成一份；不要建議 `--exclude CLAUDE.md` 或 `--exclude .`）
   - 輸出裡有「現在跑 --apply 會被拒絕」→ 把那幾行的原因與處理方式轉述給使用者，停下；使用者處理完再下一次指令
   - 輸出最後是「沒有要轉的。」→ 告訴使用者沒有東西要轉，停下

4. **問使用者要不要轉**：用 AskUserQuestion 問一題，選項「照這份清單轉」「先不要」。問之前講清楚：
   會轉幾份（清單裡「要轉的」「只補 stub 的」「缺 stub 的」三組加起來；沒印出來的那一組就是 0 份）、轉完會開一個 commit、不會 push。
   使用者選「先不要」→ 停下，什麼都不改。

5. **轉換**：`~/.claude/scripts/dd-agents-md.sh --apply <同一組 --exclude>`。把輸出整份原樣貼給使用者。
   輸出裡要有「轉好」與「都已 git add」這幾個字才算成功（只看 exit code 不夠）。
   - exit code 不是 0、或沒有那幾個字 → 照實回報輸出，停下。不要重試、不要自己把剩下的轉完。
     它印「已經轉好、已 git add 的」時（做到一半失敗），把那份清單與它講的處理方式轉述給使用者，由使用者決定

6. **確認 gate 認的檔名**（等步驟 5 跑完才跑，不要跟它同一批送出）：`~/.claude/scripts/check-claude-md.sh --docfile`，輸出要剛好是 `AGENTS.md`。
   不是（或 exit code 不是 0）→ 把輸出照實回報，停下、不要 commit：轉換後的檔已經 `git add`、還沒 commit。
   告訴使用者兩條路由他選，他選了你才動手：留著自己查，或退回轉換之前（那是會丟掉這次改動的操作：`git status --short` 列出來的每一份 `CLAUDE.md` 與 `AGENTS.md` 都要還原，先把清單給他看過）。

7. **commit**：先 `git status --short` 看一次，staged 的只該有這次轉換的 `CLAUDE.md` 與 `AGENTS.md`（多了別的檔 → 把清單照實回報，停下、不要 commit）。
   `git commit -m "chore: 記憶檔改成 AGENTS.md"`（不加 `SKIP_DOC_CHECK=1`、不加 `--no-verify`、不 push）。
   - 被 gate 擋下 → 把 gate 印的內容照實回報，停下。不要為了過關去改別的檔

8. **完成訊息**，告訴使用者這幾件事（步驟 5 貼的輸出裡已經有的不用重講）：
   - 現在記憶檔是每個目錄的 `AGENTS.md`；`CLAUDE.md` 只剩一行 `@AGENTS.md`，**不要刪、也不要往裡面寫字**（刪了 Claude Code 就不載入那個目錄的 AGENTS.md，gate 也會擋）
   - 已經開著的 Claude Code 對話（含這一個）要重開，才會照新的檔載入
   - 之後從專案根目錄開 Claude Code：從子目錄開時，上層的 `AGENTS.md` 可能不會載入（下面「已知限制」最後一條，照那一條講，沒驗證的部分照實說）
   - 檔案內文沒有改：步驟 5 的輸出裡「內文提到 CLAUDE.md 的行數」列的那幾份（那裡列的已經是搬過去的 `AGENTS.md`），裡面指向本專案記憶檔的字樣要自己看要不要改成 AGENTS.md
   - 被 `--exclude` 排除的目錄還是原本的 CLAUDE.md；之後在那裡改程式碼，gate 會要求補 AGENTS.md 與一行的 CLAUDE.md
   - commit 還沒 push

---

## 已知限制（使用者問到時照實說）

- 只轉這個專案裡的 `CLAUDE.md`：`CLAUDE.local.md`、被 `.gitignore` 忽略的檔、使用者層的 `~/.claude/CLAUDE.md` 都不動
- 根目錄一定要轉：根目錄沒有 `CLAUDE.md`（也沒有 `AGENTS.md`）、或用 `--exclude` 排除根目錄那一份時，腳本整支不轉（gate 認不認 AGENTS.md 只看根目錄那一份）
- 專案設了 `git config dd.docfile` 時不轉：gate 照那個設定認檔名，要先 `git config --local --unset dd.docfile`
- 要取消轉換：把每個目錄的 AGENTS.md 內容搬回 CLAUDE.md，而且同一個 commit 要把根目錄的 `AGENTS.md` 也 `git rm` 掉（只把根目錄 CLAUDE.md 改回全文，gate 會擋）
- 一行的 `CLAUDE.md` 能讓 Claude Code 載入同目錄的 `AGENTS.md`，是 2026-12-13 在 Claude Code 2.1.346 實測的；別的版本沒有測過
- 一行檔只在它位於 session 的工作目錄或工作目錄底下時有用：從專案的子目錄用 `claude -p` 開的 session，上層那幾份 `AGENTS.md` 沒有進 context（2026-12-14 實測，haiku、2.1.346，`docs/measurements/2026-12-13-agents-md-stub.md`）。互動 session 沒有量：官方文件寫互動 session 第一次遇到這種 import 會跳批准對話框、按拒絕之後不再問；批准之後載不載入沒有驗證
