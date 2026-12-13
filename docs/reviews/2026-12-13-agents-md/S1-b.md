# S1 審查者 A（2026-12-13）

## 派工

Workflow 工具平行派出，`agentType: code-reviewer`，model：opus。範圍 `git diff ea9464a 52a666b`。派工 prompt（路徑已去識別）：

````
你是程式碼審查者 A。職責：找漏洞，每條附證據（檔名與你讀到的原文、或你實跑的指令與輸出），沒證據不算。不寫優點。
材料檔：<scratchpad>/s1ag-diff.md（共 2009 行）。用 Read 的 offset／limit 每次 300 行讀到最後一行（一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀材料檔裡那一份，不讀工作目錄（另一個 agent 正在改工作目錄）；沒被改到的檔照常讀 <repo> 底下的。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這次 diff 是「擋誤用的機制」與「測試的鑑別力」）。
材料檔「④ 已跑過的驗證」已確認，不要重跑整支測試；要驗某個具體輸入時，在 $(mktemp -d) 開拋棄式 git repo、用 `git show HEAD:scripts/check-claude-md.sh` 取出的 gate 副本實跑，跑完刪掉，不要動專案工作目錄的任何檔。
只用手上的資料判斷，需要外部查證的列出來交回。
你的重點：tests/test-gate.sh 的 ⑱ 與它要測的 gate 新程式碼：每則斷言成立時到底證明了什麼、哪些設計宣稱（設計文件 D1、D2、D5）沒有任何斷言釘住、哪些斷言會因為別的原因而綠（例如擋下的理由不是它以為的那一個）、測試清單 T-G1–G8（設計文件「要新增的測試清單」）有沒有漏做。
交回格式：每條「級別（Critical／Important／Smell）｜位置｜問題｜證據｜具體失敗情境」；最後列「Not reported」（看過、判定不算問題的）與「What I ran」。直接把報告當回覆文字交回，不要寫成檔。
````

## 發現

審查者交回的原文（路徑已去識別）：

````
Critical 0 / Important 3 / Smell 1：審查範圍 ea9464a..52a666b（gate 程式讀材料檔 ③ 的 scripts/check-claude-md.sh，測試讀 tests/test-gate.sh 的 ⑱）

Important｜scripts/check-claude-md.sh:55-56、372-382（材料檔 ③ 的行號）｜D2(b) 要求「staged 的 CLAUDE.md 同目錄有 AGENTS.md 時只能是 stub」。這條對根目錄永遠查不到：AGENTS 模式本身是從 index 裡的根目錄 CLAUDE.md 判出來的，根目錄 stub 一被寫進內容，同一個 commit 就判成 CLAUDE 模式，bad_stub 那段不會跑。⑱ 只測了 `a/CLAUDE.md`（h4），沒有斷言釘住根目錄這種情況｜證據：拋棄式 repo（已轉換：根目錄是 stub、有 AGENTS.md、`a/` 也有 stub）執行 `echo 規則全文 >> CLAUDE.md; git add CLAUDE.md; git commit` 得到 exit=0，`--docfile` 印 `CLAUDE.md`。接著改 `a/x.sh` 加 `a/AGENTS.md` 再 commit，exit=1，訊息是「a/CLAUDE.md（該目錄有程式碼變更，但 CLAUDE.md 未一起 staged）」｜失敗情境：有人往根目錄 stub 加一行規則，commit 照過，整個 repo 不知不覺退回 CLAUDE 模式。之後 gate 反過來要每個目錄把內容寫進 stub，正是 bad_stub 要擋的狀態，等於自相矛盾。

Important｜scripts/check-claude-md.sh:361（`--diff-filter=ACMR`）與 375-382｜bad_stub 只掃 ACMR，型別變更（T）不在其中。所以把 stub 換成 symlink、而且這次沒改程式碼的 commit 會放行。這違反 D2 的「staged 的 CLAUDE.md…不可以有 stub 以外的內容」與「symlink 不算 stub」。h7（T-G6c）同批改了 `m/z.sh`，擋下它的是 no_stub，所以沒測到這條路｜證據：拋棄式 repo 執行 `rm a/CLAUDE.md; ln -s ../README a/CLAUDE.md; git add -A`，`git diff --cached --name-status` 印 `T	a/CLAUDE.md`，commit exit=0｜失敗情境：`a/` 的 stub 失效，照 docs/measurements/2026-12-13-agents-md-stub.md 的實測，Claude Code 不再載入 `a/AGENTS.md`，gate 也沒擋。同類情況：只 `git rm a/CLAUDE.md`、不改程式碼也是 exit=0（實跑）。D2(a) 本來只管「這次要求記憶檔的目錄」，所以刪除這條是設計上的缺口，要不要補由設計決定。

