# S2 審查報告 c（審查者 C，sonnet（agent 定義的預設））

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

你的代號 C。重點：commands/dd-agents.md 的每一步照字面做會不會出事（只靠腳本新行為的檢查、--commands-only 更新的人手上沒有腳本時、被擋下之後留下的狀態、步驟 6 失敗時、步驟 7 的 commit 被 gate 擋時）、它對腳本輸出字串的依賴（「轉好」「都已 git add」「現在跑 --apply 會被拒絕」「沒有要轉的。」）跟腳本實際印的一不一樣；以及這段 diff 動到的文件宣稱與同步點：CHANGELOG.md、兩份 README、DD_PIPELINE_ARCHITECTURE.md、根目錄 CLAUDE.md、scripts/CLAUDE.md、tests/CLAUDE.md、install-dd-pipeline.sh 的陣列與訊息、ci.yml、tests/test-install.sh —— 逐句核「這句話在 HEAD 成立嗎」，並照根目錄 CLAUDE.md「新增 Script 步驟」「新增 Command 步驟」「注意事項」裡講要同批改的地方，找有沒有漏改的（例如 --uninstall、--help、UPGRADING.md）。
````

## 發現

逐字原文：

````
Critical 0 / Important 4 / Smells 0 — 2fbfc2a..HEAD（0993e34）C 角度：commands/dd-agents.md 逐步照字面、對腳本輸出字串的依賴、文件宣稱與同步點

[Important] commands/dd-agents.md:30-33（步驟 3 的 `--exclude` 說明）對最常見的擋住情況（根目錄 AGENTS.md 與 CLAUDE.md 內容不同）給的處理辦法走不通
  Failure: 專案根目錄已有給別的工具用的 AGENTS.md，內容跟 CLAUDE.md 不同。--plan 回 exit 4，只列 `AGENTS.md：已經存在…`。指令叫使用者「值填目錄的路徑，例如 src」，根目錄沒有這種路徑。
    `--exclude .` 腳本接受卻不匹配任何檔，仍然 exit 4，沒有提示。
    `--exclude CLAUDE.md` 會讓子目錄照轉，步驟 5 印「轉好 1 份，都已 git add」，之後步驟 6 的 `--docfile` 印 CLAUDE.md，指令停下。結果是 a/AGENTS.md、a/CLAUDE.md 已 staged、沒 commit，指令文字沒說怎麼收拾。
  Evidence: 我跑的 run3.sh：`--plan` 得 rc=4；`--plan --exclude .` 得 rc=4，輸出裡「已經存在」仍有 1 行；`--apply --exclude CLAUDE.md` 得 rc=0，之後 `check-claude-md.sh --docfile` 印 `CLAUDE.md`，`git status --short` 為 `A  a/AGENTS.md` 與 `M  a/CLAUDE.md`。
    沙盒乾跑 r2、r3 只測了 `src/` 這種子目錄（材料 ④），沒有根目錄的案例。

[Important] tests/test-dd-agents.sh：指令靠這幾個字串判定，沒有任何測試釘住
  Failure: 有人把腳本 656 行的「✅ 轉好 N 份，都已 git add」改一個字，或改掉 558 行的「現在跑 --apply 會被拒絕」，96 則測試仍全綠。
    指令步驟 5 規定「要有『轉好』與『都已 git add』才算成功」，於是每次轉換成功都被判失敗。步驟 3 的拒絕分支也認不出來，使用者被引到 --apply 才被擋。
  Evidence: `grep -n '會被拒絕\|沒有要轉的\|都已 git add\|轉好' tests/test-dd-agents.sh`，只有 109 行 `said "沒有要轉的"` 和 A13 的說明文字（267、280、284 行）命中。「都已 git add」「現在跑 --apply 會被拒絕」都 0 命中。
    scripts/CLAUDE.md 的「沒有測試的」清單自己承認 `--plan` 那個提醒沒測。那條提醒是指令步驟 3 第二個分支的觸發字串，不能算無關緊要。
    「轉好」「都已 git add」目前確實跟腳本一致（656 行），風險是漂移後沒人發現。

[Important] DD_PIPELINE_ARCHITECTURE.md「部署清單（使用率盤點制）」只改了清單文字和數字，沒有 /dd-agents 的加入日期與實證來源
  Failure: 這一節的規則是 repo 只保留有實證使用紀錄的元件，每個元件都記日期與實證來源（dd-stop 在 172-173 行有，api-design、db-migration 也有）。
    /dd-agents 與 `dd-agents-md.sh` 只在 165 行被數進「三個指令」，沒有 2026-12-13 的條目。之後沒人查得到它的依據（tests/test-dd-agents.sh、docs/designs/2026-12-13-agents-md-design.md）。CI 不會擋。
  Evidence: 根目錄 CLAUDE.md「部署清單」一節寫「各元件的加入日期與實證來源見 DD_PIPELINE_ARCHITECTURE.md「部署清單」」。
    `sed -n 163,182p DD_PIPELINE_ARCHITECTURE.md`：dd-stop 與規則都有條目，dd-agents 沒有。

