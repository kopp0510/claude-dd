# S1-c（審查者 C，sonnet（agent 定義））

## 派工

Workflow 腳本（逐字；共用 prompt 加上這個審查者的偏重那一句，`label: C`）：

````js
export const meta = {
  name: 's1-step4-review',
  description: 'S1 步驟 4：平行派 3 個 code-reviewer 審 plan-review Workflow 段落',
  phases: [{ title: 'Review' }],
}
const F = '<scratchpad>/s1-review-diff.md'
const base = '你是 code-reviewer，審 repo /Volumes/T7/home/project/my_project/claude-dd 這一段（S1：plan-review 改走 Workflow）。\n' +
  '材料檔：' + F + '（1512 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。' +
  '被改到的檔一律讀材料檔裡那一份、不讀工作目錄；沒被改到的檔照常讀。材料第 ④ 節的驗證已經跑過，不要重跑。\n' +
  '審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段改了識別符、加了測試斷言、寫了「讓 X 可偵測」的退路判準）。\n' +
  '職責：找漏洞，每條附證據（路徑:行與原文、或你實跑的指令與輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。' +
  '特別看：註解與文件裡的宣稱（行號、函式名、實測結論、引用別處的句子）在 HEAD 還成不成立；安裝腳本在 set -e 與 bash 3.2 下的行為；SKILL.md 的指示會不會讓主對話走錯路。\n' +
  '報告分級 Critical / Important / Smells，另列 Not reported（看過但不報的與理由）與 What I ran。'
const lenses = [
  { label: 'A-opus', model: 'opus', extra: '你負責最需要推理的部分：tests/test-install.sh 的新斷言與它要測的安裝程式碼，斷言成立時到底證明了什麼；review.workflow.js 的重派、補派、null 分支邏輯。' },
  { label: 'B', extra: '你偏重 SKILL.md、skills/plan-review/CLAUDE.md、根目錄 CLAUDE.md、CHANGELOG、README 的文字宣稱與程式碼是否一致。' },
  { label: 'C', extra: '你偏重 install-dd-pipeline.sh 的部署與移除（備份、冪等、--update、--commands-only、uninstall 的 glob），以及漏改的同步點。' },
]
phase('Review')
const out = await parallel(lenses.map((l) => () => agent(base + '\n' + l.extra,
  Object.assign({ label: l.label, phase: 'Review', agentType: 'code-reviewer' }, l.model ? { model: l.model } : {}))))
return out.map((r, i) => '<<<' + lenses[i].label + '>>>\n' + (r === null ? 'NULL' : r)).join('\n\n')
````

## 發現

Critical 0 / Important 2 / Smells 1 — S1 (4ec0743..HEAD 加步驟 3 simplifier 的未 commit 改動)，偏重 install-dd-pipeline.sh 的部署與移除

[Important] README.md:68、README.md:88、README.zh-TW.md:89 沒寫新增的 `~/.claude/workflows/`（部署、備份、移除）。
  Failure: 使用者看 README 以為覆蓋與移除只動 skill、agent、command、script、output style；實際 `--uninstall` 會 `rm -f ~/.claude/workflows/<skill>.*.workflow.js`，覆蓋也會備份到 `backups/pre-install-*/workflows/`。README:62 與 CHANGELOG 有提安裝，但這幾處「What installing changes」「--uninstall removes…」的清單沒補。根目錄 CLAUDE.md 明列這兩段屬 CI 不驗、要手動同步的區塊。
  Evidence: README.md:88 原文「`--uninstall` removes the skills, agents, commands, scripts and output styles this repo deployed」；`grep -n workflows README.md README.zh-TW.md` 只命中 README.md:62 與 README.zh-TW.md:63。

[Important] DD_PIPELINE_ARCHITECTURE.md:54、:78-81 的「覆蓋前自動備份」與安裝行為保證只列 skills / agents / commands / scripts / output-styles，沒有 workflows。
  Failure: 架構文件講的部署與備份範圍與安裝腳本不符。CLAUDE.md 把這份文件列為 CI 不驗的同步點。
  Evidence: DD_PIPELINE_ARCHITECTURE.md:54 原文「scripts / output-styles 會在下次安裝時被覆蓋（覆蓋前自動備份到 `~/.claude/backups/`）」；`grep -n workflow DD_PIPELINE_ARCHITECTURE.md` 沒有任何與 `~/.claude/workflows/` 相關的命中。

