# S1 審查者 B（2026-12-13）

## 派工

Workflow 工具平行派出，`agentType: code-reviewer`，model：sonnet（agent 定義）。範圍 `git diff ea9464a 52a666b`。派工 prompt（路徑已去識別）：

````
你是程式碼審查者 B。職責：找漏洞，每條附證據（檔名與你讀到的原文、或你實跑的指令與輸出），沒證據不算。不寫優點。
材料檔：<scratchpad>/s1ag-diff.md（共 2009 行）。用 Read 的 offset／limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀 <repo> 底下的。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這次 diff 是「擋誤用的機制」與「測試的鑑別力」）。
材料檔「④ 已跑過的驗證」已確認，不要重跑整支測試；要驗某個具體輸入時，在 $(mktemp -d) 開拋棄式 git repo、用 `git show HEAD:scripts/check-claude-md.sh` 取出的 gate 副本實跑，跑完刪掉，不要動專案工作目錄的任何檔。
只用手上的資料判斷，需要外部查證的列出來交回。
你的重點：scripts/check-claude-md.sh 新增的程式碼本身：有沒有繞得過的路或誤擋（merge／rebase 途中的 index、rename、路徑含空白或中文、根目錄 CLAUDE.md 被刪或是 symlink、submodule、CRLF、BOM、bash 3.2 與 mawk 相容性、set -e 沒開時的回傳值、沒轉換的專案與設了 dd.docfile 的專案行為是否真的不變、dd-stop.sh off 不帶參數呼叫時的行為、owed_dirs 在轉換前後的結算）。能實跑就實跑。
交回格式：每條「級別（Critical／Important／Smell）｜位置｜問題｜證據｜具體失敗情境」；最後列「Not reported」（看過、判定不算問題的）與「What I ran」。直接把報告當回覆文字交回，不要寫成檔。
````

## 發現

審查者交回的原文（路徑已去識別）：

````
審查者 B：scripts/check-claude-md.sh（HEAD=52a666b 的副本）。結果是 Important 1、Smell 2。

**Important｜check-claude-md.sh 的 AGENTS 模式檢查（`bad_stub` 迴圈與 `no_stub`）｜刪掉 stub、或把 stub 換成 symlink，gate 不會擋**
- 證據：
  - `bad_stub` 迴圈讀的 `$staged` 來自 `diff --cached --diff-filter=ACMR`，刪除（D）與型別變更（T）都不在裡面。
  - `no_stub` 只在 `staged_dirs` 或 `owed` 含該目錄時才查。
  - 我在拋棄式 repo 實跑：根目錄 stub、`a/CLAUDE.md` stub、`a/AGENTS.md` 都已 commit。
  - `git rm a/CLAUDE.md`，不帶參數跑 gate：rc=0，沒有輸出。
  - 把 `a/CLAUDE.md` 換成指向 AGENTS.md 的 symlink 後 `git add`（`--name-status` 顯示 `T`），gate 也是 rc=0。
- 失敗情境：
  - 有人只刪 `a/CLAUDE.md`（或改成 symlink），commit 放行。
  - 之後 `a/AGENTS.md` 在 Claude Code 就載入不到。
  - 設計文件與 CHANGELOG 說這條只能靠要求記憶檔的那個目錄有 stub 來守，只有之後碰到 a/ 的程式碼才會被攔下。
- 這不是回歸：沒轉換的專案與設了 `dd.docfile` 的專案行為不變。

**Smell｜`is_stub`（`scripts/check-claude-md.sh`）｜帶 UTF-8 BOM 的 stub，在不同 awk 上可能判成不同結果**
- 證據：
  - 本機 BWK awk 20200816 把「BOM＋`@AGENTS.md`」判成 stub（`--docfile` 印 AGENTS.md，不帶參數的 gate 也進了 AGENTS 模式）。
  - 腳本裡沒有任何 BOM 處理。
  - 照程式字面，`$0 != "@AGENTS.md"` 在不剝 BOM 的 awk（我推測是 gawk、mawk）上會判成非 stub，改認 CLAUDE.md，而且不報錯。
- 失敗情境：同一份檔在 macOS 與 Linux 可能判出不同記憶檔名，CI 或協作者的結果會不同。
- 這個判斷沒驗證：本機沒有 gawk 也沒有 mawk（`which mawk gawk` 都找不到）。

**Smell｜`--docfile` 與 `--start-segment`／`--segment-base` 讀工作目錄、pre-commit 讀 index（設計如此）｜兩邊可能不一致**
- 證據：index 裡根目錄是 stub、工作目錄的 CLAUDE.md 改成全文。不帶參數的 gate 認 AGENTS.md，`--docfile` 認 CLAUDE.md。
- 失敗情境：`commit -a` 或手動改檔的中間狀態下，指令與 skill 取到的檔名和 hook 認的不同。
- 這是文件寫明的取捨，所以只列 Smell。

