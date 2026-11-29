# S1 審查者 c

## 派工

Workflow run `wf_1c222703-0df`，`agentType: 'code-reviewer'`，方向 `a-opus`，實際 model：claude-opus-5-5（同上）。共用 prompt 與各方向原文（腳本原樣）：

```js
const BASE = `你是 claude-dd repo（/Volumes/T7/home/project/my_project/claude-dd）的步驟 4 審查者。
範圍：git diff ec18db8 HEAD（HEAD 8fb8247）。整段 diff 與已確認的驗證放在 ${args.diff}，用 Read 的 offset/limit 每次 300 行讀到最後一行。被改到的檔讀 diff 檔裡那一份；沒被改到的檔照常讀 repo。
diff 檔列的驗證已確認，不要重跑（claude -p 實驗很貴，不要跑）。
這段的目的（事實，不是結論）：GlucoHub 互動 session 三次在步驟 4 用 Agent 而非 Workflow，理由寫「沒有使用者對 Workflow 的明確同意」。這次把 dd-loop 退路的「照 Workflow 工具規則判斷不該呼叫」拿掉，改由全域模板 §7.4 寫一句使用者同意，並要求走退路時告訴使用者。前一段審查曾駁回「在 dd-loop 寫使用者已同意」，理由是 skill 會部署到別人機器、替別人表示同意（docs/reviews/2026-11-29-step4-workflow/S1-judge.md 的 A1）。
審之前先用 Read 讀 ~/.claude/skills/dd-loop/lessons.md 整份，照對應的那一條判。
職責：找漏洞，每條附證據（檔案路徑＋引文或指令輸出），沒證據不算。只用手上的資料判斷，需要外部查證的列出來交回。
報告格式：分級 Critical / Important / Smells，每條附失敗情境；最後列 Not reported（看了但不報的）與 What I ran。
你的方向：`
const DIRS = [
  { label: 'a-opus', model: 'opus', dir: '宣稱與證據：新寫法真的解決了 GlucoHub 那種情況嗎？量測紀錄（docs/measurements/2026-11-29-step4-workflow.md 新增節）的每個宣稱撐得住嗎（原始 jsonl 路徑在 diff 檔，可以讀、用 python3 解析，不要重跑 claude）？模板那句同意是否仍是在替別的安裝者表示同意？退路條件清單有沒有漏或互相矛盾（例如那句在但模型仍判斷不該呼叫時怎麼辦）？' },
  { label: 'b', dir: '文字一致性：模板 §7.4、dd-loop SKILL.md、兩份 README、CHANGELOG 對退路條件與同意的講法是否一致；repo 裡還有沒有講舊退路（「判斷不該呼叫」「not called」之類）而沒改的地方（git grep 掃判準，不只掃措辭）；SKILL.md 同一段（null 補派那幾行）有沒有因這次改動自相矛盾。' },
  { label: 'c', dir: '部署與相容：CI（.github/workflows/ci.yml）哪些檢查會碰到這次改的檔、會不會紅；已安裝舊版全域 CLAUDE.md、只更新 skill 的使用者（--commands-only、互動合併時拒絕模板）會發生什麼，文件有沒有說；「走退路要告訴使用者」在 Workflow 回傳 null 補派時是否也適用、有沒有寫清楚。' },
]
```

## 發現

Critical 0 / Important 4 / Smells 0 — git diff ec18db8 HEAD（8fb8247）：CHANGELOG、README 兩份、docs/measurements/2026-11-29-step4-workflow.md、skills/dd-loop/SKILL.md、templates/global/CLAUDE.md

結論：新寫法只在一種情況下讓 Workflow 被呼叫：`claude -p`、專案層、跑 1 發。GlucoHub 那種互動 session 走使用者層，這個情況沒有證據。模板那句同意，還是在替用 `--force` 的安裝者表示同意。

[Important] templates/global/CLAUDE.md:622 寫「這份檔是使用者自己裝的,這句就是…同意;不同意就刪掉這句」，但安裝腳本的路徑撐不起這個前提。這是前一輪 A1「替別的使用者表示同意」換到另一個檔重來一次。
  Failure: 使用者照這句刪掉同意，下次照 README 跑例行更新 `--force`，句子被裝回去，Workflow 又被呼叫。首次裝用 `--force` 的人從頭到尾沒看過這句。不帶 `--force` 的互動比對只印 `diff | head -30`，而這句在第 622 行，看不到。
  Evidence: install-dd-pipeline.sh:1481-1483（不存在 + `--force` 直接 `cp`）、1503-1508（內容不同 + `--force`：備份後 `cp`，不問）、1515 `diff "$target" "$source" | head -30`。S1-judge.md A1 的改法是「要不要呼叫，交給模型照 Workflow 工具自己的規則判斷」，這次 diff 把它推翻了，但沒有回應 A1 的理由。

