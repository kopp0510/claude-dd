---
description: 初始化專案的 8 步開發迴圈 — 蓋章專案記憶檔（AGENTS.md 或 CLAUDE.md）、掛 pre-commit gate、建截圖目錄、確認 plugin 依賴
---

# DD 初始化 — 8 步開發迴圈

初始化專案的開發慣例：蓋章「8 步開發迴圈」到專案的記憶檔（新專案是 `AGENTS.md` 加一份只寫 `@AGENTS.md` 的 `CLAUDE.md`；既有專案照它現在用的那一個）、建立截圖目錄、
確認巢狀記憶檔的維護依賴。支援**新專案**（空目錄）和**現有專案**（已有程式碼）。

---

## 執行步驟

### Phase 0: 專案偵測

1. **掃描目錄內容**，用 **Glob** 檢查專案類型指標：
   - `package.json` → Node.js、`go.mod` → Go、`pyproject.toml`/`requirements.txt` → Python
   - `Cargo.toml` → Rust、`pom.xml`/`build.gradle` → Java、`composer.json` → PHP、`Gemfile` → Ruby
   - 前端框架：偵測 `next.config.*`、`vite.config.*`、`src/App.*` 等

2. **判斷驗證方式**（填入迴圈步驟 5 的具體指令）：
   - 有 HTTP API（後端/全端）→ 驗證含 **curl 打真實 API**
   - 有前端 UI → 驗證含 **playwright 開真實瀏覽器**（截圖存 `.screenshots/`）
   - 純 CLI / 函式庫 → 驗證退化為「跑真實指令 / 消費端範例」
   - 根目錄或第一層子目錄的 `package.json`，其 `dependencies` 或 `devDependencies` 有 `react`；新專案則是使用者回答用 React → React 專案（Phase 1 要加 React 那段）

3. **決定蓋章檔**（下文的 `<蓋章檔>`：8 步迴圈蓋在專案根目錄的哪一個檔）。判斷之前先照下面「寫檔前：先看目標是不是 symlink」那節檢查 `CLAUDE.md`；
   懸空的 symlink 也要問、不能當成不存在；使用者答「不要」就跳過 Phase 1，答「要」就拿連結目標判斷存不存在，`<蓋章檔>` 是 `CLAUDE.md`、不往下看。
   `CLAUDE.md` 不是 symlink 時依序看，用第一個符合的：
   1. `CLAUDE.md` 是 stub（去掉空白行後只有一行 `@AGENTS.md`；用下面那條指令判，不要用看的）→ 內容在 `AGENTS.md` 的專案（用 `/dd-agents` 轉過的，或自己這樣放的；設沒設 `dd.docfile` 都一樣）：`<蓋章檔>` 是 `AGENTS.md`，補充模式，`CLAUDE.md` 那一行不動。
      `AGENTS.md` 不存在 → 告知使用者「CLAUDE.md 指向的 AGENTS.md 不在：先把它放回來（或把 CLAUDE.md 改回全文）再重跑 `/dd-init`」，然後結束，Phase 1–6 都不做（gate 掛上去之後每個 commit 都會被擋）
   2. 在 git repo 裡而且 `git config --local --get dd.docfile` 有印出東西（專案自己指定了記憶檔名）→ `<蓋章檔>` 是 `CLAUDE.md`，照舊：存在就補充模式，不存在就建立模式；不建 `AGENTS.md`
   3. `CLAUDE.md` 存在、不是 stub → 還沒轉換的專案：`<蓋章檔>` 是 `CLAUDE.md`，補充模式；Phase 6 多講一句可以用 `/dd-agents` 轉成 AGENTS.md
   4. `CLAUDE.md` 不存在、`AGENTS.md` 存在 → `<蓋章檔>` 是 `AGENTS.md`，補充模式；Phase 1 另外建 stub
   5. 兩個都不存在 → 建立模式：`<蓋章檔>` 是 `AGENTS.md`；Phase 1 另外建 stub

   **stub** 是一份內容只有一行 `@AGENTS.md` 的 `CLAUDE.md`：Claude Code 靠它把同目錄的 `AGENTS.md` 載入，gate 靠根目錄那一份認出這個專案的記憶檔是 `AGENTS.md`。判法：

   ```bash
   LC_ALL=C awk '{ sub(/\r$/, ""); gsub(/^[ \t]+|[ \t]+$/, "") } $(0) == "" { next } { n++; if ($(0) != "@AGENTS.md") bad = 1 } END { exit !(n == 1 && !bad) }' CLAUDE.md && echo 是 stub || echo 不是 stub
   ```

   這條 awk 跟 gate（`check-claude-md.sh` 的 `is_stub`）是同一條，兩邊要判得一樣：開頭帶 BOM 的檔不算 stub，行尾的 CR 與空白不算內容。
   （`$(0)` 就是 awk 的整行：這份指令檔裡不能出現錢字號接數字的寫法，會被換成指令的參數。）

   **舊版 gate 的例外**（第 4、5 條才看）：`~/.claude/scripts/check-claude-md.sh` 存在、而 `grep -q -- '--docfile' ~/.claude/scripts/check-claude-md.sh` 找不到 → 部署的 gate 不認 AGENTS.md
   （它會要求改碼的目錄同批更新 `CLAUDE.md`，而那會是只有一行的 stub）。這時第 4、5 條都改成照舊：`<蓋章檔>` 是 `CLAUDE.md`、建立模式、不建 stub，
   並告知使用者：到 claude-dd repo 跑 `git pull && ./install-dd-pipeline.sh --force` 更新之後，可以用 `/dd-agents` 轉成 AGENTS.md。gate 不存在時不算舊版，照第 4、5 條。

   建立模式：現有專案先用 **Agent** 工具派（subagent_type: `Explore`）分析技術棧與目錄結構，新專案用 **AskUserQuestion** 問專案類型/技術棧/名稱。
   補充模式：加在哪、要不要升級，照 Phase 1 的判斷。

### 寫檔前：先看目標是不是 symlink

專案可能是 clone 來的，裡面事先放好的 symlink 會讓 Phase 1–3 的寫入落到專案外，或拆掉專案刻意建的連結
（例如 `CLAUDE.md` 指向 `AGENTS.md`）。下面每個「要檢查的路徑」，寫之前用 Bash 檢查兩件事：

