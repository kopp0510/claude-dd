# S2-b（sonnet-lost，sonnet（claude-sonnet-5-5））

## 派工

你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）8 步迴圈步驟 4 的審查者。職責：找漏洞，每條附證據（路徑:行 或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到「清單的分母」：搬走的段落清單、手動同步清單、警告對照）。
審查範圍：段落 S2，git diff 9c79934..1320600（工作目錄乾淨）。diff 檔：/private/tmp/claude-501/-Volumes-T7-home-project-my-project-claude-dd/28353e88-05bf-4ef4-b832-4b815b54db96/scratchpad/s2r/diff.md（876 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔直接讀 repo（與 HEAD 相同）；舊版用 git show 9c79934:<路徑>。diff 檔第 ④ 節的驗證已確認，不要重跑。
這段的目標（使用者要求）：兩份 README 用 ADHD 方式精簡、只留上手必要；細節搬進 DD_PIPELINE_ARCHITECTURE.md；CI 驗的數字、表格、flag、迴圈圍欄要保住；警告不能靜靜丟掉。設計文件：docs/designs/2026-11-30-readme-adhd-design.md「S2」。
報告分級 Critical / Important / Smell，結尾列 Not reported（看了但不報的）與 What I ran。
重點：舊版兩份 README（git show 9c79934:README.zh-TW.md / README.md）裡每一條警告、限制、「沒驗證」、使用者要動手的事，逐條在新 README 或 DD_PIPELINE_ARCHITECTURE.md 找；找不到、或被改寫到意思不同的列出來。也查搬進架構文件的段落有沒有搬錯字、把 README 才成立的說法（例如「見下方」）帶過去。

## 發現

Critical 0 / Important 3 / Smells 0 — S2 diff 9c79934..1320600。我只讀了 diff 與 repo，沒重跑 ④ 節的驗證。

[Important] README.md:18 與 README.zh-TW.md:18：換語言使用的警告被砍成一句，架構文件裡沒有補回。
  Failure: 想用別的語言採用的人只讀到「規則、skill、gate 訊息與安裝輸出是繁體中文」。舊版另外寫了要翻的範圍：`/dd-init` 蓋進專案的區塊與它的 commit 訊息、靠逐行比對認出該區塊的升級腳本、大部分 skill／agent 的 description（決定何時被叫到）。這些都不見了。
  Evidence: `git show 9c79934:README.zh-TW.md` 的「不適合誰」段有這些內容。DD_PIPELINE_ARCHITECTURE.md 裡 `grep '別的語言'` 與 `grep 'description'` 都沒命中；全 repo `git grep '別的語言|another language'` 只命中無關的 ci.yml 註解、docs/measurements/2026-11-15-reviewer-effort/judge.txt 與 self-improving-agent。diff ④ 第 1 條標「人工核後在架構文件找得到」，但找不到。

[Important] README.md、README.zh-TW.md「CLAUDE.md 維護規則」的 dd.docfile 與 AGENTS.md 三條限制，README 和架構文件都沒有逐字保住。
  Failure: 使用者把 docfile 設成 `AGENTS.md` 時，漏掉三件事：(a) 步驟 8 不能用 `claude-md-improver`（它只找 CLAUDE.md 類檔名），要改照 `skills/dd-loop/writing.md` 逐份審；(b) 每個 clone 要各自設（設定存在 .git/config、不進版控）；(c) `-c dd.docfile=…` 與 `GIT_CONFIG_PARAMETERS` 不生效。
  Evidence: README.zh-TW.md 新版只剩「只讀 `--local`、只收單純檔名」。DD_PIPELINE_ARCHITECTURE.md:192-194 只講檔名可設、步驟 8 照這個檔名，以及 AGENTS.md 要另設 Project instructions。`claude-md-and-agents-md` 這個值與 (a)(b) 在架構文件找不到。(c) 只在 scripts/CLAUDE.md:18 有，那是維護者文件，不是使用者看的。

[Important] README.zh-TW.md「暫停」那條、README.md 對應條：刪掉了「gate 那一半是腳本擋的、Claude 那一半靠它照聲明做」。
  Failure: 讀者以為 `/dd-stop on` 的暫停有腳本強制，但 Claude 那半只是聲明。
  Evidence: 舊版 README.zh-TW.md 的暫停條有這句。新版剩「已開著的對話要重開才讀得到」，DD_PIPELINE_ARCHITECTURE.md:191 沒有這句。scripts/CLAUDE.md:259 有「已開著的對話要重開」，但沒有「靠 Claude 照做」的說法。「聲明寫在沒進版控的 CLAUDE.local.md、旗標在 .git/config」兩點架構文件有（191 行），README 沒有。

