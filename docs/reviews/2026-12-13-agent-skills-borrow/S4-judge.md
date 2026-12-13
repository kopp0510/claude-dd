# S4 步驟 4 查證

## 派工

- 範圍：`git diff 548bcea HEAD`（那時 HEAD 是 `387b53b`）。
- 3 個 `code-reviewer`，用 Workflow 工具平行派：A 指定 opus（量測腳本的斷言證明了什麼），B、C 用 agent 定義的 sonnet。3 個都交回完整報告，沒有補派。
- 派 3 個（下限）：這段的人工程式碼只有安裝腳本幾行、測試幾行與兩支量測腳本，其餘是規則與文件，照重點分三塊剛好各一個。
- 步驟 3（code-simplifier）沒跑：安裝腳本與測試新增的行照抄相鄰寫法；量測腳本的判準是寫死的。

## 發現

- A：6 條 Important（量測判準 4 條、量測說明 1 條、授權紀錄 1 條）。
- B：0 條。
- C：4 條 Important（授權歸屬 1 條、規則內容 2 條、出處 1 條）。
- 重疊：沒有同一條被兩個審查者都報到。A 的授權那條（senior-devops）與 C 的 CHANGELOG 出處那條講的是同一段借用的兩個面向，一起改。
- 主對話逐條查證的方式：`sed -n` 印上游原行（deprecation-and-migration L180–186、L193；observability L29–34、L229）、`grep -n '422\|409'` 看對照臂的輸出、`git diff v1.6.22 HEAD -- templates/global/CLAUDE.md | grep -c '^@@'` 回 5。10 條都屬實。

## 處置

- 採納 10 條，全部改掉，逐條見 `S4-a.md`、`S4-c.md`。駁回 0 條。需使用者決定 0 條。
- `check.sh` 因此從第 1 版改成第 2 版。對照臂沒有重跑，理由寫在 `docs/measurements/2026-12-13-idempotency-rule/CLAUDE.md`「判準第 1 版與第 2 版」；第 2 版重判對照臂：`api-base` 兩發 i2❌ i4❌、`db-base` 兩發 m4❌。
- 改完重跑：`bash tests/test-install.sh` exit 0、77 個 ✅；`shellcheck -S warning` 兩支量測腳本 exit 0。
- 需要外部查證：PostgreSQL 的 `ADD`、`RENAME` 可以省略 `COLUMN`（審查者 A 標為通用知識，沒有另外查官方文件）。
- 審查之後才做的事不在這次審查範圍：有規則的臂 4 發、結果寫進量測目錄 CLAUDE.md。