- `[ -L <路徑> ] && echo 是 symlink || echo 不是 symlink`：路徑本身是不是 symlink。懸空的 symlink（指向不存在的檔）也要抓到 ——
  `[ -e ]` 與 Glob 都把它當成不存在，Phase 0 第 3 步就會走建立模式
- 父目錄解析後還在專案裡：`(cd "$(dirname <路徑>)" && pwd -P)` 的輸出等於專案根目錄、或以「專案根目錄 + `/`」開頭。
  括號不能省：主對話的 Bash 會把 `cd` 留到下一次呼叫，之後用相對路徑的指令就跑錯目錄。
  專案根目錄在 git repo 裡是 `git rev-parse --show-toplevel`，不在 git repo 裡（Phase 1、2 也支援空目錄的新專案）是專案根目錄的 `pwd -P`

要檢查的路徑：

- Phase 1：`CLAUDE.md`，建立、補充、各種升級都算，在 Phase 0 第 3 步判斷模式之前檢查。
  `<蓋章檔>` 是 `AGENTS.md` 時，`AGENTS.md` 也要檢查（Phase 0 第 3 步決定之後、Phase 1 寫之前）：這一節講 `CLAUDE.md` 的後果與處置，換成 `AGENTS.md` 來讀；
  使用者答「不要」就跳過 Phase 1，stub 也不建。
  升級的輸出檔 `<蓋章檔>.dd-upgrade` 由「用升級腳本升級」第 6 步在跑 `--apply` 之前先看（新版升級腳本自己也會擋：已經存在就 exit 6；舊版不會）；
  第 8 步的備份檔名帶秒級時間戳，不用檢查
- Phase 2：`.screenshots`、`.gitignore`
- Phase 3：husky v9 換成的 `.husky/pre-commit`；git 舊於 2.31 時的掛載點（見 Phase 3 第 2 步）。其他掛載點由 Phase 3 第 2 步檢查：
  `git rev-parse --path-format=absolute --git-path` 印的是解析過 symlink 的路徑（解析靠的是 `--path-format=absolute`；只寫 `--git-path` 印的是沒解析的相對路徑），
  連結指到 repo 外時，印出來的路徑就在 repo 外（2026-11-14 git 2.42.0、2.39.5 實測：`.git/hooks/pre-commit`、`core.hooksPath` 目錄、目錄裡的檔、懸空連結都是）

任一條不成立就先不寫：

- `ls -ld <路徑>`（父目錄那條不成立就 `ls -ld <父目錄>`）的輸出給使用者看，用 **AskUserQuestion** 問要不要照寫。問句寫出照寫的後果：
  - 建立、補充（Edit）、`>>`、插入、搬位置／換寫法、`chmod`、6step／7step／手寫版的升級（Edit 原地改）：改到的是連結目標；目標在專案外，就是改專案外的檔
  - 用升級腳本升級（第 8 步的 `mv`）：用一般檔取代連結本身。連結被拆掉、連結目標不會更新，連結目標原本的內容會在 Phase 5 以一般檔進 repo。
    建議改成對連結目標所在的專案跑 `/dd-init`
  - `.screenshots`：`mkdir -p` 對已經存在的連結不做事（懸空的會失敗），後果在之後 —— 蓋章區塊要之後的 session 把截圖一律存進 `.screenshots/`，
    截圖就存進連結目標
  - `.gitignore`：新版 git 不讀 symlink 的 `.gitignore`（2026-11-14 實測：git 2.42.0、2.39.5 印 `Too many levels of symbolic links`、
    裡面的規則沒有套用；git 2.30.6 會讀），照寫也擋不住截圖進版控
- 答「要」：對連結目標的路徑照原本的步驟寫，原本用 Write、Edit 的照樣用 Write、Edit（拒絕的只有連結本身的路徑）；升級照第 8 步的 `mv`，它取代的是連結本身，問句已講過。連結目標還不存在（懸空的 `CLAUDE.md`）
  就照建立模式，對連結目標的路徑用 Write。Phase 5 要 commit 的是連結目標：目標在專案裡，Phase 5 指令區塊裡的那個路徑換成目標（相對專案根目錄的路徑）；
  目標在專案外，那個路徑從 Phase 5 拿掉，告知使用者這次改的是專案外的檔、不會進這個 repo。
  用升級腳本升級的例外：第 8 步的 `mv` 之後 `CLAUDE.md` 已經是一般檔，Phase 5 照原樣 commit 它
- 答「不要」：
  - Phase 1 → `CLAUDE.md` 這次不蓋章，告知使用者；Phase 5 指令區塊裡的 `CLAUDE.md` 拿掉（拿掉後沒有要 commit 的檔就跳過 Phase 5）；Phase 2、3 照常
  - Phase 2 → 只跳過那個路徑對應的那一行，另一行照做；告知使用者。`.screenshots` 答「不要」擋不住之後的截圖：一併告知使用者，
    要擋就自己把這個連結換成專案裡的目錄、再重跑 `/dd-init`（不要替他刪）
  - Phase 3 → 算第 5 步的「使用者選擇不裝」
- Phase 1 的這一題排在升級的「是否升級」之前；Phase 3 第 2 步已經為同一個掛載點問過、使用者答「要」的，這裡不再問

Write、Edit 遇到 symlink（含懸空的）會拒絕，並建議改寫連結目標的路徑（2026-11-14 Claude Code 2.1.325 實測）。還沒問、或使用者答「不要」時，
不要照那個建議改寫目標，也不要改用 Bash（`cat >`、`sed -i`、heredoc）繞過 —— 這個拒絕不是防護：直接拿連結目標的路徑呼叫 Write、Edit，
或用 Bash 寫，都不會被擋

### Phase 1: 蓋章開發迴圈到 `<蓋章檔>`

`<蓋章檔>` 是 Phase 0 第 3 步決定的那一個（`AGENTS.md` 或 `CLAUDE.md`）。這一個 Phase 讀的、改的、判標記的都是它；
`<蓋章檔>` 是 `AGENTS.md` 時不要往 `CLAUDE.md` 寫任何東西，只有 Phase 0 第 3 步的第 4、5 條要用 **Write** 新建那一行的 stub（內容就是一行 `@AGENTS.md`，結尾換行）。

