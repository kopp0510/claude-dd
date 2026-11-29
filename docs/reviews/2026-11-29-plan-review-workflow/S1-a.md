# S1-a（審查者 A-opus，opus）

## 派工

Workflow 腳本（逐字；共用 prompt 加上這個審查者的偏重那一句，`label: A-opus`）：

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

Critical 0 / Important 3 / Smells 0 — S1 範圍 `git diff 4ec0743 HEAD` 加上步驟 3 還沒 commit 的改動（材料檔 ①②③）

主路線的讀檔檢查和裁決者，各自只讀 SKILL.md 的一段；而判準有一部分寫在那一段之外，它們讀不到。安裝與測試這邊沒有找到會出錯的地方，只有文件少寫了新的部署目錄。

[Important] skills/plan-review/review.workflow.js:1056-1058（材料第 1055–1059 行）讀檔檢查 agent 看不到「引用審查包的行不算讀過專案的檔」這條規則
  Failure: 某個 haiku 審查者只引用了審查包（scratchpad 裡的 pack.md）的 `路徑:行`。opus 去讀那幾行，內容對得上，就判「過」。結果沒讀過專案的審查者被算成有效，退路裡會被擋下的情況，主路線放行了。
  Evidence: 這條規則只寫在 SKILL.md「材料在這個檔：」那一段（材料第 1206 行：「只引用它的行，不算讀過專案的檔（讀檔檢查抽的是專案裡的 `路徑:行`）」）。檢查 prompt 只叫它讀「這一批全部回來之後…」到「就是沒過。」（材料第 1360–1362 行，那段只寫「它引用的 `路徑:行`」），prompt 裡也沒有給 `a.pack`，它分不出哪些引用指向審查包。
  Fix: 在檢查 prompt 裡附上 `a.pack`，再加一句「只引用這個檔的行不算過」。

[Important] skills/plan-review/review.workflow.js:1120（材料第 1120 行）裁決者從「再對**每一條**批評做對抗驗證」開始讀，並被告知「那一行之前的段落不是給你的」；但它在這段要用的「三個條件」，定義寫在這一行之前
  Failure: 裁決者照指示用 offset 從第 1369 行開始讀，讀不到重大和小事的定義（①常走的路 ②照做會錯 ③後面的關卡抓不到），只能自己猜要怎麼分。分錯會直接改變結論（`通過` 或 `不通過（N 條重大）`）。wfC、wfD 只埋了 1 條明顯的重大缺失，這兩發的結果證明不了分類沒問題。
  Evidence: SKILL.md 第 1371 行（材料行號）「照審查者範本那條三個條件自己重判」、第 1378 行「嚴重度一樣照三個條件自己重判」；定義在第 1344–1349 行，落在【審查者範本】裡，在裁決者讀的範圍之前。
  Fix: 讀的範圍加上第 1344–1349 行；或在 prompt 裡寫明「三個條件見【審查者範本】裡『三個都符合才是重大』那幾行」。

[Important] DD_PIPELINE_ARCHITECTURE.md:36-40 和 README.md:68（中文版 README 同一段）講部署目標的地方都沒寫 `~/.claude/workflows/`
  Failure: 有人照架構圖的「部署目標，可隨時由 repo 重建」，或照「What installing changes」的「同名檔會被取代」去盤點會被覆蓋、會被刪的東西時，看不到 workflows/。但這段之後，安裝會備份並覆蓋 `workflows/plan-review.review.workflow.js`，uninstall 會刪掉 `workflows/<skill>.*.workflow.js`。
  Evidence: 架構圖第 38 行只寫 `skills/  agents/  commands/  scripts/  output-styles/`。README.md:68 寫「A skill, agent, command, script or output style already under `~/.claude/`… is replaced」。設計文件做法 4 判定「DD_PIPELINE_ARCHITECTURE.md…不改」時，只查了 plan-review 這個字串，沒查部署目錄清單。

