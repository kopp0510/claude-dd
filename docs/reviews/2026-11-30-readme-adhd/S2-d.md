# S2-d（sonnet-ci，sonnet（claude-sonnet-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到「清單的分母」：搬走的段落清單、手動同步清單、警告對照）。
審查範圍：段落 S2，git diff 9c79934..1320600（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s2r/diff.md（876 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）；舊版用 git show 9c79934:<路徑>。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段的目標（使用者要求）：兩份 README 用 ADHD 方式精簡、只留上手必要；細節搬進 DD_PIPELINE_ARCHITECTURE.md；CI 驗的數字、表格、flag、迴圈圍欄要保住；警告不能靜靜丟掉。設計文件：docs/designs/2026-11-30-readme-adhd-design.md「S2」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：CI（.github/workflows/ci.yml）所有讀兩份 README 或 DD_PIPELINE_ARCHITECTURE.md 的 step，逐條確認新文件下仍抓得到要抓的東西、不會靜默抓 0 筆或抓到重複（例如架構文件新增段落有沒有多出「個 promoted Skills」「個編號步驟」「支腳本」字樣、三個以上箭頭又含 commit 與 review 的行）；頁內與跨檔錨點、圖片路徑是否存在。

## 發現

Critical 0 / Important 1 / Smells 0 — 段落 S2，git diff 9c79934..1320600（依 diff 檔 876 行加 repo 現況審；第 ④ 節的驗證不重跑）

[Important] README.md 與 README.zh-TW.md：「語言採用」警告整條被丟掉，新文件裡找不到
  Failure: 想給別的語言用的人只看到「規則、skill、gate 訊息與安裝輸出都是繁體中文」，不知道要翻的還有 `/dd-init` 蓋進專案的區塊與它的 commit 訊息、靠逐行比對認區塊的升級腳本、大部分 skill 與 agent 的 description（決定何時被叫到）。只翻全域模板會讓升級腳本認不出區塊、description 觸發失效。
  Evidence: 舊版 `git show 9c79934:README.zh-TW.md` 的「不適合誰」段有這整句。HEAD 的 README.md、README.zh-TW.md、DD_PIPELINE_ARCHITECTURE.md 對 `翻譯|translat|別的語言|other language|語言無關|language-independent` 的 grep 零命中。diff 檔第 ④ 節人工核第 1 條寫「改寫後在新 README 或架構文件找得到」，這個判定與 grep 結果相反。

CI 逐條核對（讀 .github/workflows/ci.yml 與 HEAD 檔，不重跑）：
- 架構文件的數字宣稱：「個 promoted Skills」只有 163 行一筆（13）、「個 promoted Agents」只有 163 行一筆（4）、「個編號步驟」只有 61 行一筆（7）、「支腳本」只有 276 行一筆（14）。新增的七節沒多出重複字樣，所以 `ck` 抓到的不是多行或空值。
- 兩份 README 的數字：該 step 的 grep 都用 `head -1`，抓第一筆。diff 檔 ④ 確認 13／4／標題 13 一致。
- 迴圈圍欄：`count_fence` 認 `^## The core loop` 與 `^## 核心工作法`。diff 內這兩個標題沒被改，圍欄 8 項仍在。
- 箭頭摘要第五方：這個 step 掃所有 `*.md`。新增的各節我讀過，沒有同時含 3 個以上「→」、commit、review 的行（CI 的實際輸出沒重跑，我只靠閱讀與 ④ 的 lint 全綠）。
- 錨點與圖：兩份 README 到架構文件的 7 個錨點，標題都在 HEAD（DD_PIPELINE_ARCHITECTURE.md 的 102、118、128、135、214、248、314 行）。圖檔只換了順序，沒換路徑。
- 全 repo 的 `git grep` 看有沒有人還指向被搬走的 README 節（要花多少、為什麼要巢狀、清理外部殘留、MCP 退化狀態等）：`install-dd-pipeline.sh`、`tests/`、`scripts/`、`skills/`、`commands/`、`agents/`、`templates/`、`.github/` 都沒有指到已刪的 README 節。根目錄 CLAUDE.md、UPGRADING.md 已同步改指架構文件。

警告對照（分母＝舊版每條警告，逐條 grep 架構文件與 scripts/CLAUDE.md）：
- 找得到：`--check` 的「與 repo 不同／無法比對」（78、98、99 行）、plugin 登記失敗不啟用與損毀檔跳過（72–75 行）、`dd.docfile` 只讀 local 與 AGENTS.md 要另設 Project instructions（192–194 行）、`--start-segment` 暫停（212 行）、ffmpeg 與自動壓縮視窗（86–93 行）、SKIP 不是豁免（189 行）。
- `dd.docfile` 設了之後 `claude-md-improver` 不適用：在 `skills/dd-loop/SKILL.md:157`，所以不算丟。
- 找不到、也沒新去處：只有上面那條語言警告。

What I ran
- Read lessons.md 全文、diff 檔全 876 行 → 讀完
- grep 架構文件四個 CI 數字樣式 → 各 1 筆，行號如上
- grep `-E '翻譯|translat|另一種語言|other language|語言無關|language-independent'` 三份文件 → 0 命中
- `git grep` 被搬走節名與錨點 → 外部引用都已改指架構文件
- `grep -n` 架構文件關鍵字（--start-segment、brew、dd.docfile、無法比對、AGENTS.md 等）→ 見上
- `wc -l` → README.md 209、README.zh-TW.md 211、DD_PIPELINE_ARCHITECTURE.md 344（與 CHANGELOG 宣稱相符）

Not reported
- README 的 worktree 那條（兩份）又把 90d5768 補上的「模板就算事先同意」與「subagent 留下的 worktree 等成果收進來才清」拿掉了。設計文件明說 README 只留最要緊的幾條，完整版在架構文件 113 行起，所以不算漏。這條由你決定要不要補回。
- 架構文件 113 行寫「見 README「CLAUDE.md 維護規則」」：zh 標題 `CLAUDE.md 維護規則（pre-commit gate 強制）` 存在，所以沒問題。
- 沒跑 CI step 本身，也沒跑 `--force` 部署；兩者都在你的範圍外。

## 處置

- 採納語言移植警告（同 S2-b）
- Not reported 的 worktree 那條 README 縮短版沒有 subagent 例外：照設計只留最要緊的幾條，完整版在架構文件，沒改