- **建立模式**：用 **Write** 把下方區塊寫進 `<蓋章檔>`
- **補充模式**（`<蓋章檔>` 已存在），依序判斷（先看標記、再看標題 —— 帶標記的區塊掛在別的標題底下也認得出來；沒有標記又不在 `## 開發流程` 底下的手寫流程認不出來）：
  - 含 `dd-loop-version: 8step` 且含 `dd-loop-rev: 14` → 已是現行版，跳過並告知
  - 含 `8step`、rev 號碼比 14 大 → 專案是被較新的 `/dd-init` 蓋的章，這台機器部署的是舊版：不動，提示到 claude-dd repo 跑 `git pull && ./install-dd-pipeline.sh --force`
  - 有 `8step` 但 rev 比 14 舊（沒有 rev 標記，或 rev 是更早的號碼）→ 舊版/手寫版，用升級腳本換新（見下方「用升級腳本升級」）。
    列出與現行版的差異，從專案的 rev 那一條起、往後每一條都列：
    - 8step 沒有 rev 缺「段落起點」，步驟 3、4、8 只看最後一個 commit
    - rev 1–2 的步驟 8 算範圍用 `status --porcelain` 加 `awk '{print $NF}'`，含空白的目錄名會被切斷、少列一份卻照樣 exit 0，而且「忘了記起點只會多審」那句沒有但書
    - rev 3 缺「有進度表時起點以表上為準」的例外、缺步驟 4 的「語意無從判定就交回使用者」，且把「逐層堆疊更新」說成由 gate 把關
    - rev 4 缺步驟 4 的兩條：prompt 要附已跑過的驗證輸出、沒有人工寫的程式碼就不派 agent
    - rev 5 缺步驟 4 的「派兩個 reviewer 取聯集」與「兩份報告不一致時讀程式碼判定」（rev 10 已由裁決結構取代，rev 11 再拿掉裁決者）
    - rev 6 缺步驟 4 的「界定探索預算」那條，並仍把並行 wall 寫成未實測的推論（rev 10 已改成「時間花在哪」）
    - rev 8 缺步驟 4 的「派工 prompt 交事實、不交『我判斷元凶是 X』」
    - rev 9 的步驟 4 是「派兩個 reviewer 取聯集」，缺「先備 diff 檔、最少 3 個審查者並逐條查證、報告加 `-judge.md`」（rev 10 是由裁決者派，rev 11 改成主對話直接派），還列了「最多做一次重現實驗」這個工具上限選項
    - rev 10 的步驟 4 由裁決者派審查者，缺「主對話直接平行派審查者、先派工再讀」與「diff 檔用 Read 每次 300 行讀到最後一行」
    - rev 11 的步驟 4 跳過時只寫加 trailer，沒寫要建 `docs/reviews/S<段落>-SKIP.md`，照做的人開下一段時會被 gate 擋下
    - rev 12 把起點、步驟 4、步驟 8 的做法細則整段寫在區塊裡（約 96 行），rev 13 改成指向 `dd-loop` skill、區塊只留 8 步與關卡，React 那段改成偵測到 React 才加
    - rev 13 沒有「根目錄 CLAUDE.md 只有一行 `@AGENTS.md` 的專案…」那一段：已經轉成 AGENTS.md 的專案照區塊的字面做，步驟 7 會把內容寫進那一行的 `CLAUDE.md`
  - 含 `6step` / `7step` 標記（6step 缺步驟 7、8；7step 缺步驟 8），或沒有標記但有 `## 開發流程` 區塊（手寫版、或缺 code-review 步驟）→
    列出與現行版的差異，**AskUserQuestion 詢問是否升級**。同意 → 升級為現行版但**保留在地內容**
    （專案特有註記、具體驗證指令、額外規則行），補上版本標記；拒絕 → 保留原樣。這幾種的步驟編號與現行版不同或沒有標記，不走升級腳本
  - 沒有標記也沒有 `## 開發流程` → 用 **Edit** 在末尾加入

**用升級腳本升級**（上面「有 `8step` 的舊版」那條；只碰專案根目錄的 `<蓋章檔>`，巢狀的記憶檔不動。下面指令裡的 `<蓋章檔>` 換成實際檔名再跑）：

1. `~/.claude/scripts/dd-init-upgrade.sh` 不存在 → 提示到 claude-dd repo 跑 `./install-dd-pipeline.sh --force`，這次不升級
2. 跑 `~/.claude/scripts/dd-init-upgrade.sh --plan <蓋章檔>`。exit 非 0（1 是用法錯或讀不到範本，2–5 見腳本檔頭）→ 不升級，把它印的原因照實告訴使用者
3. 跑 `git status --porcelain -- <蓋章檔>`，記下有沒有還沒 commit 的修改
4. 把 `--plan` 的輸出**整份**原樣列給使用者（每一節都列，含「疑似改寫過的步驟行」「保留的圍欄裡有部分行在清單中」），連同上面那串差異，
   用 **AskUserQuestion** 詢問是否升級。第 3 步有還沒 commit 的修改，就在問題裡說明：它們會跟著留在檔裡，Phase 5 的 commit 會一起送進去
5. 如果使用者拒絕，保留原樣，結束 Phase 1
6. 同意 → 先看輸出檔在不在：`{ [ -e <蓋章檔>.dd-upgrade ] || [ -L <蓋章檔>.dd-upgrade ]; } && echo 已經存在 || echo 不存在`。
   已經存在（上次升級沒做完留下的，或不是你建的 symlink）→ 不升級：跑 `ls -ld <蓋章檔>.dd-upgrade` 給使用者看它是什麼，問要不要刪掉重跑，不要自己刪。
   這一步不能省：舊版升級腳本不會自己擋（用 `--commands-only` 更新的人手上可能是舊版腳本）。
   不存在 → 跑 `~/.claude/scripts/dd-init-upgrade.sh --apply <蓋章檔> <蓋章檔>.dd-upgrade`（輸出放專案根目錄、固定檔名：Bash 每次呼叫不保留變數，第 7、8 步才找得到它）。
   exit 非 0 → 不升級，把它印的原因照實告訴使用者；exit 6 一樣是輸出檔已經存在，照上面處理