What I ran
- 用 Read 讀完 ~/.claude/skills/dd-loop/lessons.md，和材料檔 1–1512 行（分 300 行一次讀）→ 已讀完
- `grep -n 'BUILTIN_SKILLS=\|ALL_SKILLS=\|backup_before_overwrite()…' install-dd-pipeline.sh` 加上讀 187–201 行 → BUILTIN 和 ALL 都等於 PROMOTED；`backup_before_overwrite` 收任意分類名稱，備份的對象可以是單一檔
- `git grep -n 'output-styles/'` 與 `'workflows'`（README 兩份、ARCHITECTURE、UPGRADING）→ 架構圖和「What installing changes」都沒寫 workflows/
- 讀 `sed -n 20,45p DD_PIPELINE_ARCHITECTURE.md`、`sed -n 64,80p README.md` → 就是上面第 3 條的原文
- 讀 `sed -n 56,92p tests/test-install.sh` → 「重跑冪等」和「`--force` 不重寫」靠「不產生 backups/」判定，已經涵蓋 workflow 檔走 cmp 那一支
- `git grep -n '使用者同意步驟 4 用 Workflow' -- . ':!docs'` → 只剩 CHANGELOG.md:29，在已發布的區塊裡，照規則不改
- `git grep -n 'log_\b' -- skills/plan-review` → 0 筆，舊識別符已經換乾淨
- `git grep -n 'plan-review'`（task-planner 和 design-brainstorm 的 SKILL.md）→ 引用的步驟號和「沒跑成」的判準，和新版 SKILL.md 一致

測試斷言證明了什麼：首次安裝的 `cmp -s` 證明部署的內容和 repo 逐位元組相同。uninstall 那兩條證明部署的 workflow 檔被刪了，而且 workflows/ 目錄本身沒被 rm -rf（`mine.js` 還在）。沒證明的有兩件：使用者自己取名 `*.workflow.js`、前綴剛好是 skill 名的檔會不會被誤刪；內容不同時「備份後覆蓋」那一支（T5 的清單沒有加 workflow 檔）。

需要外部查證（我沒查）
- Workflow 執行環境裡有沒有全域的 `log()`。它只在「有效審查者不足 3 個」那一支用到，這一支從來沒跑到過（互動那發最後有效 3 個）。如果沒有，那一支會丟 ReferenceError 而不是回【結論】，結果一樣算沒跑成，只是訊息不對。可以查 workflow-authoring 的文件，或跑一發讓 4 個審查者都不引檔來看。
- `agent()` 失敗時是回 null 還是 throw。throw 的話整個 `parallel` 會失敗，重派那一支跑不到。

Not reported
- 讀檔檢查 agent 回 null 時，每個審查者都被判沒過，重派 prompt 會把「讀檔檢查沒回這個代號的結果」講成審查者自己的錯。只多派了 agent，結論照樣會是「無法判定」，所以不報。
- reviewers 裡有重複的 code 時，`out[code]` 會互相蓋掉。主對話照規則編代號，不會發生。
- `--check` 看不出部署的 workflow 檔和 repo 不同。這是既有檢查沒涵蓋的一格，不是這段的錯。
- skills/plan-review/CLAUDE.md 的 args 不合法清單，少了「缺 code 或 direction」。只是說明文字不全，不影響行為。
- 安裝輸出裡，最後一個 skill 和 workflow 那一行都用 `└──`。只是排版。
- 材料第 ④ 節列的驗證沒有重跑。

## 處置

- Important 1（讀檔檢查看不到「只引審查包不算」）：採納，已修（`review.workflow.js` 的讀檔檢查 prompt 帶審查包路徑與那條規則）
- Important 2（裁決者讀不到三個條件）：採納，已修（裁決者 prompt 另讀【審查者範本】「三個都符合才是重大」那一條；SKILL.md、`skills/plan-review/CLAUDE.md` 的錨點說明同步）
- Important 3（部署目標清單沒寫 workflows/）：採納，已修（兩份 README、`DD_PIPELINE_ARCHITECTURE.md`）
- 外部查證兩項：查了，不成立。workflow-authoring 參考寫明 `log(message)` 是腳本全域、`agent()` 死於 API 錯誤回 null、`parallel()` 的 thunk 丟錯時解析成 null