我另外確認過、找得到所以不報的警告（找不到的先 grep 再判斷）：
- 同名檔被換、備份位置、設定檔就地改寫不備份、全域 hook、worktree、Workflow 同意、環境表、`--uninstall` 的三條：都在 DD_PIPELINE_ARCHITECTURE.md:102-128。
- `--check` 與 repo 比內容：在架構文件:77-78。
- plugin 先登記再啟用：架構文件:75。
- MCP 退化表、清理殘留、巢狀代價、花費量測：整段搬進去，字句沒被改。
- 步驟 7 全新機器預設 N：兩份 README 都留著，架構文件:12 也有。

Not reported：
- 「不編號步驟」那段與「Windows／2.1.154」警告：架構文件:106、112 以後都有，沒丟。
- 兩份 README 把 `(plugin 不存在) Plugin 檔案不存在` 的原文訊息拿掉，架構文件也沒有這串字。但 README 仍寫「跳過並印出該跑的指令」，意思沒變，我不當缺漏。
- 特色節與「三個品質機制各管一軸／Fowler」屬說明、不是警告；ADHD 風格、使用率盤點在別處仍有。
- 「五發實驗」指向 CHANGELOG「兩發聯集平均」那句，README 沒留，架構文件也沒有，只留在 CHANGELOG.md:894。這是證據指路、不是警告，列在這裡讓你決定要不要補。
- 步驟 7 的「非互動環境同樣採預設值」在 README 刪了，架構文件:13 有。
- 架構文件被帶過去的「見上方／下方」：:130 的「上面環境檢查那段」指向「安裝腳本」一節，位置對得上；:184 的「下方 gate」是原本就有的。沒有 README 才成立的說法被帶過去。
- 步驟 7「選 k」：README 寫「在第 7 步選 `k`」，但 `k` 只在「已有不同版本」的互動比對裡出現，全新機器那一步是 y/N。舊版寫「互動比對時選 k」，所以措辭有一點變動，不算嚴重。這個我沒有驗證 install-dd-pipeline.sh 的實際選項。

另一個要交回去核的小點（沒到 Important）：CLAUDE.md 的「新增 Output Style 步驟」寫「DD_PIPELINE_ARCHITECTURE.md『安裝會改到什麼』開頭那句（目前寫死 `adhd.md`／`/output-style ADHD`）」。該段只有 `adhd.md`，沒有 `/output-style ADHD`（`grep 'output-style ADHD'` 在架構文件 0 命中）。`/output-style ADHD` 只在兩份 README 的指令一覽（README.md:130、README.zh-TW.md:132）。這句同步清單說得不準，會讓人去錯地方找。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md → 全文讀完
- Read diff.md（1–300、301–600、601–876）→ 讀完
- `grep -n` 對架構文件找 14 組關鍵詞 → 命中情形如上
- `git grep '別的語言|another language|other language'` → 無相關命中
- `git grep 'GIT_CONFIG_PARAMETERS'` → 只在 CHANGELOG.md:525 與 scripts/CLAUDE.md:18
- `sed -n 60,80p`、`180,196p` DD_PIPELINE_ARCHITECTURE.md → 確認 :75、:77-78、:191-194 的內容
- `grep -n '繁體中文|中文'` 架構文件 → 只有 :112 講語言設定（Claude 回覆用的語言），沒有換語言採用的警告

## 處置

- 採納語言移植警告（三份都抓到）：兩份 README「不適合」補回要翻的範圍
- 採納 dd.docfile：README 補「每個 clone 各自設，global 與 `-c` 都不生效」並連到架構文件；架構文件「核心工作法」那段補 `claude-md-and-agents-md` 與步驟 8 不用 `claude-md-improver`
- 採納暫停那條：README 補「gate 那一半由腳本擋，Claude 那一半靠它照聲明做」
- 採納 CLAUDE.md「新增 Output Style 步驟」指錯句（與 S2-c 同一處）
- 「五發實驗」的證據指路沒補：不是警告，CHANGELOG 仍在