7. 在 `<蓋章檔>.dd-upgrade` 裡：
   1. 照 Phase 0 結果處理步驟 5 的兩行 `<依偵測結果填入…>`：該填的填成具體指令；不適用的那行刪掉（沒有前端時，playwright 那行連同底下的截圖子項一起刪）；
      `--plan` 的「步驟 5 既有的驗證指令行」已經有同一類指令的，刪掉那一行佔位（那一節也可能列到被改寫過的步驟行，不是驗證指令的不算）；
      純 CLI／函式庫專案：curl 那行換成「跑真實指令 / 消費端範例」的具體指令，playwright 那行連同截圖子項刪掉
   2. Phase 0 偵測到 React 就補上 React 那段；但 `--plan` 的「保留的圍欄裡有部分行在清單中」列了 React 那段的 ```js 圍欄時，檔裡已經有一份專案改過的，
      先問使用者留哪份（只留新的就把舊圍欄刪掉，只留舊的就不補），不要兩份並存
   3. `--plan` 列了「疑似改寫過的步驟行」：檔裡會有兩行同號步驟（新的與專案改寫過的），列了「區塊外還有範本行」：會有兩份同名小節。
      每一處都問使用者留哪份（或合併），照答案改完，確認區塊內（`dd-loop-version` 標記到 `CLAUDE.md 維護` 標題之間）1–8 每號剛好一行才往下走：
      `awk '/dd-loop-version/ {f=1} f && /^#+ CLAUDE\.md 維護/ {exit} f && /^[0-9]+\. / {printf "%d: ", NR; print}' <蓋章檔>.dd-upgrade`。
      只看區塊內：專案在區塊外自己的編號清單（安裝步驟之類）不算重號，不要動它
8. 取代之前先備份：`cp <蓋章檔> "<蓋章檔>.bak-$(date +%Y%m%d%H%M%S)"`，再 `mv <蓋章檔>.dd-upgrade <蓋章檔>`。
   把備份路徑告訴使用者，並說明備份檔沒有進版控、確認沒問題後自己刪；Phase 5 不要 add 它

**依 Phase 0 偵測結果填入具體驗證指令**，不留模板變數（建立、末尾加入、升級都一樣：寫進去的是下面整個區塊，含 `## CLAUDE.md 維護` 那一節；
步驟 5 那兩行 `<依偵測結果填入…>` 該填的填成具體指令、不適用的刪掉，純 CLI／函式庫專案照「用升級腳本升級」第 7 步第 1 點最後一句）：

```markdown
## 開發流程（每個功能段落依序走）
<!-- dd-loop-version: 8step；dd-loop-rev: 14；供 /dd-init 判斷是否提議升級，勿刪 -->

各步的做法細則（段落起點與 `<起點>` 怎麼算、步驟 4 怎麼派工與報告落地、步驟 8 怎麼算範圍）在 `dd-loop` skill：
**段落開始時、以及步驟 3、4、8 開始前，先呼叫 Skill `dd-loop`**，每次都叫。叫不到時（沒裝 claude-dd，或裝的是還沒有這個 skill 的舊版），
細則見 claude-dd repo（https://github.com/kopp0510/claude-dd）的 `skills/dd-loop/SKILL.md`。

根目錄 CLAUDE.md 只有一行 `@AGENTS.md` 的專案，記憶檔是各目錄的 `AGENTS.md`：下文寫 CLAUDE.md 的地方都指同目錄的 `AGENTS.md`，
那一行的 CLAUDE.md 不要改、不要刪；步驟 7、8 怎麼做照 `dd-loop`。

段落開始前先記起點：`~/.claude/scripts/check-claude-md.sh --start-segment`，印出「段落起點：…」才算記好；被擋下時照它印的做，不要繞過。
下文的 `<起點>`：有 `task-planner` 進度表時以**表上這段 commits 欄的起點**為準（只取 `..` 前面那段）；沒有進度表時是
`~/.claude/scripts/check-claude-md.sh --segment-base` 的輸出（exit 非 0 或輸出是空的 = 範圍沒算出來，不是範圍為空）。其餘情況見 `dd-loop`。

1. **實作功能 + 首輪測試通過**（相關既有測試跑綠 + 基本手動驗證，不可帶紅燈進 commit）
2. **commit**（第一次 — 保留簡化前還原點）
3. 跑 **code-simplifier**（對該段新增/修改的程式碼：`git diff <起點>`，官方 agent）
4. 跑 **code-review**（該段 diff；每段全量跑，例外見 `dd-loop`；修掉 Critical/Important 才續行）。
   要派 agent 時（不派的例外見 `dd-loop`），主對話平行派 `code-reviewer` **最少 3 個**；收回的完整報告少於 3 份 → 不算跑過步驟 4，照實說，不續行。
   **報告一律落地成 committed 檔，跳過要申報**（檔名、格式、SKIP 的寫法見 `dd-loop`）
5. **再測一次** — 確認步驟 3、4 沒破壞行為，不可只跑單元測試：
   - 重跑步驟 1 的相關測試
   - <依偵測結果填入：curl 打真實 API 驗證後端邏輯（登入/CRUD/權限…）>
   - <依偵測結果填入：playwright 真的開瀏覽器登入、操作 UI、截圖驗證前端可用>
     - 截圖一律存 `.screenshots/`（已 gitignore）；勿丟專案根目錄
6. **再 commit**（最終版本；gate 必須全過，不可用 SKIP 繞過）
7. **沉澱本輪所學**（有才做）— 本輪若留下踩雷、指令或慣例，用
   claude-md-management plugin 的 /revise-claude-md 寫進 CLAUDE.md；
   它會先列出建議、等你同意才寫檔。沒有值得留的就跳過
8. **評分 & 修正本輪動過的 CLAUDE.md** — 第一個動作是算範圍，不是開始審（指令見 `dd-loop`）。
   算出幾份就只審那幾份（用 claude-md-improver）。範圍是空的才跳過（指令 exit 非 0 是範圍沒算出來，不算空）

驗證不過 → 修完重跑步驟 5，不可帶著紅燈進步驟 6。

## CLAUDE.md 維護

- 每個有程式碼的資料夾都要有 CLAUDE.md（說明該層職責與慣例）
- 功能落地後，受影響目錄的 CLAUDE.md 逐層堆疊更新（程式碼改了 → 文件跟著改）。
  **gate 只擋改碼的那一層**（缺 CLAUDE.md 或沒同批更新）；往上逐層堆疊是這裡的工作流規則，
  gate 不檢查，上層過期不會有任何訊號
```