[Important] skills/dd-loop/SKILL.md:72 的退路清單少了一種情況：同意句在，模型照 Workflow 工具的規則仍判斷不該呼叫。前一輪 A2 補上的「不該呼叫」被刪掉，沒有東西接手。
  Failure: Workflow 工具的規則要的若是「這一輪使用者親口要求」，那檔案裡的長期同意不算數。這時模型不呼叫也不在任何一條退路裡，第 73 行要它講「是哪一種情況」也沒有一種對得上。結果是硬套「沒有那句」謊報原因，或者卡住。
  Evidence: base1.jsonl 裡 `-judge.md` 的原文「使用者這輪沒有親口要求多 agent 編排，照 Workflow 工具自己的使用規則不呼叫」，顯示模型會做這種判斷。S1-judge.md:20-21 是 A2 的原文。

[Important] CHANGELOG.md:23、SKILL.md:70、模板 :622 都把「這句就是 Workflow 工具要的『使用者明確同意』」寫成事實，但證據只有 1 發，而且不是 GlucoHub 的管道。
  Failure: 量測節第 67 行自己寫「還沒驗證：使用者層…；互動 session…」，GlucoHub 正是互動 session 加使用者層。另外，新 dd-loop 配上沒有同意句的模板（安裝時選預設 `k` 的人就是這個狀態），也就是「走退路並告知」那條分支，0 發。新、舊兩臂的 SKILL.md 和 CLAUDE.md 同時不同，表格拆不開兩個改動各自的效果；只有新臂的自述可以參考：S1-judge 寫「用 Workflow 的依據是全域 CLAUDE.md §7.4 的同意句」，而那句其實放在專案層。
  Evidence: `diff -q` 顯示 old 與 ec18db8 一致、new 與 HEAD 一致。new.jsonl 的 Write 原文同上。

[Important] docs/measurements/2026-11-29-step4-workflow.md:51-67 新增節的證據在 repo 裡查不到，跟前一輪 A5 被採納的是同一類缺口。
  Failure: 原始 jsonl 只在 scratchpad（重開機就沒了），fixture 在被 gitignore 的 `.claude/wf-probe/`（.gitignore:2 `.claude/`），執行腳本與 prompt 都沒有存。表裡的費用、引文、`Base directory` 之後沒人能核對。
  Evidence: `git check-ignore -v .claude/wf-probe` → `.gitignore:2:.claude/`。量測節沒有寫任何檔案路徑。

（表格數字本身核對過：費用 1.377／1.980／1.513、Workflow／Agent 次數、denials 0、modelUsage 只有 opus 與 sonnet、兩條引文、`Base directory` 指向各自 cwd，全部與 jsonl 相符。）

Not reported：
- old、new 兩臂的 cwd 在 claude-dd 目錄樹裡，可能載入了祖先層的 CLAUDE.md；重現臂在 scratchpad。我用 `grep -c 'DD Pipeline'` 得到 0，但 stream-json 不帶 CLAUDE.md 內容，這個 0 不能拿來排除。
- 量測文件第 3 行「兩次都在同一個互動 session…不是 claude -p」跟後面幾節衝突，這是既有問題。
- 第 49 行「還沒驗證：沒有 §7.4 那句時…」的「那句」現在有兩種讀法。
- 需要外部查證：①Workflow 工具描述的原文：「明確同意」是否接受記憶檔裡的長期同意。②GlucoHub S119–S121 的 `-judge.md` 原文（範圍外，沒讀）。

What I ran：
- Read review-diff.md（105 行，讀完）、~/.claude/skills/dd-loop/lessons.md → 照「識別符 git grep」那條核引用
- python3 解析 base1/old/new.jsonl（scratchpad/an.py）→ 結果如上
- grep 'Base directory' / 'DD Pipeline' / 引文 → 路徑相符、0、引文存在
- `diff -q` wf-probe/{old,new} 對 ec18db8 與 HEAD 的 SKILL.md、CLAUDE.md → old＝ec18db8，new＝HEAD；~/.claude 部署版＝ec18db8
- `git check-ignore -v .claude/wf-probe` → .gitignore:2
- sed install-dd-pipeline.sh 1468-1530 → 情境 1、3、4 的寫法如上
- Read S1-judge.md 1-60（A1、A2、A5）、量測文件 1-50
- `git grep` 同意句、`先用 Workflow`、`照 Workflow 工具自己`、`Workflow -- skills templates` → 只剩 SKILL.md:69-80 與模板 :621-622
- `sed -n 1,25p CHANGELOG.md | grep '^## '` → 改的條目在 `## 未發布` 底下（第 19 行）
- `grep -rn … --include=*.md`（zsh 沒加引號）→ `no matches found` 出錯，改用 git grep 重查

## 處置

--force 同意前提：需使用者決定（S1-judge.md）。同意句在仍判斷不能呼叫：採納，加成第三種退路，告知時要引規則原文。因果過度宣稱：採納（同 S1-b）。證據查不到：採納，量測紀錄補 fixture 腳本、prompt、指令與判定。