**Not reported（看過、判定不算問題）**
- 沒轉換的專案：根目錄 CLAUDE.md 是全文、另有 AGENTS.md，行為不變。
- 設了 `dd.docfile` 的專案：`AGENTS_MODE` 維持 0。
- 兩個 awk 條件我只在 BWK awk 上實跑，但程式本身沒有 gawk 專屬寫法。
- 這個 awk 上，stub 前後的空白、tab、CR、前導空行都判成 stub，兩行 `@AGENTS.md` 與同一行重複寫兩次都判成非 stub。
- 路徑含空白或中文（`中 文/`）：`:(literal)` 與 `gitq` 運作正常。改 `中 文/y.sh` 而沒 stage `AGENTS.md` 時，gate 正確擋下。
- `--bogus` 在沒有 staged 內容時 rc=0，行為符合文件。
- 根目錄 CLAUDE.md 被 `git rm`：退回 CLAUDE 模式、放行，屬於「取消轉換」。
- merge／rebase 衝突中的 index（unmerged 的 `ls-files -s` 多行、`cat-file blob :path` 失敗）：靠讀程式推論，沒用真的 rebase 製造衝突來驗。結果是判成非 stub，偏保守。
- `dd-stop.sh off` 不帶參數跑 gate，等於 pre-commit 路徑。AGENTS 模式下它也可能印出 `no_root` 的字，我讀過 dd-stop.sh 第 200–214 行，那段會原樣縮排印出，不構成問題。
- 本機是 pre-commit 框架或 lefthook：dd-init.md 的 entry 用 `exec gate` 沒轉傳參數，所以不會誤入「帶參數」分支。
- `owed_dirs` 轉換前後的結算：照文件說法，轉換 commit 一次銷帳，沒有另外實跑。

**需要外部查證（我沒做）**
- 在 Linux 的 mawk 或 gawk 上跑 BOM stub，確認 `is_stub` 的結果與 macOS 是否一致。
- 用真的 `git rebase` 或 `git merge` 衝突驗 index 讀取，lessons.md 要求這類驗證不可手造 `.git` 內部目錄。
- bash 3.2：新程式碼只用了 `local`、`case`、here-doc，沒看到 bash 4 專屬寫法，但我沒用 `/bin/bash` 實跑。

**What I ran**
- `Read lessons.md` 與 `s1ag-diff.md` 前 360 行，以及 gate 副本（`git show HEAD:scripts/check-claude-md.sh`，存在 scratchpad 的 `gateB.sh`）→ 取得程式內容。
- `git grep check-claude-md` 與讀 `scripts/dd-stop.sh` 第 190–225 行 → 確認各呼叫端與帶參數與否。
- 拋棄式 repo（`mktemp -d`）實跑 H1：只 `git rm a/CLAUDE.md` → rc=0。
- 同一個 repo 實跑 H6：stub 換成 symlink → 型別變更 `T`，rc=0。
- 同一個 repo 實跑 H1b：只刪根目錄 stub → rc=0。
- 同一個 repo 實跑 H2：BOM stub → `--docfile` 印 AGENTS.md，pre-commit rc=0。
- 實跑 H3 的 awk 空白變體 → 前後空白、tab、CR、前導空行判成 stub；重複兩行與同行重複判成非 stub。
- 實跑 H7：改中文目錄的程式碼而沒 stage AGENTS.md → 擋下，rc=1。
- 實跑 H8：`--bogus` → rc=0。
- 實跑 H9：只改工作目錄的根目錄 CLAUDE.md → rc=0，與文件一致。
- 實跑 H10：`commit -a` 時根目錄是全文 → 退回 CLAUDE 模式並擋下（`a/CLAUDE.md` 未 staged），rc=1。
- 沒有重跑 `tests/test-gate.sh`，材料檔已確認過。
````

## 處置

- 刪掉 stub、換成 symlink 不擋（Important）：採納，與 A 的第 2 條重疊，修法見 `S1-b.md`。
- BOM 在不同 awk 上判得不一樣（Smell）：採納。`is_stub` 的 awk 加 `LC_ALL=C`，帶 BOM 的一律不算 stub；測試加「開頭帶 BOM：不算 stub」。審查者說的「macOS 的 awk 判成 stub」重跑確認（拿掉 `LC_ALL=C` 那則變紅）；別種 awk 原本怎麼判沒有驗證。
- `--docfile` 讀工作目錄、pre-commit 讀 index 可能不一致（Smell）：駁回。設計文件 D1 寫明的取捨，`scripts/CLAUDE.md`「讀哪一邊」有記。
- 外部查證：真的 rebase／merge 衝突中的 index 沒有驗（審查者是讀程式推論的，我也沒跑）；bash 3.2 由 `/bin/bash tests/test-gate.sh` 實跑涵蓋。