建立模式時，區塊前面先寫入標準專案資訊（專案名稱、技術棧、目錄結構 — 來自偵測或詢問結果）。

**Phase 0 偵測到 React 時**（建立模式、末尾加入、升級三種都一樣），把下面這段原樣接在步驟 5 以 `- 截圖一律存` 開頭的那一行底下（縮排照抄）；沒有 React 就不加：

````markdown
     - ⚠️ **React 專案**：`browser_click` / `browser_fill_form` 常常不觸發 onClick 與
       受控輸入（工具回報成功但畫面 state 沒變，照著它的回報就會宣稱「測過了」其實沒點到）。
       改用 `browser_evaluate` 直接操作 DOM；填欄位要用 native value setter 再 dispatch
       `input`，否則 React 讀不到值：
       ```js
       const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
       set.call(el, v); el.dispatchEvent(new Event('input', { bubbles: true }));
       ```
       表單送不出去時（後端零請求）改用 `form.requestSubmit()`。
       **判斷有沒有真的送出，看後端有沒有收到請求，不是看畫面。** 拿不到後端 log 時，
       在瀏覽器裡數請求數也算數（驗「前端擋下來、根本沒送出」特別好用）：
       `performance.getEntriesByType('resource').filter(r => r.name.includes('/api/x')).length`
````

### Phase 2: 建立截圖目錄與 gitignore

僅在專案有前端 UI 時執行（純後端/CLI 跳過）。先照「寫檔前：先看目標是不是 symlink」那節檢查 `.screenshots` 與 `.gitignore`，
使用者答「不要」的那個，下面對應的那一行不跑：

```bash
mkdir -p .screenshots
grep -qxF '.screenshots/' .gitignore 2>/dev/null || echo '.screenshots/' >> .gitignore
```

### Phase 3: 安裝 CLAUDE.md pre-commit gate（block 版）

在 git repo 中時，把 `~/.claude/scripts/check-claude-md.sh` 掛進專案 pre-commit。下文的「gate 那行」一律是這一行。
gate 腳本不在時只警告、不擋，而且警告要講清楚沒做到什麼：hook 常會進版控，沒裝 claude-dd 的協作者、
或解除安裝之後都不該被卡住：

```sh
if [ -x "$HOME/.claude/scripts/check-claude-md.sh" ]; then "$HOME/.claude/scripts/check-claude-md.sh" || exit 1; else echo "⚠️ 記憶檔 gate 沒執行：找不到 ~/.claude/scripts/check-claude-md.sh，這次 commit 沒檢查改到程式碼的目錄有沒有同批更新記憶檔（CLAUDE.md 或 AGENTS.md；沒裝 claude-dd 的協作者可忽略；要恢復檢查請重新安裝 claude-dd）" >&2; fi
```

1. 檢查 `~/.claude/scripts/check-claude-md.sh` 存在（不存在 → 提示到 claude-dd repo 跑 `./install-dd-pipeline.sh --force`，跳過本 Phase）；
   存在但 `grep -q -- '--start-segment' ~/.claude/scripts/check-claude-md.sh` 找不到 → 是舊版 gate
   （不認得段落起點參數：沒有 staged 時什麼都不印，有 staged 程式碼時照常擋 commit），
   提示到 claude-dd repo 跑 `git pull && ./install-dd-pipeline.sh --force` 更新，掛載照常進行。
   `<蓋章檔>` 是 `AGENTS.md` 而 `grep -q -- '--docfile' ~/.claude/scripts/check-claude-md.sh` 找不到 → 也是舊版 gate：它不認 AGENTS.md，
   會要求改碼的目錄同批更新那一行的 `CLAUDE.md`。同樣提示更新，掛載照常進行，第 5 步講清楚「更新之前 gate 檢查的是 CLAUDE.md」
2. 找掛載點：`git rev-parse --path-format=absolute --git-path hooks/pre-commit`（git 2.31 起；在子目錄跑也回絕對路徑，
   有設 `core.hooksPath` 時回該目錄下的 `pre-commit`；它會解析 symlink，下面「不在 repo 裡」那條靠的就是這點）。
   印出來的要剛好一行、以 `/` 開頭；不是的話是 git 舊於 2.31（2026-11-14 git 2.30.6 實測：先印 `--path-format=absolute` 這個字串、
   下一行印沒解析的 `.git/hooks/pre-commit`，exit 0）—— 改用 `git rev-parse --git-path hooks/pre-commit` 印的相對路徑當掛載點，
   它沒有解析 symlink，寫之前照「寫檔前：先看目標是不是 symlink」那節檢查它。以下情況先處理：
   - `core.hooksPath` 是 `/dev/null` → 使用者刻意關掉了所有 hook：告知 gate 不會生效，跳過本 Phase
   - `core.hooksPath` 以 `.husky/_` 結尾（husky v9）→ 掛載點改成 repo 根目錄的 `.husky/pre-commit`：
     `.husky/_/` 底下是 husky 產生、每次 `npm install` 都會重寫的檔，使用者寫的 hook 在 `.husky/pre-commit`。
     這個路徑沒有被解析過，照「寫檔前：先看目標是不是 symlink」那節檢查
   - 掛載點不在 repo 裡，或 `git config --show-scope --get core.hooksPath` 印的是 `global` → 先問使用者要不要裝在那裡，
     不要就跳過本 Phase 並告知 gate 沒裝。「不在 repo 裡」看的是上面那行指令**印出來的路徑**在不在 `git rev-parse --show-toplevel` 底下
     （等於它、或以它加 `/` 開頭；`/w/app-shared/…` 不在 `/w/app` 底下），不是看 `.git/hooks/pre-commit` 這個名字：那行指令會解析 symlink，
     所以 `.git/hooks/pre-commit` 或 `core.hooksPath` 目錄是指到 repo 外的 symlink 時，印出來的就是 repo 外的路徑，一樣要問（那可能是多個 repo 共用的檔或目錄）。
     問句附上印出來的路徑，掛載點是 symlink 時一併附 `ls -ld <沒解析的路徑>`（`.git/hooks/pre-commit`，或 `core.hooksPath` 目錄）的結果
