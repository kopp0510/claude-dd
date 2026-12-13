# S2 查證（主對話）

範圍：`2fbfc2a..0993e34`（S2-1 `6753d7b`、S2-2 `0993e34`）。2026-12-13。

## 派工

- 步驟 3（code-simplifier，sonnet）：沒改檔。它提了兩處可以換寫法的地方（`convert_one` 只有一支的 `case`、`apply_list` 的 root／sub 判斷），自己判斷不值得改。
- 步驟 4 用 Workflow 平行派 3 個 `code-reviewer`（設定的下限；這段是一支新腳本、一支新測試、一份新指令，照這三樣各給一個重點）：
  - 審查者 A（`model: 'opus'`）：測試與它要測的腳本、斷言證明了什麼、變異對照表。報告是 `S2-b.md`
  - 審查者 B（sonnet）：腳本本身的正確性，建議實跑。報告是 `S2-a.md`
  - 審查者 C（sonnet）：指令文字照字面做、對腳本輸出字串的依賴、文件宣稱與同步點。報告是 `S2-c.md`
- 字母照回來的順序排（Workflow 的紀錄檔裡是 B、A、C）。三份都完整（含 Not reported、What I ran），沒有補派。
- 材料是 scratchpad 的一個 diff 檔：整段 diff、三個新檔的整檔、已經跑過的驗證輸出。其他被改到的檔只附 diff（工作目錄與 HEAD 相同，審查者直接讀）。

## 發現

0 Critical、12 Important、0 Smells。三份沒有重疊到同一則，但有兩組指向同一個根因：

- B2 與 C1：根目錄那一份不轉時（被 `--exclude`、或根目錄已有內容不同的 `AGENTS.md` 而使用者照指令的建議排除），腳本印成功、gate 沒改認。B 從腳本那邊實跑到，C 從指令文字那邊實跑到。
- A1、A2 與 C2：測試的 `said` 釘不住它宣稱的那段輸出。A 找到兩則恆真的，C 找到指令依賴而沒有任何斷言的字串。

逐條查證（都讀了程式碼或重跑）：

| 條 | 查證 | 判定 |
|---|---|---|
| A1 | `--apply` 一開始就 `list "$to_convert"`，`a/CLAUDE.md`、`z/CLAUDE.md` 在失敗訊息之前就印了 | 採納 |
| A2 | 同上，`a/CLAUDE.md` 在「要轉的」清單裡；第一版「不查欠帳」的變異明細裡這則沒紅 | 採納 |
| A3 | A7 的 `.gitignore` 有 `CLAUDE.local.md`，`ls-files --exclude-standard` 列不到它 | 採納 |
| A4 | 第一版表上「不 git add」「轉完自己 commit」兩列列的比實跑少 | 採納 |
| A5 | 四項各寫了對應的變異：第一版 ①②④ 沒有斷言；③ 補了斷言之後變異仍 0 紅（staged 的是程式碼，gate 在欠帳那一關照樣擋），改成 staged 文件才紅 | 採納 |
| B1 | 補的測試 A15 在修之前的腳本上：exit 5、「任何檔都沒被改」紅 | 採納 |
| B2 | 補的測試 A14 在修之前的腳本上：兩種都 exit 0 | 採納 |
| B3 | 補的測試 A16 在修之前的腳本上：判成輸出裡有 shell 錯誤、後面四則紅 | 採納 |
| C1 | 同 B2；指令步驟 3 第一版的例子只講子目錄 | 採納 |
| C2 | `grep -n '會被拒絕\|都已 git add' tests/test-dd-agents.sh` 第一版 0 命中 | 採納 |
| C3 | `DD_PIPELINE_ARCHITECTURE.md` 那一段 dd-stop 有日期與來源、dd-agents 沒有 | 採納 |
| C4 | 材料自己寫了沒重跑 | 採納 |

駁回：沒有。審查者列在 Not reported 的（設計文件寫 `tests/test-install.sh` 要加 `--uninstall` 斷言而沒加：移除與部署用同一組陣列）照它的判斷不處理。

需使用者決定：沒有。

