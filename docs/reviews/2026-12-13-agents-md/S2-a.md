# S2 審查報告 a（審查者 B，sonnet（agent 定義的預設））

範圍：`2fbfc2a..0993e34`。2026-12-13，Workflow 平行派出的三個 `code-reviewer` 之一。本機路徑已換成 `<repo>`、`<scratchpad>`。

## 派工

Workflow 給它的 prompt 只有一句：讀派工檔、照做、交回報告全文。派工檔內容：

````
你是 code-reviewer，審 claude-dd 這個 repo（<repo>）的一段改動。職責：找漏洞。每條發現都要附證據（檔名加你引的原文、或你實跑的指令與輸出）；沒證據的不算。只用手上的資料判斷，需要外部查證的另外列出來交回。

材料在 <scratchpad>/s2-diff.md（共 1739 行）。用 Read 的 offset／limit 每次 300 行，讀到最後一行為止（Read 一次讀太多會靜靜截斷、不報錯）。scripts/dd-agents-md.sh、tests/test-dd-agents.sh、commands/dd-agents.md 一律讀材料裡 ③ 那一份；其他檔照常讀工作目錄。材料 ④ 是已經跑過、已確認的驗證，不要重跑整組測試。

審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 有「擋誤用的機制」、鑑別力測試與變異對照）。

背景：這段把專案記憶檔從 CLAUDE.md 轉成「AGENTS.md 放內容、同目錄留一份只寫 @AGENTS.md 的 CLAUDE.md（stub）」。設計在 docs/designs/2026-12-13-agents-md-design.md（S2 與測試清單 T-A1–T-A12）；gate 那一半（scripts/check-claude-md.sh 的 AGENTS 模式）是上一段 S1 做的，這段沒改它。專案規則在根目錄與 scripts/、tests/ 的 CLAUDE.md。

限制：不要改 repo 裡任何檔、不要 commit、不要跑 ./install-dd-pipeline.sh。要實跑就在 <scratchpad>/rv-<你的代號>/ 底下自己開拋棄式 git repo，把腳本複製過去跑（腳本找的是跟自己同目錄的 check-claude-md.sh）；跑完不用清。指令一律設好會結束的範圍，不要用 | head、| tail 接可能不結束的指令。

報告格式：Critical / Important / Smells 三級，每條：位置、問題、證據、具體失敗情境。最後兩節照寫：Not reported（你看過、判斷不算問題的）、What I ran（實跑的指令與結果）。不要把報告寫成檔，直接交回文字。

你的代號 B。重點：scripts/dd-agents-md.sh 本身的正確性 —— 會不會在哪種 repo 狀態下改錯檔、漏轉、轉一半留下 gate 過不了又沒講怎麼收拾的狀態、或把欠帳洗掉；前置檢查（dd.docfile、dd.stopped、工作區、gate、欠帳）各自擋不擋得住它宣稱的事、有沒有繞得過的路；路徑（空白、中文、開頭是 - 的目錄、換行以外的特殊字元、子模組、巢狀 repo、大小寫不分的檔案系統上的 claude.md）；set -e、bash 3.2、變數緊貼全形字；檔頭註解與訊息裡的每一句宣稱跟程式做的事一不一樣。建議實跑你懷疑的情境。
````

## 發現

逐字原文：

````
Critical 0 / Important 3 / Smells 0 — scripts/dd-agents-md.sh, HEAD 0993e34 (reviewer B). Findings 1 and 2 are not covered by the A1–A13 scenarios or by the "沒有測試的" list in scripts/CLAUDE.md.

[Important] scripts/dd-agents-md.sh:249-257 (convert_one) and 233-243 (fail_at). When a conversion fails midway, the half-converted file is not reported, and the "還沒有任何一份轉好" message is wrong.
  Failure: the repo has `.gitignore` containing `AGENTS.md`, an untracked `a/CLAUDE.md`, and a tracked root `CLAUDE.md`. `--apply` runs `mv a/CLAUDE.md a/AGENTS.md`, writes the stub, then `git add ... a/AGENTS.md` fails because the path is ignored. The script prints "❌ 轉到 a/CLAUDE.md 時失敗 … 還沒有任何一份轉好" and exits 5.
  Evidence: I ran this in a throwaway repo. `git status --short --ignored` showed `A  a/CLAUDE.md` (the stub, staged) and `!! a/AGENTS.md`, so the content now exists only in the ignored, untracked AGENTS.md. A `--plan` rerun then lists a/CLAUDE.md under "已是 stub 的（不動）", so the half-converted file looks done and nothing flags the stranded content. If the user commits, other clones get a stub and no content.
  Also: any later `|| return 1` step that fails after `mv` or `git mv` leaves the same unreported state. fail_at only lists `done_list`, which never includes the failed file.