3. 看掛載點與專案，**依序**找第一個符合的分支：
   - **pre-commit 套件管理 hook**（掛載點的檔有 `File generated by pre-commit`，或 repo 根目錄有 `.pre-commit-config.yaml`）→
     **不要把 gate 加進 hook 檔**：`pre-commit install` 會把它整個重寫。hook 檔、以及旁邊的 `pre-commit.legacy`
     （pre-commit 接手前原本的 hook，它每次照樣會執行）裡如果有舊版 `/dd-init` 的 gate 呼叫：hook 檔裡的刪掉
     （在 `fi` 後面、從來沒執行過）；legacy 裡的先留著，告訴使用者加好下面的設定之後要刪，否則 gate 每次跑兩次。
     這個分支到此為止：不再改任何檔、跳過第 4 步，第 5 步照做，並把下面這段交給使用者，請他加進
     `.pre-commit-config.yaml` 的 `repos:` 清單再 commit（還沒有這個檔就新建，第一行寫 `repos:`）—— 那是會進版控、
     大家共用的檔，不要自己寫。交出去之前先照檔案裡既有 repo 項目的縮排調整好（例如既有的寫法是 `-   repo:`、
     `-` 在第 0 欄，下面這段就整段左移兩格），並請他加完跑一次 `pre-commit validate-config`。
     掛載點的 hook 檔不存在（有設定檔、但這個 clone 從沒跑過 `pre-commit install`）時，另外講清楚：
     要先裝好 pre-commit 並跑 `pre-commit install`，否則設定加了也不會執行（連既有的其他 hook 也一樣沒在跑）。
     `stages: [pre-commit]` 讓它只在 commit 時跑（pre-commit 3.2.0 起的寫法），不在 push、commit-msg 時重跑或誤擋；
     `verbose: true` 讓 gate 放行時印的訊息（例如自動記段落起點、找不到 gate 腳本的警告）不被 pre-commit 藏起來。
     2026-10-01 用 pre-commit 4.6.2 實測：缺 CLAUDE.md 擋、`SKIP_DOC_CHECK=1` 放行、同批補上放行、沒有 gate 腳本時放行並印出警告

     ```yaml
       - repo: local
         hooks:
           - id: claude-md-gate
             name: CLAUDE.md / AGENTS.md gate (claude-dd)
             entry: sh -c 'if [ -x "$HOME/.claude/scripts/check-claude-md.sh" ]; then exec "$HOME/.claude/scripts/check-claude-md.sh"; fi; echo "⚠️ 記憶檔 gate 沒執行：找不到 ~/.claude/scripts/check-claude-md.sh，這次 commit 沒檢查改到程式碼的目錄有沒有同批更新記憶檔（CLAUDE.md 或 AGENTS.md；沒裝 claude-dd 的協作者可忽略；要恢復檢查請重新安裝 claude-dd）" >&2'
             language: system
             always_run: true
             pass_filenames: false
             stages: [pre-commit]
             verbose: true
     ```

   - **lefthook 管理 hook**（掛載點的檔裡有 `lefthook`）→ 一樣不改 hook 檔（`lefthook install` 會重寫，npm 版每次
     `npm install` 都會跑），把下面這段交給使用者加進 `lefthook.yml` 再 commit（2026-10-01 lefthook 2.1.15 實測：
     缺 CLAUDE.md 擋、SKIP 放行、沒有 gate 腳本時放行並印出警告）。跳過第 4 步，第 5 步照做

     ```yaml
     pre-commit:
       commands:
         claude-md-gate:
           run: if [ -x "$HOME/.claude/scripts/check-claude-md.sh" ]; then "$HOME/.claude/scripts/check-claude-md.sh" || exit 1; else echo "⚠️ 記憶檔 gate 沒執行：找不到 ~/.claude/scripts/check-claude-md.sh，這次 commit 沒檢查改到程式碼的目錄有沒有同批更新記憶檔（CLAUDE.md 或 AGENTS.md；沒裝 claude-dd 的協作者可忽略；要恢復檢查請重新安裝 claude-dd）" >&2; fi
     ```

   - **其他工具產生的檔**（檔案裡有 `DO NOT EDIT`、`generated by` 之類字樣）→ 不改，問使用者 hook 是哪個工具管的、
     要不要自己把 gate 加進那個工具的設定；使用者不裝就跳過第 4 步，第 5 步改講「這個 repo 沒裝 gate」
   - 不存在 → 用 **Write** 建立，內容是 `#!/bin/sh`、一行註解 `# 記憶檔 gate — 由 /dd-init 安裝；規則：改碼目錄需有記憶檔（CLAUDE.md；已轉換的專案是 AGENTS.md）且同批更新`、gate 那行
   - 已存在且未含 `check-claude-md.sh` → 先看直譯器：shebang 是 `sh`／`bash`／`dash`／`zsh`／`ksh`，或沒有 shebang，
     才用 **Edit** 插入；其他（例如 `python3`）不要插 —— 插進去會讓每次 commit 都語法錯誤。改問使用者要怎麼處理
     （這個 repo 先不裝；或他在自己的 hook 裡呼叫 `~/.claude/scripts/check-claude-md.sh`、非 0 就讓 hook 失敗），
     不裝就跳過第 4 步，第 5 步改講「這個 repo 沒裝 gate」。
     插入的內容是「不存在」那條的那行註解加 gate 那行（兩行；hook 常會進版控，留註解協作者才看得懂），插在**最前面**：第一行 shebang 與緊接的註解之後、其他任何指令之前（沒有 shebang 就插在第一行），既有內容保留；
     husky v8 的 hook 第二行是載入 `_/husky.sh` 的那一行（開頭是 `. "$(dirname --`），要插在那行**之後**（插在前面 gate 會跑兩次，
     `HUSKY=0` 也關不掉它；2026-10-01 husky 8.0.3、9.1.7 實測，插對位置時各跑一次、`HUSKY=0` 一起跳過）。
     不要接在檔尾：既有 hook 可能最後一行是 `exec`／`exit`，或每條路都在 `if … fi` 裡結束，接在後面就是死碼，
     而 hook 照樣「跑成功」，看不出 gate 沒執行
   - 已含 → **看位置，不看有沒有這串字**：gate 呼叫在上一條說的位置（shebang 與註解之後、husky v8 則在 husky.sh 之後）
     才算裝好；不是（例如舊版 `/dd-init` 接在檔尾）就搬到那個位置 —— 不是檔案第一行。
     舊版沒有防護的寫法（`"$HOME/.claude/scripts/check-claude-md.sh" || exit 1` 單獨一行）順便換成 gate 那行。
     只比對字串的話，接在死碼位置的舊安裝會每次都被判成「已裝」，永遠修不好