Important｜tests/test-gate.sh ⑱ h3 的 `said "@AGENTS.md"`（材料檔第 401 行）｜T-G5 要求「輸出含修法」，D2 也寫「擋下時印的修法寫明…」。但 `@AGENTS.md` 已經出現在 no_stub 的標題行（gate 第 439 行「缺少一行 @AGENTS.md 的 CLAUDE.md…」），不在修法行裡。gate 第 441-443 行的修法整段刪掉，這則照樣是綠的｜證據：讀到的 gate 第 439 行原文含 `@AGENTS.md`；第 441 行起才是「→ 這個專案的記憶檔內容放 AGENTS.md，同目錄另放一份…」｜失敗情境：修法文字被刪或改壞，⑱ 沒有一則會紅，D2 的「印怎麼修」沒有任何斷言釘住。

Smell｜tests/test-gate.sh ⑱ h6（T-G6b「該目錄改程式碼 → 擋」）｜設計寫的是「照 (a) 要求 AGENTS.md＋stub」，但這則只斷言 `said "old/AGENTS.md"`（missing 那份清單），沒有斷言 `old/CLAUDE.md` 被列進 no_stub。stub 那一半在「目錄已有全文 CLAUDE.md」這種情況下沒被釘住｜證據：讀 ⑱ 第 413-415 行，與 gate 第 394-397 行的 no_stub 判斷｜失敗情境：日後有人讓 no_stub 跳過「已有全文 CLAUDE.md」的目錄，⑱ 照樣是綠的。

Not reported：D5「既有情境不改斷言」我核過，test-gate.sh 的 diff 只有新增 ⑱ 一段。T-G1、G2、G3、G4、G4b、G5、G6、G6b、G6c、G7、G8 在 ⑱ 裡都有對應的情境，沒有漏做。T-G4／G4b 擋下的理由確實是 no_root（bad_stub 那段因為 AGENTS.md 不在 index 而 continue，missing 也是空的）。h1 擋下的理由確實是缺 `a/AGENTS.md`。h4 只靠 bad_stub 擋（沒有起點檔，owed 是空的）。只刪根目錄 AGENTS.md 會被 no_root 擋（實跑 exit=1）。「欠帳用現在的檔名回頭算」scripts/CLAUDE.md 已寫明是已知限制，留給 S2。T-G7 的容許寫法只透過 `--docfile`（讀工作目錄）測，但 index 那條路用的是同一個 `is_stub`。UTF-8 BOM、行中夾 CR 的 stub 會被判成不是 stub，屬於邊角情況，沒實測 Claude Code 會不會載入，所以沒報。ubuntu／mawk 沒跑，要外部查證：在 ubuntu 容器跑 `bash tests/test-gate.sh`，確認 `is_stub` 的 `gsub(/^[ \t]+|[ \t]+$/,"")` 在 mawk 下行為一樣。

What I ran：
- `git show HEAD:docs/designs/2026-12-13-agents-md-design.md | grep -n 'D1\|D2\|D5\|T-G\|測試清單'` → 取得 D1、D2、D5 與 T-G1–G8 原文
- 拋棄式 repo（`mktemp -d`，gate 取自 `git show HEAD:scripts/check-claude-md.sh`，跑完 `rm -rf`）共五格：
  - 根目錄 stub 加內容 → commit exit=0，`--docfile`=CLAUDE.md
  - 接著改 `a/` 的程式加 `a/AGENTS.md` → exit=1，要求 `a/CLAUDE.md`
  - stub 換成 symlink（T）→ exit=0
  - `git rm a/CLAUDE.md` → exit=0
  - `git rm AGENTS.md` → exit=1，no_root 訊息
````

## 處置

- 根目錄 stub 被寫進內容就靜靜退回 CLAUDE.md（Important）：採納，與 C 的第 1 條重疊。拋棄式 repo 重跑得到一樣的結果；gate 加 `left_mode`，測試加「根目錄 stub 被寫進內容」「被刪掉」「取消轉換」三則。
- 型別變更（T）與只刪 stub 不擋（Important）：採納，與 B 的第 1 條重疊。gate 那個迴圈改成掃 `--diff-filter=ACMRTD` 的 CLAUDE.md 與 AGENTS.md；測試加「只刪 a/CLAUDE.md」「只把 a/CLAUDE.md 換成 symlink」。
- `said "@AGENTS.md"` 釘不住修法（Important）：採納。改成比修法那幾行才有的「Claude Code 靠它載入同目錄的 AGENTS.md」。
- h6 沒斷言 `old/CLAUDE.md`（Smell）：採納，加一則 `said`。
- 外部查證（ubuntu、mawk 上的 `is_stub`）：步驟 5 在 ubuntu:24.04 容器跑，結果記在 `S1-judge.md`。
