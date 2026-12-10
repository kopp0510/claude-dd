# S1 查證（主對話）

## 派工

- 審查者 3 個，都用 Workflow 派、agentType `code-reviewer`：
  - S1-a：opus。看測試與驗收的斷言，這是 diff 裡最需要推理的部分。
  - S1-b：sonnet。看安裝腳本與 ci.yml。
  - S1-c：sonnet。看文件與規則內容的宣稱。
- 分三個方向，對應 diff 的三類改動：腳本／CI、驗收、文件。
- 3 份報告都回來了，沒有補派。
- 範圍：`git diff 16d6423 HEAD`，HEAD = 53b0346。步驟 3 的 code-simplifier 沒有改動。
- 重疊項：沒有兩個審查者報同一件事。各自的獨有項列在下面。

## 發現

讀檔檢查：每份報告抽一處引用，自己讀過。
- S1-a 引 `check.sh` 的 rule-legacy 分支只比 items、totalCount、`json({ data`、`/api/v1`：對得上。
- S1-b 引 `create_rules` 的 `backup_before_overwrite "rules"`：對得上。
- S1-c 引根目錄 CLAUDE.md「新增 Rule 步驟」第 2 點的清單：對得上。

採納：

1. S1-a-1｜Important｜「規則在 context」只看最後一行，模型自己去讀 `~/.claude/rules/` 也會過。
   查證：run.sh 第 1 版刪掉原始 stream-json，result.json 只留 `denied_tools`，查不出有沒有讀過那個目錄。屬實。
2. S1-a-2｜Important｜rule-legacy 沒檢查錯誤格式。
   查證：設計文件 S1-5 寫了舊專案「錯誤是 `{ message }`」，但 check.sh 第 1 版的 l1–l3 沒有比錯誤格式。屬實。
3. S1-a-3｜Important｜沒檢查每臂的發數，臂缺了也可能判過。
   查證：第 1 版只迴圈 `out/*.result.json`。屬實。
4. S1-a-4｜Important｜對照臂那一行印成「規則在context✅（應該不在）」，容易讀反。
   查證：`mark $((1-loaded))` 在沒貼出標題時印 ✅。屬實。照它標的級別採納。
5. S1-c-1｜Important｜「新增 Rule 步驟」第 2 點的同批清單比這次實際改的少，而漏掉的幾處 CI 都不驗。
   漏掉的是：README 的「是什麼」與警告、授權清單、`show_help()`。
   查證：這次 diff 改了 `README.md`、`README.zh-TW.md` 的第 7 行、「最要緊的幾條」、授權表，也改了安裝腳本 `show_help()` 的規則行；第 2 點都沒列。屬實。

另外沒列在審查報告、我自己對照時發現的：rule-new 的 n4 不過。
原因是 n4 只認字面上的 `status(404)`，但那兩發改用自己寫的 `sendError(res, 404, …)`，而且產出的檔裡沒有 `403`。這是斷言太窄。

駁回：無。

需使用者決定：無。

需要外部查證：
- S1-b 提出兩項：負面測試，以及 uninstall 會不會留下使用者自己的規則。兩項都已在 diff 檔第 ④ 節。
  - 負面測試：「rules/ 多放 extra.md」與「LICENSE.txt 暫加三行」各跑一次，都紅、還原後回綠。
  - uninstall：測試 `uninstall --yes` 那組斷言了 `rules/mine.md` 留著。
- S1-c 提出 7 項，處理如下：
  - 第 1、2 項：拿 scratchpad 下載的上游 SKILL.md 對過，各節都在。
    - 對到的節：Resource Design、Method Semantics、Status Code Reference、Common Mistakes、Response Format 底下三節、Response Envelope Variants、Pagination、Filtering、Sorting、Authorization Patterns、Versioning Strategy、API Design Checklist。
    - Authorization Patterns 第 316–317 行：不存在回 404、`order.userId !== req.user.id` 回 403。
    - Versioning Strategy 第 2、4、5 點的內容與 LICENSE.txt 的說法一致。
  - 第 3 項：`gh api` 查到 main 是 4adeee6、SKILL.md 最後變動於 c70874f（S1-1 寫 LICENSE.txt 時查的）。
  - 第 4 項：LICENSE 全文就是 `curl` 從上游 `LICENSE` 直接接上去的。
  - 第 5 項：規則檔是繁中重寫，沒有整句複製。範例時間字串 `2025-01-15T10:30:00Z` 與 `price[gte]`、`sort=-created_at` 這類寫法跟上游相同，那是格式範例，不是句子。
  - 第 6 項：官方 memory.md 的原句是 subagent 用 WebFetch 讀來的，沒有逐字核對原始檔。設計文件與探針紀錄都只寫「官方文件轉述」。
  - 第 7 項：B1 的細節只有探針紀錄自述，原始 jsonl 沒進 repo（照 `docs/measurements/CLAUDE.md` 的去識別規則）。

## 處置

- S1-a-1 到 S1-a-4，以及 n4：check.sh 改成第 2 版，在重跑之前寫死。
  - run.sh 多記工具呼叫（名稱與路徑，已去識別）。
  - 「規則在 context」另要求沒有工具碰過 `.claude/rules`；沒有工具紀錄就判不過。
  - 加 l4：錯誤是 `{ message }`，而且沒有 `error` 物件。
  - 每臂要剛好 2 發。
  - 對照臂改印「規則不在context」。
  - n4 改成「有 404、沒有 403」。
- 改完把第 1 版的 `out/` 移開，三臂重跑。
  - 對照臂跑之前，先把已部署的那份暫時移開；跑完用安裝腳本部署回去，跟 repo 那份 `cmp` 相同。
  - 結果：`check.sh` exit 0。
  - 變異驗證：
    - 工具紀錄加一筆讀 `<home>/.claude/rules/api-design.md` → 那一發變成「規則在context❌」、exit 1。
    - 產出加一行 `{ error: { code } }` → l4❌。
    - 拿掉 `rule-new-r2` → 印「要 2 發，out/ 裡有 1 發」。
  - 細節寫在 `docs/measurements/2026-12-10-api-rule/CLAUDE.md`。
- S1-c-1：根目錄 CLAUDE.md「新增 Rule 步驟」第 2 點補上漏掉的項目，標明 CI 都不驗。
  - 補的項目：`show_help()`、兩份 README 的「是什麼」與規則那條警告、兩份 README 與架構文件的授權清單。
- CHANGELOG 的驗收那句改成第 2 版的結果。

## 重疊與獨有項

- 重疊：無。三份沒有報同一件事（分方向派，重疊本來就少）。
- S1-a 獨有：S1-a-1 到 S1-a-4，全部是驗收判準證明不了它宣稱的事。只有派了 opus、重點放在「斷言證明了什麼」的那一份抓到。
- S1-b 獨有：無發現。它另外實跑了 ci.yml 的 case 樣式，4 個路徑都判對。
- S1-c 獨有：S1-c-1（同批清單漏列）。
- 三份都沒抓到 n4 太窄，是我自己對照 `check.out` 時發現的。S1-a 讀過 n4 的說明，把它當成「文件已照實寫」。
