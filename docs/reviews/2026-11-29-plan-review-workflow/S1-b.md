# S1-b（審查者 B，sonnet（agent 定義））

## 派工

Workflow 腳本（逐字；共用 prompt 加上這個審查者的偏重那一句，`label: B`）：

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

Critical 0 / Important 3 / Smells 1 — S1 plan-review 改走 Workflow（git diff 4ec0743..HEAD 加步驟 3 的未 commit 改動，只看文字宣稱與程式碼是否一致）

[Important] CLAUDE.md:83、install-dd-pipeline.sh:808-810、CHANGELOG.md 新增條目、skills/plan-review/CLAUDE.md、skills/plan-review/SKILL.md 第 2 步：多處寫「scriptPath 不收工作目錄以外的檔」，量測紀錄自己反駁了它。
  Failure: 日後維護者照這句斷定「放在 cwd 外一律叫不到」，但實測是互動 session 收下 scratchpad 的副本，只有 `claude -p` 拒絕。
  Evidence: 設計文件 S1-7 實測段與 docs/measurements/2026-11-29-plan-review-workflow.md:408 都寫「同一個互動 session 裡複製到 scratchpad 的副本收得下…差在哪沒查」。SKILL.md 那一句已限定 `claude -p`，其餘幾處沒限定。改成「`claude -p` 與部署路徑被拒」，或寫成「條件沒查清」。

[Important] skills/plan-review/SKILL.md 第 2 步第二段「（2026-11-30 實測：沒裝那句的 session 照樣呼叫了）」：這個實測結論超出紀錄。
  Failure: 讀的人以為「同意句不在就不呼叫」已驗證，實際上那一臂列在「沒驗證」。
  Evidence: measurements:420 寫「要驗這一種得換一個沒有那句的 HOME，沒做」。第一發的磁碟 ~/.claude/CLAUDE.md 其實有那句；第二發用 Bash grep 讀磁碟檔（不是「載入的」全域 CLAUDE.md）。新加的「先確認那句在你載入的全域 CLAUDE.md」沒有任何一發驗過。
  另外 SKILL 此處引的是「沒裝那句」，而紀錄只能撐到「該 session 沒載入那句」。

[Important] README.md:66、README.md:88、README.zh-TW.md 對應段、DD_PIPELINE_ARCHITECTURE.md:11、:54、:67：部署清單與解除安裝範圍沒補上 `~/.claude/workflows/`。
  Failure: 文字仍寫部署點只有「skills / agents / commands / scripts / output-styles / 全域 CLAUDE.md」，`--uninstall` 只移除「skills, agents, commands, scripts and output styles」，但實際會多部署並多刪 `~/.claude/workflows/plan-review.review.workflow.js`（install-dd-pipeline.sh:1403、1446-1448）。「Same-name files are replaced」那條也沒列 workflow。
  Evidence: `git grep -n workflows` 在這幾份檔裡只命中 README.md:62、README.zh-TW.md:63 的「不編號步驟」句與 ci.yml 章節標題。根目錄 CLAUDE.md 規定「部署陣列、安裝腳本輸出」異動要巡這些區塊，兩份 README 與 ARCHITECTURE 都不在 CI 檢查內。

[Smell, 判斷] 可能的 Mysterious Name／重複指示（skills/plan-review/review.workflow.js:15-22 的 reviewerPrompt，對照 SKILL.md:1206、:1210）：prompt 叫審查者「只讀【審查者範本】那一段、檔裡其他段落不是給你的」，同時又叫它去找另一段「材料在這個檔：」開頭的段落。
  Failure: 嚴格照字面的審查者會讀不到審查包。
  Evidence: `grep -c '材料在這個檔：' SKILL.md` 得 2（1206 本段、1210 引文）。wfC、wfD 兩發實測有跑通，所以只列 Smell。

Not reported:
- 腳本邏輯（重派、補派、newCode、`無法判定` 分支、args 驗證）：逐行讀過，沒找到會出錯的輸入。步驟 3 把 `log_` 改名為 `dispatchLog` 且移到 newCode 使用之前，行為不變。
- SKILL.md 與 CLAUDE.md 引用的錨點字串（【審查者範本】、「（審查者範本到此結束）」、「就是沒過。」等）在 HEAD 的 SKILL.md 都找得到；有 2 個命中的是句中提及，不影響「開頭」定位。
- 安裝腳本 `install_skill_workflows`：沒有 `.workflow.js` 時 glob 字面值被 `[ -f ] || continue` 擋掉，`cmp -s` 在 `elif` 條件內、`rm -f` 無命中回 0，set -e 下都安全；bash 3.2 沒有不相容語法。
- design-brainstorm 的「一律走退路」：它啟動即進 plan mode，成立。「互動式 plan mode 沒測」已在 S1-1 與「沒驗證」誠實寫明。
- 2026-10-23 設計文件寫「2026-11-29 起」，CHANGELOG 寫 2026-11-30：日期落差小，不報。
- `--check` 不比對已部署的 workflow 與 repo 是否相同：功能缺口不是文字錯，不報。
- 安裝輸出的 `└──` 樹狀符號在 skills 清單之後再出現一次：外觀問題，不報。
- 需外部查證（沒做）：「腳本裡不能用 Date.now()／Math.random()／檔案系統」出自 Workflow 工具，材料裡沒有來源，建議對 workflow-authoring 文件核一次。

What I ran:
- Read ~/.claude/skills/dd-loop/lessons.md（整份）與審查材料 1–1512 行（每次 300 行）→ 已讀完
- grep -c 七個錨點字串於 skills/plan-review/SKILL.md → 見上（皆 ≥1）
- git grep -n '使用者同意步驟 4' -- . ':!docs' → 七處（CLAUDE.md、README×2、install-dd-pipeline.sh:1498、dd-loop SKILL:70、plan-review SKILL:49、templates:622）全是新句；CHANGELOG.md:29 在已發布的 1.6.19 區塊（本次 diff 沒動）
- git grep 裁決者／adjudicator 於 README、ARCHITECTURE、task-planner、design-brainstorm、templates、commands → 只有 README 與 dd-init 歷史說明，沒有漏改的舊流程描述
- git grep -n workflows 於 README、ARCHITECTURE、UPGRADING、install-dd-pipeline.sh → 如上
- sed 包 async 後 node --check review.workflow.js → syntax-ok
- sed -n 10,25p skills/design-brainstorm/SKILL.md、sed -n 65,85p README.md、git diff HEAD --stat → 已讀
- 沒重跑驗證 ④ 的四支測試、shellcheck 與 claude -p 實測。

## 處置

- Important 1（scriptPath 宣稱過寬）：採納，已修（根目錄 CLAUDE.md、安裝腳本註解、CHANGELOG、`skills/plan-review/CLAUDE.md` 改成「叫 skills 底下那份會被拒」並寫明互動與 `claude -p` 不同）
- Important 2（「沒裝那句照樣呼叫」超出紀錄）：採納，已修（SKILL.md 改寫成實際的條件，並寫明加了確認句之後沒驗過）
- Important 3：同 a 的 Important 3，已修
- Smell（審查者 prompt 叫它只讀範本、又叫它讀「材料在這個檔：」那段）：駁回，prompt 第 54 行明寫要讀那一段，wfC、wfD、wfE 都讀到審查包並引了專案檔
