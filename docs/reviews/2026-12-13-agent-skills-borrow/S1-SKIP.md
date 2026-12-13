# S1 步驟 4 跳過申報

範圍：`git diff 400c41a HEAD`，只有 `docs/measurements/CLAUDE.md`「測 skill 會不會自己叫」一節與設計文件的進度表。

理由：這一段沒有程式碼，改的是一節量測做法的文字。照 `skills/dd-loop/SKILL.md`「這一段沒有人工寫的程式碼就不要派 agent」改成自己逐條核對。

## 逐條核對（引別處的每一句）

- 「agent-skills 的 `evals/README.md` 量到同一句 7 發叫 5 發」：`grep -n 'of 7' evals/README.md`（commit `57d90c8`）命中「the review skill fired in 5 of 7 runs on the phrasing the case uses」。
- 「有每情境 n=2 的觸發實測，那份自己寫了不是觸發率」：`grep -n '觸發率' docs/measurements/2026-10-30-dd-loop-trigger/README.md` 命中「每種情境 n=2，不是觸發率」。
- 「一次完整檢查約 US$2.4–9.6」：同一節原有的「每次約 US$0.4–1.6」乘 6 發。
- `--model sonnet` 的寫法：同一份檔「量 agent 指令本體」一節已有 `--model opus`，別名寫法一致。
- 舊句：`grep -c '正反各一個' docs/measurements/CLAUDE.md` 回 0。
- 根目錄 CLAUDE.md「新增 Skill 步驟」第 5 點只指到這一節、沒有抄發數：`grep -n '正反\|各一' CLAUDE.md` 只命中講 dd-init 的「兩檔各一處」。
- 同一節講 dmi skill 的「再配一發…對照」「反向那發也要對照」是鑑別對照，不是發數規則，沒改。

## 沒做的

- 沒有實跑新寫法的 6 發（要花錢；S1 只改做法的文字）。