[Important] commands/dd-agents.md 的最後三句與步驟 8 補字之後，沒有重新乾跑
  Failure: 根目錄 CLAUDE.md「新增 Command 步驟」要求改指令也照 Skill 步驟 3 乾跑。材料 ④ 自己寫「最後三句補字之後 r1 那條路（完整 8 步、不帶 --exclude）沒有重跑」。
    步驟 5、6、7、8 的現行文字，只有第一版的 r1 跑過。補的字包含「步驟 6 等步驟 5 跑完才跑」和「行數清單以步驟 5 的輸出為準」。
  Evidence: 材料 ④ 1734-1738 行。

What I ran
- Read lessons.md、s2-diff.md 全部 1739 行（含 ③ 新檔整檔、④ 驗證）。
- `grep -rn '\$[0-9]' skills/*/SKILL.md commands/*.md` → 無輸出（commands/dd-agents.md 沒有 `$<數字>`）。
- `git grep dd-stop` 掃 README×2、DD_PIPELINE_ARCHITECTURE、install-dd-pipeline.sh、ci.yml、UPGRADING、全域模板 → 需要同步列指令或腳本的地方都已含 dd-agents。shellcheck 清單逐檔數是 16，跟架構文件寫的 16 一致。
- 讀 install-dd-pipeline.sh 的 `uninstall()` → 移除是靠 ALL_DD_COMMANDS 與 DD_SCRIPTS 兩個陣列，會一併移除 dd-agents，不必另改。
- `grep -n 'is_stub()' -A8 scripts/check-claude-md.sh` → 跟 dd-agents-md.sh 的 is_stub awk 逐字相同。gate 264 行的註解寫著呼叫端要先 grep 確認 `--docfile`；指令步驟 6 沒做，但設計文件 S2-2 明寫不加，見 Not reported。
- 拋棄式 repo（scratchpad/rv-C，run.sh）：
  - docs/reviews 開著、段落中途有 code commit 沒報告 → gate 不帶參數 rc=0，`--plan` 正常列清單。
  - .gitignore 有 AGENTS.md → `--apply` rc=0，AGENTS.md 照樣 staged。
  - 沒有任何 commit 的 repo → `--apply` rc=0，`--docfile` 印 AGENTS.md，commit rc=0。
- run2.sh：從 a/b 子目錄跑 `--apply` → rc=0；從子目錄跑 `--docfile` 印 AGENTS.md；commit rc=0。（第一版 setup 有誤：repo 缺 a/b/CLAUDE.md、我用 `| head` 截斷了輸出，都已修正後重跑。）
- run3.sh：根目錄 AGENTS.md 不同的案例，結果見第一條。

Not reported
- 指令步驟 6 沒先 grep `--docfile`：dd-agents-md.sh 存在就代表 create_scripts 已把同版 gate 一起部署，步驟 1 已經擋掉 `--commands-only` 的情況。設計文件 S2-2 也明寫這是有意的，我沒有找到會出事的情境。
- 設計文件寫 test-install.sh 要加 `--uninstall` 斷言，diff 沒加。uninstall 靠 DD_COMMANDS 與 DD_SCRIPTS 陣列，部署與移除用同一個陣列，不會單獨漂移，所以不算缺陷。
- `--exclude` 的值含空白或中文時，指令文字沒提醒要加引號。這是模型自然會做的事，我沒有實際失敗的證據。
- CHANGELOG 與 README 寫「工作區有沒 commit 的改動」會拒絕，腳本實際只看已追蹤的改動。未追蹤的檔不算，scripts/CLAUDE.md 已記為限制②。
- 步驟 6 失敗後留下的 staged 狀態，指令只說「由使用者決定」，沒給還原指令。這跟第一條同一類，因此不另列。
- 沒跑：ubuntu、mawk 上的測試（材料 ④ 已註明沒跑）；沒重跑整組測試。
- 材料 ④ 的 PostToolUse hook 提示「exit code 偵測」是我 grep 到指令文字裡的字樣，不是真的錯誤。
````

## 處置

查證與重疊項在 `S2-judge.md`。

- C1（根目錄 AGENTS.md 內容不同時，指令給的 `--exclude` 走不通）：採納（Important）。腳本那一半是 B2（排除根目錄直接擋）；指令步驟 3 補一句：擋住的是根目錄那一份時沒有 `--exclude` 這條路。步驟 6 失敗時補上兩條路由使用者選。補字後另跑一個沙盒臂（根目錄 AGENTS.md 不同），結果記在 `S2-judge.md`。
- C2（指令靠的字串沒有測試釘住）：採納（Important）。A1 加 `said "都已 git add"`、`said "✅ 轉好 4 份"`；A3 加工作區不乾淨的 `--plan` 與 `said "現在跑 --apply 會被拒絕"`。`沒有要轉的` 原本就有。
- C3（架構文件「部署清單」沒有加入日期與來源）：採納（Important）。補了 2026-12-13 那一句。
- C4（補字之後沒有重跑完整 8 步）：採納（Important）。用最終版文字另跑一個沙盒臂（三層、不帶 `--exclude`），結果記在 `S2-judge.md`。