4. **最後三條分支（不存在、未含、已含）有建立或插入 gate、或判定已裝好時，都要 `chmod +x <掛載點>`**
   （`test -x <掛載點> || chmod +x <掛載點>`；使用者選擇不裝時不要動，免得把他刻意停用的 hook 重新打開），
   **包含「已含」那條** —— 那條最容易漏，卻正是最可能沒有執行位元的情境：
   `core.hooksPath` 那份 hook 進了版控，被以 mode 100644 commit 後 clone 出來，
   內容有 gate 呼叫（所以判定「已含」）但跑不起來，永遠修不好。
   建立分支用 **Write** 產出的檔案是 644，插入分支若接手的是一個沒有執行位元的既有 hook
   （手動複製 `.git/`、解壓縮，或 `core.hooksPath` 那份被以 mode 100644 commit 進版控後 clone 出來），
   結果都是 **gate 等於沒裝**，而 git 只會印一行 `hint: The '.git/hooks/pre-commit' hook was ignored`，很容易漏看
5. 告知使用者 gate 行為（下面的「記憶檔」講成這個專案實際的檔名：`<蓋章檔>` 是 `AGENTS.md` 就講 `AGENTS.md`，否則講 `CLAUDE.md`；
   專案設了 `dd.docfile` 就講那個檔名）：改碼的目錄缺記憶檔或沒同批更新 → commit 被擋；
   檢查點 commit（迴圈步驟 2）可用 `SKIP_DOC_CHECK=1 git commit`，最終 commit（步驟 6）必須全過；
   SKIP 過的目錄會記帳，之後第一個正常 commit（就算沒改程式碼）一樣要補上它們的記憶檔。另外：
   - `<蓋章檔>` 是 `AGENTS.md`：多講兩件事 —— 每個放 `AGENTS.md` 的目錄都要有一份只寫 `@AGENTS.md` 的 `CLAUDE.md`（少了它 Claude Code 不載入那一層，gate 也會擋）；
     那一行的 `CLAUDE.md` 不要改、不要刪
   - 走了 pre-commit 套件或 lefthook 那條：先講清楚 gate **還沒生效**，要等他把設定加進去並 commit
     （pre-commit 那條若 legacy 裡還有舊的 gate 呼叫，講清楚它目前還在擋、加好設定後要刪）
   - 使用者選擇不裝（非 shell 的 hook、其他工具產生的檔、掛載點在 repo 外或共用的 hooksPath 目錄、「寫檔前」那節答「不要」）：不要講上面那段「commit 會被擋」，
     改講這個 repo **沒裝 gate**，commit 不會檢查記憶檔，之後想裝再重跑 `/dd-init`
   - 刪掉或搬動了舊版的 gate 呼叫：講清楚**之前的 gate 其實沒在擋**（接在死碼位置）
   - 在 monorepo 的子目錄執行：講清楚 gate 管的是**整個 repo**，改到其他套件的程式碼一樣要有記憶檔
   - 改到的檔會進版控（`core.hooksPath` 目錄、`.husky/pre-commit`、或掛載點是 symlink、實際改的是連結目標）：
     提醒他 commit 這份改動。這條是改完之後的提醒，不是不問的理由：連結指到 repo 外時，第 2 步或「寫檔前」那節要先問過、使用者答「要」才會走到這裡

### Phase 4: 檢查巢狀記憶檔的依賴

1. 檢查 `claude-md-management` plugin 是否已啟用。`~/.claude/settings.json` 不存在 → 算未啟用（照下面 `none` 那條）；存在就跑這一條
   （不要用 grep 比對字串，也不要自己寫 `jq -r` 看印出來的字：字串 `"true"` 與布林 `true` 印出來一樣，空檔則什麼都不印、也不報錯）：

   ```bash
   jq -r -s '
     if length != 1 or (.[0] | type) != "object" then "unparseable"
     else (.[0].enabledPlugins // {}) as $e
       | if ($e | type) != "object" then "none"
         else $e["claude-md-management@claude-plugins-official"] as $v
           | if $v == true then "enabled" elif $v == false then "disabled" else "none" end
         end
     end' ~/.claude/settings.json
   ```

   沒有 `jq` 就用 `python3` 照同樣的規則判：檔案剛好是一個 JSON 物件才往下看，那個鍵的值是布林 `true` 才算 `enabled`、布林 `false` 才算 `disabled`，其他都是 `none`。
   - `enabled` → 已啟用，不用提示
   - `disabled`（鍵在、值是 `false`：裝了但停用）→ 提示執行 `claude plugin enable claude-md-management@claude-plugins-official`
   - `none`（沒有這個鍵、沒有 `enabledPlugins`，或值不是布林）→ 未啟用，提示執行 `claude plugin install claude-md-management@claude-plugins-official`；值不是布林時把實際的值一起告訴使用者
   - `unparseable`、指令失敗、或什麼都沒印（檔案壞了、是空的、頂層不是物件、不只一個 JSON 值）→ 照實說「無從判定」，不要當成已啟用或未啟用，也不提示安裝
   - 這裡只讀 `~/.claude/settings.json` 一個檔，其他設定檔沒查：提示時講「`~/.claude/settings.json` 裡沒有啟用」，不要講成確定沒裝
   - 不要提示「跑 `./install-dd-pipeline.sh` 就會裝」：安裝腳本不下載 plugin 的檔案
2. 現有專案且尚無巢狀的記憶檔 → 提示：可對主要目錄（如 `backend/`、`frontend/`）逐步補，不強制一次補齊。
   `<蓋章檔>` 是 `CLAUDE.md` 時補的是 `CLAUDE.md`；是 `AGENTS.md` 時補的是 `AGENTS.md`，同目錄再放一份只寫 `@AGENTS.md` 的 `CLAUDE.md`