[Important] scripts/dd-agents-md.sh:97-127 and 211-229 (no check that the root file ends up as a stub). If the root `CLAUDE.md` is excluded or absent, `--apply` reports success while the gate does not switch to AGENTS.md.
  Failure: `--apply --exclude CLAUDE.md` converts `a/CLAUDE.md` only.
  Evidence: it printed "✅ 轉好 1 份，都已 git add" and exited 0, but `check-claude-md.sh --docfile` printed `CLAUDE.md`. The same happened when the repo has no root CLAUDE.md at all (only `a/CLAUDE.md`): exit 0, docfile `CLAUDE.md`.
  Failure scenario: sub-directory CLAUDE.md files are now one-line stubs while the gate still treats CLAUDE.md as the memory file. Edits to the real content in `a/AGENTS.md` are invisible to the gate.
  commands/dd-agents.md step 6 does catch this (it stops without committing), but the script's own output says nothing, and neither the script nor the command says how to clean up the already-staged files. The "已知限制" list in scripts/CLAUDE.md names excluded directories, not an excluded or absent root.

[Important] scripts/dd-agents-md.sh:107 (`cmp -s "$p" ...`), :135 (`grep -c ... "$p"`). A top-level directory whose name starts with `-` is mishandled, because the path is passed without `--`.
  Failure: `-x/CLAUDE.md` and `-x/AGENTS.md` have identical content.
  Evidence: `cmp: invalid option -- /` was printed and the script reported "-x/AGENTS.md：已經存在，而且內容跟 -x/CLAUDE.md 不一樣", exit 4 (a false blocker). With a single `-x/CLAUDE.md` mentioning CLAUDE.md, `grep: invalid option` and `line 136: [: : integer expression expected` appeared in the output, and the mention count was silently dropped.
  Paths are relative to the repo root, so this only bites top-level directories starting with `-`. The rest of the script uses `--` correctly, so this is an inconsistency, not a design choice.

Not reported (looked at, judged not a problem):
- Dangling stub (a root CLAUDE.md that is already `@AGENTS.md` with no AGENTS.md): the gate-based owed check refuses with exit 3 and a readable message. This is not a hole.
- `eval`-based `add()`: path contents are expanded once, as values, inside double quotes. I found no injection through `$ `, quotes or backticks.
- `set -e` inside `convert_one`: it is called in an `||` context, so `set -e` is off there, but every command in it has an explicit `|| return 1`.
- Full-width characters after variables: every spot I checked uses `${}`, or the next character is a space.
- Header comments versus behaviour for exit 3, 4 and 5, and "根目錄排最後": they match the code. The partial-failure message matches too, except for the gap in finding 1.
- Case-insensitive file systems, submodules, nested repos, paths with spaces or Chinese characters: I read the code but did not run them, because `ls-files` lists a nested repo as a directory and `*/CLAUDE.md` is case-sensitive. These cases were not run and nothing in the diff suggests a defect.
- I did not run the script under `/bin/bash` 3.2 specifically (I used `bash` on this macOS machine). A syntax read found no bash-4-only constructs. Please check this on the macOS CI job.

What I ran (all in <scratchpad>/rv-B/, throwaway git repos, copies of the HEAD scripts):
- `bash dd-agents-md.sh --apply --exclude CLAUDE.md` in a repo with a root and an `a/` CLAUDE.md → rc 0, "轉好 1 份"; `check-claude-md.sh --docfile` → `CLAUDE.md`
- `--apply` in a repo with only `a/CLAUDE.md` → rc 0; `--docfile` → `CLAUDE.md`
- `--plan` with `-x/CLAUDE.md` and `-x/AGENTS.md` identical → `cmp: invalid option`, false blocker, rc 4
- `--plan` with `-x/CLAUDE.md` containing the text "CLAUDE.md" → `grep: invalid option` plus `[: : integer expression expected`, rc 0
- `.gitignore` containing `AGENTS.md`, untracked `a/CLAUDE.md`, then `--apply` → rc 5 with the misleading "還沒有任何一份轉好"; `git status --ignored` showed the stub staged and `!! a/AGENTS.md`; `--plan` rerun showed "已是 stub"
- Same ignore rule but a tracked root CLAUDE.md → converted fine (rc 0): `git mv` onto an ignored path works for tracked files, so only untracked sources fail
- Root CLAUDE.md that is already `@AGENTS.md` with no AGENTS.md → rc 3 via the gate's owed check
````

## 處置

查證與重疊項在 `S2-judge.md`。

- B1（做到一半失敗時那一份的狀態沒報）：採納（Important）。兩處改：①動手之前先擋 —— 未追蹤的 `CLAUDE.md` 而同目錄 `AGENTS.md` 路徑被 ignore、要補 stub 的 `CLAUDE.md` 路徑被 ignore，都列進擋住清單（exit 4，任何檔都沒改；測試 A15）②`fail_at` 多印兩行講明失敗的那一份可能停在一半、給 `git status --short --ignored` 的指令。「還沒有任何一份轉好」那句留著（它講的是已經轉好的清單是空的），前面多了那兩行。其他 `git add` 失敗的原因沒有測試，記在 `scripts/CLAUDE.md`「沒有測試的」。
- B2（根目錄被排除或不存在時印成功而 gate 沒改認）：採納（Important）。分類階段加一項：根目錄的 `CLAUDE.md` 轉完不會是 stub 就列進擋住清單（exit 4；測試 A14）。指令文字與已知限制同步。
- B3（路徑沒接在 `--` 後面）：採納（Important）。`cmp -s --`、`grep -c -e … --`（測試 A16）。
