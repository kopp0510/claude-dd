# S1-c（sonnet-docs，claude-sonnet-5-5）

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

Critical 0 / Important 1 / Smells 0 — 審 git diff ab96376 HEAD（CHANGELOG、兩份 README、skills/dd-loop/SKILL.md 步驟 4 派工那條）

[Important] /Volumes/T7/home/project/my_project/claude-dd/install-dd-pipeline.sh:533,536 版本警告仍寫 Workflow 是 opt-in、「pipeline 預設流程不受影響」，與這次改動矛盾
  Failure: Claude Code < 2.1.154 的機器跑安裝時被告知「Workflow 等 opt-in 功能不可用（pipeline 預設流程不受影響）」；但 SKILL.md:69 現在規定步驟 4 第一選擇是 Workflow。實際上只會走退路，不是不受影響，警告文字不符事實。
  Evidence: 原文「⚠ 版本 < ${min_native}：原生 Workflow/Worktree 等 opt-in 功能不可用（pipeline 預設流程不受影響）」；diff 的檔案清單沒動這支腳本。README.md:297 與 DD_PIPELINE_ARCHITECTURE.md 對這條警告的描述是否也要跟著改，我沒逐段讀，請核。

查過、沒問題（讀原文為據）：
- README 中英兩句同義：英文 "through the Workflow tool (falling back to the Agent tool in a single message when Workflow is unavailable)"，中文「用 Workflow 工具直接平行派…（沒有 Workflow 時退回用 Agent 工具在同一則訊息裡派）」。兩者都與 SKILL.md:69-71 的「Workflow、退路 Agent 同一則訊息」一致。兩邊都在括號後又接一個括號，是文字小瑕疵，不算缺陷。
- 不跳 dd-loop-rev 成立：`templates/global/CLAUDE.md:251` 與 `commands/dd-init.md:146` 只寫「主對話平行派 code-reviewer 最少 3 個」，沒提派的工具，仍然正確。`scripts/dd-init-upgrade.sh:46-47` 是舊 rev 的升級清單行，不用動。
- CHANGELOG 寫進 `## 未發布` 的 `### Changed`，沒動已發布區塊。
- `git grep` 查「平行派／直接派」，DD_PIPELINE_ARCHITECTURE.md 與 UPGRADING.md 沒有步驟 4 派工工具的敘述，沒有要同批改的漏處。

需外部查證（我沒做）：
- Workflow 工具的腳本介面是否真有 `parallel()`、`agent(prompt, {agentType, model})`、`schema` 選項，以及回傳陣列裡的 `null` 語意（SKILL.md:70,72,76）。這是對 Claude Code 工具本身的宣稱，只有 repo 內的 run `wf_0dc6f294-43a` 當依據。
- `journal.jsonl` 在完成通知列是否真的有全文（SKILL.md:78）。
- 「Workflow 不指定 model 時跑 sonnet」：CHANGELOG 與 SKILL.md:72 都引 2026-11-29 的 `wf_0dc6f294-43a`，repo 內沒有對應的量測檔可核。

What I ran
- Read ~/.claude/skills/dd-loop/lessons.md → 讀完整份
- Read s1-diff.md 第 1–300 行 → 含完整 diff、SKILL.md 整檔、README 前段；第 301–2190 行是其他整檔內容，沒有逐段讀
- `git grep -nE '同一則訊息|single message|in parallel from|Workflow'`（排除 docs/reviews、docs/measurements、CHANGELOG）→ 找到 install-dd-pipeline.sh:533/536（上面那條 Important）、dd-init-upgrade.sh:46-47（舊 rev 清單行）、根 CLAUDE.md:311（只講 Agent 路徑的錯開開跑，退路仍適用，Workflow 路徑沒涵蓋，不算缺陷）
- `git grep -nE '平行派|直接派|parallel'`（DD_PIPELINE_ARCHITECTURE.md、UPGRADING.md、templates、commands、dd-loop SKILL.md、README.md）→ 上列四處，沒有衝突
- `sed -n 528,538p install-dd-pipeline.sh` → 確認警告原文
- `git status --short` → 乾淨

Not reported：沒在 repo 讀 README 英文其餘段落與 ARCHITECTURE.md 的「安裝腳本」一節對版本警告的描述（見 Important 備註）。

## 處置

已處置，見 S1-judge.md：C1 駁回。