### Phase 5: Git commit

在 git repo 中時（「寫檔前：先看目標是不是 symlink」那節答過「要」或「不要」的，先照那節換掉或拿掉下面區塊裡的路徑）。
`<蓋章檔>` 是 `AGENTS.md` 時，下面區塊裡每一處 `CLAUDE.md` 都換成 `AGENTS.md CLAUDE.md`，兩個都帶、不是把檔名換掉：
內容在 `AGENTS.md`，那一行的 `CLAUDE.md` 可能是這次新建的（少帶它，新建的 stub 會留在 untracked，別人 clone 下來就載入不到 AGENTS.md）；它沒變時多帶也沒有影響。
下面的說明寫 `CLAUDE.md` 的地方也照這樣讀：

```bash
git add CLAUDE.md
if [ -f .gitignore ]; then
  git add .gitignore
  git diff --cached --quiet -- CLAUDE.md .gitignore || \
    git commit -m "chore: 初始化 8 步開發迴圈慣例" -- CLAUDE.md .gitignore
else
  git diff --cached --quiet -- CLAUDE.md || \
    git commit -m "chore: 初始化 8 步開發迴圈慣例" -- CLAUDE.md
fi
```

下面這幾個寫法都是必要的，任一省略都會出事（都實測過）：

- **不可寫成 `git add CLAUDE.md .gitignore`**：`git add` 是全有全無，純後端/CLI 專案沒有
  `.gitignore`（Phase 2 只在有前端時建），整條會以 exit 128 失敗、**連 CLAUDE.md 也不會被 stage**，
  蓋章好的檔案就這樣留在 untracked。加 `2>/dev/null || true` 只是把錯誤吞掉，Phase 6 照樣印「✅ 初始化完成」。
- **`git commit` 要帶 pathspec（`-- CLAUDE.md …`）**：不帶的話提交的是**整個 index**，
  使用者做到一半、早就 staged 的程式碼會被一起掛到「初始化」這個 commit 底下，而且毫無提示。
  帶 pathspec 之後 hook 拿到的是臨時 index、只看得到這幾個檔，連誤擋都不會發生。
- **`git diff --cached --quiet` 的 pathspec 要跟 commit 一致**：不一致的話，別人的 staged 變更
  會讓 guard 誤判「有東西要提交」，接著 `git commit -- CLAUDE.md` 卻以「沒有要提交的變更」收場。
  這道 guard 本身是給「Phase 1 判定已是現行版、零 staged」用的，沒有它 `git commit` 會失敗。
- **用 `if … fi` 而不是 `[ -f .gitignore ] && git add .gitignore`**：後者在檔案不存在時整行回 exit 1。
  在 `set -e` 腳本裡無害（AND-list 非最後一個指令的失敗不觸發），但這個區塊是給 agent 照做的，
  agent 常把它拆成一次一行跑，那一行單獨跑就是「無輸出 + exit 1」，看起來像失敗、會被誤「修」。

> 註：`.git/hooks/` 不入版控，pre-commit gate 不需 add。
>
> **gate 看的是整個 index，不是只看這次新 add 的檔案。** 上面的 `git commit` 帶 pathspec 正是為了
> 隔開這件事：hook 只會看到 CLAUDE.md / .gitignore，使用者原本 staged 的東西既不會被擋、也不會被提交。
>
> 若你改寫成不帶 pathspec 的版本，兩種壞結果都會回來：使用者有 staged 程式碼且該目錄缺 CLAUDE.md → 被擋；
> 該目錄的 CLAUDE.md 剛好也在 index 裡 → gate 放行，但**他做到一半的程式碼被一起掛進「初始化」這個 commit**，
> 沒有任何提示。被擋時不要用 `SKIP_DOC_CHECK=1` 繞過（那會記一筆欠帳），先 `git status` 看是誰的變更。

### Phase 6: 完成訊息

```
✅ 初始化完成！

已設定：
├── <蓋章檔> — 8 步開發迴圈（驗證方式：<偵測結果>）
├── .screenshots/ + .gitignore（有前端時）
├── pre-commit gate — 改碼目錄缺記憶檔（Phase 3 第 5 步講的那個檔名）或未同步更新會擋 commit
│   （用 pre-commit 套件管理 hook 的專案：要把 Phase 3 給的設定加進 .pre-commit-config.yaml 才生效）
└── claude-md-management plugin 檢查

📌 開始開發：
實作+測試 → commit → code-simplifier → code-review → 再測(curl/playwright) → commit
  → 沉澱本輪所學 → 評分&修正
每個功能段落走一圈。gate 把關的是「改碼的那一層有沒有記憶檔、有沒有同批更新」；
逐層往上堆疊更新是 §3.9 的工作流規則，gate 不檢查，上層過期不會有任何訊號。
```

`<蓋章檔>` 是 `AGENTS.md` 而且這次新建了 stub 時，「已設定」多列一行 `CLAUDE.md — 只有一行 @AGENTS.md（Claude Code 靠它載入 AGENTS.md，不要改、不要刪）`。
`<蓋章檔>` 是 `CLAUDE.md`、專案沒設 `dd.docfile`、也不是 symlink 時，結尾多講一句：想把記憶檔改成 AGENTS.md 可以跑 `/dd-agents`（舊版 gate 的例外那種情況，先更新再跑；根目錄已經有一份內容不同的 `AGENTS.md` 時它會拒絕，要先自己併成一份）。

「已設定」只列實際做了的：「寫檔前」那節答「不要」跳過的、Phase 3 使用者選擇不裝的，那一行改寫成沒設定與原因
（例如 `CLAUDE.md — 沒蓋章：它是指到專案外的 symlink`），不要照抄成已設定。

---

## 使用的工具

| 工具 | 用途 |
|------|------|
| **Glob** | 偵測專案類型與記憶檔存在性 |
| **Agent** (Explore) | 現有專案的技術棧與結構分析 |
| **AskUserQuestion** | 新專案的類型/技術棧詢問 |
| **Read / Write / Edit** | 讀寫 `<蓋章檔>`、stub、.gitignore |
| **Bash** | 建目錄、git commit、plugin 檢查 |
