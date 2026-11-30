# S2-a（opus-claims，opus（claude-opus-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到「清單的分母」：搬走的段落清單、手動同步清單、警告對照）。
審查範圍：段落 S2，git diff 9c79934..1320600（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s2r/diff.md（876 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）；舊版用 git show 9c79934:<路徑>。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段的目標（使用者要求）：兩份 README 用 ADHD 方式精簡、只留上手必要；細節搬進 DD_PIPELINE_ARCHITECTURE.md；CI 驗的數字、表格、flag、迴圈圍欄要保住；警告不能靜靜丟掉。設計文件：docs/designs/2026-11-30-readme-adhd-design.md「S2」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：新 README 每一句改寫過的宣稱（簡介、7 步清單、安裝會改到什麼那幾條、迴圈底下的條列、gate 規則條列、MCP 那句），逐句對照舊版 README 與它描述的來源（install-dd-pipeline.sh、templates/global/CLAUDE.md、skills/dd-loop/SKILL.md、scripts/check-claude-md.sh），找縮短時掉了條件、變得太絕對或講錯的；中英兩份是否同義。

## 發現

Critical 0 / Important 5 / Smells 0。審查範圍：段落 S2，git diff 9c79934..1320600

[Important] README.md:116-117、README.zh-TW.md:118-119：「只對程式碼副檔名觸發」現在寫成沒有例外的斷言。舊版接在後面的但書「只改 markdown 或設定檔本身不會觸發 —— 但有 SKIP 欠帳時照樣擋」被刪了，下一條的「就算沒改程式碼」也被刪了。
  Failure：前一個 commit 用了 SKIP_DOC_CHECK=1，接著只改文件再 commit，結果被擋。讀者照 README 會以為這種 commit 不會觸發 gate。
  Evidence：DD_PIPELINE_ARCHITECTURE.md:208-209「之後的正常 commit（就算沒改程式碼）一樣擋」；舊版 README 的這句在 diff.md 第 413 行（英文）、第 687 行（繁中）。

[Important] README.md:43、README.zh-TW.md:43（步驟 5）：「不在磁碟上或讀不到版本時跳過，並印出該跑的指令」把兩種情況說成同一種行為，前一種說錯了。
  Failure：plugin 不在磁碟上時，腳本只印「Plugin 檔案不存在」，沒有印任何指令。
  Evidence：install-dd-pipeline.sh:1114-1117 印完就 `continue`，只有讀不到版本那條（:1159-1160）才印 `claude plugin install …`。

[Important] README.md:53、README.zh-TW.md:53：「全域模板會讓 Claude 用繁體中文回覆與寫 commit 訊息」縮短時掉了條件「專案另有規定時照專案」。
  Failure：專案規定 commit 用英文時，照模板寫的是英文，但 README 現在說一律繁中。
  Evidence：templates/global/CLAUDE.md:29「繁體中文(專案另有規定則從之)」；舊版 README 有這個但書（diff.md 第 326、597 行）。架構文件的完整版也保留了它（DD_PIPELINE_ARCHITECTURE.md「安裝會改到什麼」第三條）。

[Important] README.md:57、README.zh-TW.md:57：「--uninstall 留下…各專案的 gate」講錯了留下的是什麼。實際留下的是各專案的蓋章區塊和 pre-commit hook，gate 腳本本身會被移除。
  Failure：讀者以為解除安裝後各專案的 gate 還照常運作。實際上 v1.3.0 起的 hook 只警告、放行；更舊的寫法每次 commit 都失敗。這條最要緊的警告縮成了一個誤導的詞。
  Evidence：DD_PIPELINE_ARCHITECTURE.md:102「移除…腳本」，以及第 108 行「留著：蓋章區塊與 pre-commit hook…會讓每次 commit 都失敗」。

[Important] CLAUDE.md:251：手動同步清單新插了「2026-11-30 從 README 搬來的各節」，但同一句結尾的括號仍寫「這幾處都有 2026-11-16 從本檔搬過去的段落」。新插的那一項不是從本檔搬的，這句宣稱對它不成立（句子改了一半）。
  Failure：維護者照括號去找「本檔有沒有副本、要不要兩邊一起改」，會在 CLAUDE.md 裡找根本不存在的來源段落。
  Evidence：CLAUDE.md:251 原文。另外同一類的過期敘述：.github/workflows/ci.yml:252 的註解說「README 有 `claude mcp add --scope user`」，這條已搬到架構文件，兩份 README 現在都沒有它。grep 的錨定仍然正確，只是理由過期。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md → 全文 64 行
- Read diff.md 1-300、300-599、600-876 → 讀到第 876 行（最後一行）
- sed DD_PIPELINE_ARCHITECTURE.md 60-110、185-215，加上 grep dd.docfile/AGENTS.md/ffmpeg/push → 搬過去的段落都在；dd.docfile 的 AGENTS.md 警告在第 194 行
- grep dd-stop、output-style（README×2，與 9c79934 版比對）→ 暫停的範圍與全域風格預設都還在指令表裡
- git grep 舊 README 錨點／節名（排除 docs、CHANGELOG）→ 沒有殘留連結，只命中架構文件自己的標題
- git grep README（skills scripts commands agents tests .github）→ 命中 ci.yml:252 的過期註解
- grep/sed install-dd-pipeline.sh 1105-1165、步驟 7 的詢問 → 不在磁碟上的分支沒有印指令
- grep skills/dd-loop/SKILL.md（例外／退路／opus）→ 步驟 4 那條條列與 SKILL.md 沒有衝突
- grep templates/global/CLAUDE.md「專案另有規定」→ 第 29 行

Not reported
- 「第 7 步選 k」在全新機器上沒有 k 這個選項：舊版「互動比對時選 k」就有同樣的問題，不是這段造成的。
- README 的 worktree 那條拿掉了 S1 才補的 subagent 例外和「你叫它開的也算」：架構文件的完整版保留了，README 也有連結。
- 英文版步驟 4 寫「you check it yourself」，實際做的是主對話：舊版就這樣寫。
- 特色節裡的「push 一律留給你」「Skill 觸發顯性化」被刪，架構文件找不到「push」：它們是特色描述，不是警告。
- 「不適合」拿掉了「還沒有文件過期共識的團隊」和翻譯範圍細節：不是警告。
- settings.json 那條沒再寫「只改這幾個鍵」：只讓說法變得更保守，不會誤導人去做危險的事。
- 中英兩份逐條核過是同義的，除了上面列的問題沒有其他落差。

## 處置

- 採納 5 條 Important：①gate 條列補「（就算沒改程式碼）」②步驟 5 拆成「不在磁碟上時跳過；讀不到版本時跳過並印出 `claude plugin install` 指令」（已讀 install-dd-pipeline.sh:1114-1117、1159-1160 確認）③繁中回覆那條補「commit 訊息在專案另有規定時照專案」④`--uninstall` 那條改成「各專案的蓋章區塊與 pre-commit hook（舊寫法的 hook 會讓之後每次 commit 都失敗）」⑤CLAUDE.md 手動同步清單結尾括號改成「README 搬來的那幾節以外，這幾處都有 2026-11-16 從本檔搬過去的段落」；ci.yml:252 的過期註解改成「2026-11-30 起這行搬進架構文件，README 沒有了」
- Not reported 的「第 7 步選 k」全新機器沒有 k：舊版就有同樣說法，沒改
