# S1-b（sonnet-consistency，claude-sonnet-5-5）

## 派工

Workflow run `wf_6e8f99ae-9eb`，腳本全文（scratchpad 路徑以 `<scratchpad>` 代替）：

```js
export const meta = {
  name: 'step4-review-s1',
  description: '步驟 4：平行派 3 個 code-reviewer 審 dd-loop 步驟 4 改用 Workflow 的這段 diff',
  phases: [{ title: 'Review' }],
}
const DIFF = '<scratchpad>/s1-diff.md'
const base = (focus) => `你是 code-reviewer，審 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）一段文件改動：dd-loop skill 的步驟 4 改成用 Workflow 工具派審查者、Agent 工具留作退路。
材料：${DIFF}（2190 行）。用 Read 的 offset/limit 每次 300 行讀到最後一行（Read 一次讀太多會靜靜截斷、不報錯）。被改到的檔一律讀這份裡的版本；沒被改到的檔照常到 repo 讀。
第 ④ 節列的驗證已確認，不要重跑。審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判（這段 diff 動到識別符與設定鍵）。
職責：找漏洞，每條附證據（路徑:行 + 原文，或指令與輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
重點方向：${focus}
報告照你的 agent 定義格式交回（含 Not reported、What I ran）。`
const FOCI = [
  { label: 'opus-claims', model: 'opus', focus: '新文字裡每一個宣稱有沒有證據撐著：實測 run 能不能證明它寫的事、「使用者決定」與 Workflow 工具同意規則的關係、null 處理規則照做時會不會做錯（例如補派的 model、字母、少於 3 份）。' },
  { label: 'sonnet-consistency', focus: '新文字和同一份 SKILL.md 其他段落、全域模板 templates/global/CLAUDE.md（§3.9 步驟 4、§7.2 code-reviewer 列、§7.4）、commands/dd-init.md 蓋章區塊、scripts/check-claude-md.sh 提示有沒有互相矛盾；條件有沒有在改寫時掉了。' },
  { label: 'sonnet-docs', focus: '兩份 README 與 CHANGELOG 的新句：中英是否同義、跟 SKILL.md 是否一致、根目錄 CLAUDE.md 規定要同批同步的地方（手動同步清單、CHANGELOG 規則、dd-loop-rev 跳號規則）有沒有漏。' },
]
return await parallel(FOCI.map(f => () => agent(base(f.focus), { label: f.label, phase: 'Review', agentType: 'code-reviewer', ...(f.model ? { model: f.model } : {}) })))
```

## 發現

Critical 0 / Important 1 / Smells 0 — dd-loop 步驟 4 改 Workflow 派審查者（git diff ab96376 HEAD），看了 s1-diff.md 前 300 行（diff 與 SKILL.md 全文）；300 行之後是 README 等整檔內容，改為對 repo 做 grep 核對，沒逐段讀完。

[Important] templates/global/CLAUDE.md:603 與 :621 仍規定步驟 4 用 Agent 工具派 code-reviewer，與新的 SKILL.md 第 71 行（原文「這一條指示你呼叫 **Workflow 工具**平行派審查者」）互相矛盾
  Failure: 主對話走全域 §7.4 到 §7.2 那列，照字面用 Agent 工具派審查者；SKILL.md 說 Workflow 優先、Agent 只是退路，退路變成預設路徑，CHANGELOG 的 Workflow 決定被全域模板蓋掉，兩份文件也沒有說誰優先。
  Evidence: templates/global/CLAUDE.md:603 `| review / 審查 + (PR / code / 變更 / commit) | code-reviewer(agent,用 Agent 工具派) |`；:621 `§3.9 迴圈裡的步驟 3、4:§7.2 的 code-simplifier / code-reviewer 兩列照樣適用`。
  備註: 全域 §3.9 步驟 4（:251，「主對話平行派 code-reviewer 最少 3 個」）沒指定工具，不矛盾。CHANGELOG 寫「全域模板…寫法沒變」，只在 §3.9 那一處成立。

Smells: 無。

需要外部查證（沒做）:
- Workflow 工具的 `agent(prompt, {agentType: 'code-reviewer'})` 簽名，以及 `parallel()`、`model: 'opus'` 選項是否存在；SKILL.md 只引了 run `wf_0dc6f294-43a` 當證據。
- agentType 要寫 `code-reviewer` 還是 plugin 命名空間的 `code-reviewer:code-reviewer`；專案 CLAUDE.md「新增 Agent 步驟」第 4 點要求先試 `<name>:<name>`，新文字沒提。
- Workflow 派出的 code-reviewer 讀不讀得到 lessons.md、Read 工具是否可用。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md → 讀完整份
- Read s1-diff.md offset 1 limit 300 → 讀到 diff 與 SKILL.md 全文、README.md 開頭
- git grep -nE '同一則訊息|Workflow|平行派|最少 3|subagent_type|parallel' -- templates commands scripts skills/dd-loop agents DD_PIPELINE_ARCHITECTURE.md tests → 只有 SKILL.md 有 Workflow 字樣；全域模板 :251、dd-init.md:146、check-claude-md.sh:245 都沒指定工具，與新文字不矛盾
- git grep -nE 'code-reviewer.*(Agent|agent)|用 Agent 工具' -- templates README* DD_PIPELINE_ARCHITECTURE.md commands skills/*/SKILL.md → 命中 templates/global/CLAUDE.md:603、:607，沒有其他檔指定
- sed templates/global/CLAUDE.md 247-252、grep 7.4 → 確認 §3.9 步驟 4 與 §7.4 的原文

Not reported: scripts/dd-init-upgrade.sh:46-47 是舊 rev 的列表（歷史清單），不算矛盾；README.md、README.zh-TW.md 的新句子與 SKILL.md 一致，只是英文版括號連續兩個，讀起來有點擠，不算缺陷。

## 處置

已處置，見 S1-judge.md：B1 採納（同 A3）；agentType 命名空間一項駁回。