[Smell] 可偵測性缺口：`check_builtin_skills`（install-dd-pipeline.sh:600-640）只用 `diff -rq` 比 skill 目錄，不看 `~/.claude/workflows/` 那份。
  Failure: workflows 檔被刪或過期時，`--check` 仍印「plan-review 已安裝」，使用者要等 SKILL.md 呼叫報 `not found` 才知道。這是判斷，不是硬違規。DD_PIPELINE_ARCHITECTURE.md:179 的 CI 防線表寫「`--check` 把過期的 skill、agent 印成『已安裝』」，這份新部署物不在它的涵蓋範圍內。

Not reported（看過但不報）:
- `--update`：呼叫 install_builtin_skills（行 1707），所以會連帶部署 workflows。`--commands-only` 不裝 skills（行 1714），所以不部署 workflows，與 CHANGELOG 說法一致，沒問題。
- set -e、bash 3.2：`for f in dir/*.workflow.js` 無命中時 `[ -f "$f" ] || continue` 有保護，其他 skill 也不會誤傷。`local skill f name target` 沒有 bash 4 語法，`echo -e "${name}:"` 緊貼全形字處都有 `${}`。`cmp -s` 接在 elif，`set -e` 不會誤中止。
- 備份與冪等：`backup_before_overwrite "workflows" "$target"` 沿用既有機制。內容相同走「已是最新」且不備份，T 的冪等斷言（無備份）涵蓋。「已更新」分支沒有測試，但程式碼可直接讀出無誤，沒有失敗情境，不報。
- uninstall glob：`rm -f "$WORKFLOWS_DIR/$skill."*.workflow.js` 對 `plan-review.review.workflow.js` 命中（`plan-review.` + `review` + `.workflow.js`）。也會刪使用者自己取名為 `plan-review.*.workflow.js` 的檔，機率極低，不報。無命中時 `rm -f` 不報錯。`workflows/` 目錄本身留空，無害。
- 輸出外觀：skill 清單最後一列與 workflow 行都用 `└──`，只是外觀。
- 識別符 grep：`git grep` 新句「使用者同意步驟 4 與 plan-review 用 Workflow」命中 7 處（CHANGELOG、CLAUDE.md、README.zh-TW.md、安裝腳本、dd-loop SKILL.md、plan-review SKILL.md、全域模板），舊句只剩 CHANGELOG.md:29（已發布區塊，不可改）。`log_` 已被 simplifier 全部改成 `dispatchLog`（工作目錄版整檔 grep 無殘留）。
- SKILL.md 與腳本的定位字串：「【審查者範本】」「（審查者範本到此結束）」「這一批全部回來之後，先做**讀檔檢查**」「就是沒過。」「再對**每一條**批評做對抗驗證」「材料在這個檔：」都在 SKILL.md 材料版原文找得到，起訖一致。

需外部查證（我沒跑）:
- `claude -p` 裡 `~/.claude/workflows/` 以 `name` 呼叫的實測結論（measurement 文件的 wfC、wfD）靠使用者提供的實測，我只核對文件內一致，沒有重跑。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md → 全讀
- Read 材料檔 1–1512 行 → 全讀
- grep -n install_builtin_skills / backup_before_overwrite / COMMANDS_ONLY / --update install-dd-pipeline.sh → 呼叫點行 1707、1716，`--commands-only` 在行 1714 跳過
- sed -n 185,215p、760,805p、600,640p、1695,1745p install-dd-pipeline.sh → 讀函式內容與 main 流程
- grep -n 'workflows' README*.md DD_PIPELINE_ARCHITECTURE.md UPGRADING.md tests/*.sh scripts/*.sh → 只命中 README.md:62、README.zh-TW.md:63 與 tests/test-install.sh；ARCHITECTURE、UPGRADING 與 README 的移除與覆蓋說明段沒有
- git grep -n '使用者同意步驟 4 與 plan-review 用 Workflow' / '使用者同意步驟 4 用 Workflow' (排除 docs) → 新句 7 處、舊句僅剩 CHANGELOG.md:29
- sed -n 88p README.md、sed -n 50,56p DD_PIPELINE_ARCHITECTURE.md → 確認上述兩個 Important 的原文
- git status --short → 只有 install-dd-pipeline.sh 與 review.workflow.js 兩個未 commit 修改（即材料 ② 的 simplifier 改動）

## 處置

- Important 1、2：同 a 的 Important 3，已修（README 覆蓋與移除兩段、ARCHITECTURE 備份與可回復兩段）
- Smell（`--check` 不比 workflows/ 那份）：採納為已知限制，寫進文件（README 與 ARCHITECTURE 的「不比」清單加上 workflows/），不改程式
