# S2-c（sonnet-sync，sonnet（claude-sonnet-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到「清單的分母」：搬走的段落清單、手動同步清單、警告對照）。
審查範圍：段落 S2，git diff 9c79934..1320600（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s2r/diff.md（876 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）；舊版用 git show 9c79934:<路徑>。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段的目標（使用者要求）：兩份 README 用 ADHD 方式精簡、只留上手必要；細節搬進 DD_PIPELINE_ARCHITECTURE.md；CI 驗的數字、表格、flag、迴圈圍欄要保住；警告不能靜靜丟掉。設計文件：docs/designs/2026-11-30-readme-adhd-design.md「S2」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：專案 CLAUDE.md 規定的同批同步點（grep 「同批」「同步」「手動同步」「README」），以及其他檔引用 README 區塊的地方（git grep -n README -- . \':!docs\'；install-dd-pipeline.sh 印的「見 README」「參閱 README」、UPGRADING.md、CHANGELOG 未發布），這次有沒有漏改、改錯或指向已搬走的區塊。根目錄 CLAUDE.md「CI 不驗、只能手動同步的區塊」清單改得對不對。

## 發現

Critical 0 / Important 2 / Smells 0 — S2 diff 9c79934..1320600, 同批同步點與引用處（讀 diff 加 grep HEAD）

[Important] README.md:6-18、README.zh-TW.md:6-18（新「Not for」）：舊版「不適合誰」裡的語言移植警告整句丟掉，架構文件裡也沒有。
  Failure: 想給非中文環境用的人只讀到「規則、skill、gate 訊息與安裝輸出是繁中」，看不到「要翻的不只全域模板」，也看不到哪幾樣得一起翻。這幾樣是：`/dd-init` 蓋進專案的區塊與它用的 commit 訊息、靠逐行比對認區塊的升級腳本、大部分 skill 與 agent 的 description。
  Evidence: diff.md ④ 第 1 條（舊句）被主對話判成「改寫後在新 README 或架構文件找得到」。我查了：`grep -n '逐行比對\|升級腳本\|蓋進專案\|別的語言' DD_PIPELINE_ARCHITECTURE.md` 沒有任何一筆相關（只有 :280 test-error-capture 與 :290 CI 防線表兩列，與此無關）。`grep -n '語言'` 只命中 :112，那是全域模板改回覆語言，不是移植警告。這違反設計文件「警告不能靜靜丟掉」。要補回新 README 一句，或搬進架構文件並連過去。

[Important] /Volumes/T7/home/project/my_project/claude-dd/CLAUDE.md:147（新增 Output Style 步驟 2）：同批同步點指到「`DD_PIPELINE_ARCHITECTURE.md`「安裝會改到什麼」開頭那句」，指錯句。
  Failure: 新增風格時，維護者去讀那一節開頭，讀到的是 :104「這一節與下面三節…2026-11-30 從兩份 README 搬來」，沒有 `adhd.md`／`/output-style ADHD`，可能判成沒東西要改。
  Evidence: 寫死 `adhd.md` 的是同節第二段「不編號的附加步驟」，在 DD_PIPELINE_ARCHITECTURE.md :106。「`/output-style ADHD`」不在這一節，只在兩份 README 的「指令一覽」。把「開頭那句」改成「不編號的附加步驟那段」即可。

檢查過、沒問題：
- install-dd-pipeline.sh 只有兩處提到 README：:1616「全域預設見 README」，README 指令一覽的 `/output-style ADHD` 列仍在（README.md:130、zh-TW:132），成立；:1628「參閱 README.zh-TW.md / README.md」成立。
- UPGRADING.md:113 的改動一致：「`--uninstall` 與升級」改成「升級那句」，並補指向架構文件「--uninstall 留下什麼」。其他檔沒有指向已搬走 README 區塊的引用（`git grep` 搬走的節名，只剩 CLAUDE.md、架構文件與 README 自己的連結，加上 docs/designs 歷史文件）。
- 根目錄 CLAUDE.md 的「CI 不驗、只能手動同步」清單：README 還在的項目（前置需求、官方 Plugins、推薦第三方 Plugin、MCP 表）標題都在（README.md:152、159、167）。已搬走的項目移到架構文件那一條。
- 收編清單 #6、worktree 那條 grep、:24 的 Workflow 同意句 grep 都已同步。:24 的 grep 不會誤命中架構文件的改寫句，因為那句用詞不同，所以靠人工提醒是對的。
- CLAUDE.md:239（plugin 無 version 的「前置需求」須註明）：README.md:26 仍有 skill-creator 先手動裝的說明。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md 整份 → 套用「清單分母」那條，核對搬走的段落有沒有進新分母
- Read diff.md 1-876 全部
- `git grep -nE 'README' -- . ':!docs' ...`（排除 CHANGELOG 與兩份 README）→ 逐筆看引用處
- 關鍵字計數（與 repo 不同／無法比對／AGENTS.md／dd.docfile／Windows／2.1.154／lefthook／husky／語言…）對架構文件與兩份 README → 警告搬走處的覆蓋情況；語言移植警告 0 筆
- `grep -n` 架構文件 :70-80、:188-196、:92-93、:130 → plugin 先登記再啟用、docfile、AGENTS.md／Project instructions 的說明都在
- `grep -n '^#'` 兩份 README → 標題與 CLAUDE.md 清單對得上
- `git grep` 搬走的節名（清理外部殘留、要花多少、為什麼要巢狀…）→ 引用處都已改成指向架構文件

Not reported:
- ④ 清單其餘 28 條人工核項，抽樣核過 plugin 跳過說明、`--check` 比對、docfile／AGENTS.md、Workflow 退路，架構文件都有。
- 「Windows 沒測過」「self-improving-agent 錯誤擷取比對輸出文字」只剩在架構文件，README 只給連結。這符合 S2 設計（細節搬走、README 連過去），不當缺陷。
- 英文 README 的大量細節現在只指向繁中架構文件，已標 *(Traditional Chinese)*，是使用者選的方向。
- 錨點、CI 數字、flag、圍欄 8 項、wc -l：依指示不重跑。

## 處置

- 採納語言移植警告（同 S2-b）
- 採納 CLAUDE.md:147 指錯句：改成「不編號的附加步驟」那段，並註明 `/output-style ADHD` 只在 README 指令一覽