需要外部查證：B 沒有在 `/bin/bash` 3.2 跑（它用的是 `bash`）。修正後的測試主對話在 macOS `/bin/bash` 跑過，見下。

## 處置

修正前先把補的斷言與新情境（A14、A15、A16）加進測試，在修之前的腳本上跑：exit 1，13 個 ❌，都在 A14、A15、A16（預期的 exit 碼與「任何檔都沒被改」），補在既有情境裡的斷言當時都是綠的。

腳本的修正：

- 分類階段多三種擋住（exit 4，任何檔都沒改）：未追蹤的 `CLAUDE.md` 而同目錄 `AGENTS.md` 路徑被 ignore、要補 stub 的 `CLAUDE.md` 路徑被 ignore、根目錄的 `CLAUDE.md` 轉完不會是 stub（被 `--exclude` 排除，或根目錄沒有記憶檔）
- `cmp`、`grep` 的路徑接在 `--` 後面
- 做到一半失敗的訊息多兩行：失敗的那一份可能停在一半，給 `git status --short --ignored` 的指令

指令文字的修正：擋住的是根目錄那一份時沒有 `--exclude` 這條路；步驟 6 失敗時兩條路由使用者選；已知限制加「根目錄一定要轉」。

修正後（macOS `/bin/bash` 3.2）：`tests/test-dd-agents.sh` exit 0、120 個 ✅、0 個 ❌；`shellcheck -S warning` 兩支 exit 0。ubuntu:24.04 容器（bash 5.2.21、mawk）修正後重跑：root exit 0、110 個 ✅（A13 以 root 不跑）；一般帳號 exit 0、120 個 ✅。

變異對照整張重跑（32 個變異），結果寫進 `scripts/CLAUDE.md` 的 `dd-agents-md.sh` 條目。重跑時又抓到兩則弱斷言，當場改掉：

- 「工作區只看沒 staged 的」0 紅：見上表 A5 ③
- 「檔名比對放寬」時「MY-CLAUDE.md 沒被轉」照樣綠：它斷言的是沒有多出 `n/AGENTS.md`，改成比對那個檔的內容沒變

指令文字的沙盒實跑（general-purpose subagent、sonnet；拋棄式 repo；指令副本只把腳本目錄換成 scratchpad 的 bin；結果都由主對話用指令核對，不看 agent 自述）：

| 臂 | 指令文字 | repo | 結果（核對） |
|---|---|---|---|
| r1 | 第一版 | 三層 CLAUDE.md | 8 步走完：2 個 commit、`git status --short` 0 行、三份 CLAUDE.md 都是一行、`src/api/AGENTS.md` 與原 CLAUDE.md `cmp` 相同、`--docfile` 印 `AGENTS.md`；之後只改程式的 commit rc=1、加同目錄 AGENTS.md rc=0 |
| r2 | 第一版 | `src/AGENTS.md` 內容不同 | 停在第 3 步：1 個 commit、0 行 |
| r3 | 補過一次字 | 同 r2 的形狀；被擋後使用者照建議下 `/dd-agents --exclude src` | 2 個 commit、0 行、根目錄轉了、`src/` 與 `src/api/` 沒變 |
| r4 | 步驟 4 修正後 | 三層 CLAUDE.md | 8 步走完：2 個 commit、0 行、三份都是一行、`src/AGENTS.md` 與原 CLAUDE.md `cmp` 相同、`--docfile` 印 `AGENTS.md` |
| r5 | 步驟 4 修正後 | 根目錄 `AGENTS.md` 內容不同 | 停在第 3 步：1 個 commit、0 行、兩份都沒變；它對使用者講的是先併成一份，沒有建議 `--exclude` |

各臂指出的不清楚處都改進了 `commands/dd-agents.md`。r4、r5 之後又補了兩句（沒給 `--exclude` 時那一段不寫；步驟 7 看到多出別的檔就停下），這兩句補完沒有再跑沙盒臂。

沒做的：

- 步驟 6 失敗、步驟 7 的 commit 被 gate 擋、`--apply` 做到一半失敗這三條分支，指令文字沒有沙盒臂走過（腳本那一半 A13 有測）
- 變異表沒有在 ubuntu 容器上跑
