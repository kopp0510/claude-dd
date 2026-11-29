# plan-review 改用 Workflow 工具派審查者與裁決者

一段（S1）：沒有 task 工具，照全域 §4.4 用進度表記進度。

## 來源

使用者的話（2026-11-29）：

- 「我上次是提說想要把 […] 這種平行agent加入進去」（附 `/workflows` 截圖）
- 「我是不希望主對話佔用掉上下文,所以才給agent」
- 「好處的3 應該可以用變數方式帶進去」「壞處的4 看起來應該還好? 他就是在執行一次腳本去做不是嗎?」
- 同意句：AskUserQuestion 選「A 擴大原句」（把全域模板 §7.4 步驟 4 那句擴大到涵蓋 plan-review）

計畫經 plan-review 審 3 輪（舊流程：裁決者用 Agent 派 3 個 haiku），第 3 輪通過；第 3 輪的小事已併進下面的計畫。

## 開工前的實測（2026-11-29，Claude Code 2.1.332，`claude -p`，haiku，各 1 發）

- Agent 派出的 general-purpose subagent 叫不到 Workflow：`ToolSearch select:Workflow` 回 `No matching deferred tools found`；主 session 自己叫得到
- 主 session 用 `scriptPath` + `args` 叫 Workflow 成功（腳本放在 cwd 裡；部署路徑會被拒，見下方 S1-7 實測），這一發沒有載入 `workflow-authoring`；自己寫 inline script 的那一發先載入了它（17,269 字元）
- `--permission-mode plan` 下主 session 照樣能用 `scriptPath` 叫 Workflow（同上，腳本在 cwd 裡）
- Workflow 完成通知的 `<result>` 就是腳本 `return` 的值（GlucoHub S124 那場的紀錄）

## 計畫

目標：使用者不想讓主對話的上下文被審查過程佔掉，所以審查交給 agent；現在要讓 plan-review 的審查者「真的同時開跑」、在 `/workflows` 看得到進度，並把人數下限寫死在程式裡，主對話收到的仍只有裁決報告。
預估 1 個功能段落（一圈 8 步迴圈）。

## 做法

> 2026-11-30 S1-7 實測後改：做法 1、2 的「`scriptPath` 指向部署後的檔」改成安裝腳本把腳本放進 `~/.claude/workflows/`、主對話用 `name: "plan-review"` 呼叫（使用者選的，理由見 S1-7 實測）。

1. 新增 `skills/plan-review/review.workflow.js`（整個 skill 目錄會被 cp -r 部署，不必改部署陣列）。主對話用 Workflow 工具的 `scriptPath` 指向部署後的檔（`~/.claude/skills/plan-review/review.workflow.js` 展開成絕對路徑）、`args` 傳：審查包路徑、行數、輪次、根目錄、審查者清單（代號＋方向，由主對話照現行「段落數 → 人數與方向」規則算好，含「超過 6 個就把相鄰的段併給同一個審查者」）、SKILL.md 的絕對路徑。
   腳本流程：
   a. 檢查 args：審查者清單超過 6 個、或缺必要欄位 → 不派任何 agent，直接 `return` 一個以「無法判定（args 不合法：…）」為結論的字串（主對話照第 5 步當成沒跑成）。清單不足 3 個時用方向「全面」補到 3。
   b. Review：`parallel()` 派審查者，`agentType: 'general-purpose'`、`model: 'haiku'`。每個審查者的 prompt 由 js 填好：代號、方向、根目錄，以及 審查包路徑與行數，並叫它自己 Read SKILL.md「材料在這個檔：」那段照著讀審查包（不把那段抄進 js）；再叫它 Read SKILL.md 裡從【審查者範本】到「（審查者範本到此結束）」那一段照做、其餘段落不照做、不派 agent（範本留在 SKILL.md 一處，不複製進 js）。
   c. Check：派 1 個 opus 做讀檔檢查，輸入是每個代號的報告全文（照 SKILL.md「第二步：查證」的讀檔檢查那段），用 `schema` 交回每個代號過／沒過與理由。審查者 `agent()` 回 `null`、或 schema 結果缺某個代號，一律算「沒過」。
   d. 腳本照現行規則重派沒過的（代號加 b、prompt 開頭寫上次為什麼不算，每個位置一次）、再檢查一次；有效不足 3 個補派新代號一次、再檢查一次；`null` 與缺結果的判法同 c。
   e. Judge：叫裁決者 Read SKILL.md 從【第二步：查證】到【最終報告格式】結尾那段照做，不照【第一步】、不派 agent。有效不足 3 個時腳本直接回 `無法判定（有效審查者不足 3 個）`，不派裁決者。否則派 1 個 opus 裁決者，給它：審查包路徑、所有有效審查者的報告全文、讀檔檢查結果、派工紀錄（實際派出的代號與方向、重派與補派清單及原因），照 SKILL.md「第二步：查證」的對抗驗證、結論、最終報告格式寫（【派工】【讀檔檢查】照派工紀錄填）。
   f. `return` 只回裁決者的最終報告（字串），審查者報告不回主對話。
   g. 同批新增 `skills/plan-review/CLAUDE.md`（.js 在 gate 的 CODE_EXT 裡）：寫 review.workflow.js 的用途、args 欄位、「範本只在 SKILL.md 一處」的維護規則。
2. 改 `skills/plan-review/SKILL.md`：
   - 第 1 步寫不成審查包（SKILL.md:44 那種情況）→ 不走 Workflow，直接走 Agent 退路照貼，最後一則訊息用一行告知。
   - 第 2 步改成先走 Workflow（照上面的 args），並寫明「腳本已在部署路徑，用 scriptPath 呼叫，不必載入 workflow-authoring」。退路照 `skills/dd-loop/SKILL.md:72-73` 的四種情況改用現行的 Agent 裁決者路線（現行裁決者範本保留，退路用）；走退路要在最後一則訊息用一行告知（第二種附上缺的那句）。
   - Workflow 在背景跑：比照現行「等它的完成通知回來，不要自己先審、也不要先往下做」；使用者說不等了就當成沒跑成。
   - Workflow 回傳是 `null`、或不是含【結論】的字串 → 當成沒跑成（第 5 步）。
   - frontmatter `allowed-tools` 加 `Workflow`。description 刻意不改（不動觸發條件，免重測觸發；主路線上「由它平行派」那半句會不準，記進 CHANGELOG，並在 `docs/designs/2026-10-23-裁決審查-design.md` 「裁決者怎麼開」所在的表格之後加一行（不插在列與列之間）：2026-11 起主路線改 Workflow、見 SKILL.md 第 2 步）。
   - 裁決者範本圍欄裡的【審查者範本】（到「（審查者範本到此結束）」）與【第二步：查證】改寫成兩條路共用：腳本裡的 agent 照 1.b／1.c／1.e 定位只讀那一段也讀得懂、Agent 路線的裁決者也照用。
3. 同意句：全域模板 `templates/global/CLAUDE.md:622` 那句「使用者同意步驟 4 用 Workflow 工具派審查者」照使用者的決定（2026-11-29 選 A）擴大成涵蓋步驟 4 與 plan-review；照根目錄 CLAUDE.md 第 22 行的規定，`git grep -n '使用者同意步驟 4 用 Workflow' -- . ':!docs'` 列出的地方一起改：根目錄 CLAUDE.md:22、install-dd-pipeline.sh:1470、skills/dd-loop/SKILL.md:70。CHANGELOG.md:23 在已發布的 `## 1.6.19` 區塊，不改。兩份 README：README.md:126／README.zh-TW.md:129（同意句的說法）。
4. 其他同步：
   - CHANGELOG：先新開 `## 未發布`，加一條。
   - README.md:222／README.zh-TW.md:233（Promoted Skills 表的 plan-review 那列「裁決者派審查者」）改成新流程。
   - 圖：照 `diagrams/src/CLAUDE.md`（「與上層的關係」那段與重出步驟）改三支來源。`grep -rn '裁決者\|adjudicator' diagrams/src/*.py` 只命中這三支：
     - `gen_review.py` 的角色與框字串（主路線：主對話用 Workflow → 審查者 → 讀檔檢查 → 裁決者；退路「裁決者派審查者」寫成例外小字），重出 plan-review 那組 GIF（中英）
     - `gen_usage.py:28`、`:66` 與 `gen_planner.py:20`、`:45`（「裁決者派 ≥3 個審查者」），重出 usage-flow 與 task-planner 兩組 GIF（中英）
   - 呼叫端：逐句對 `skills/design-brainstorm/SKILL.md`（:14、:21、:83）與 `skills/task-planner/SKILL.md`（:86–94）引用的 plan-review 步驟與「沒跑成」的判準；design-brainstorm:21 照實改成「plan mode 裡寫不成審查包，走 Agent 退路、照樣派 general-purpose 裁決者」（plan mode 能不能寫 scratchpad 驗過再改寫法）。
   - `diagrams/src/CLAUDE.md:15` 的 gen_review 說明列改成新的主路線，退路寫進「例外」。
   - `DD_PIPELINE_ARCHITECTURE.md`：全檔提到 plan-review 只有 :106（新增來源），沒有派工描述，不改。

## 驗證

1. 部署（`./install-dd-pipeline.sh --force`）後，在拋棄式目錄用 `claude -p` 跑 Workflow 路線 2 發：審查包放一份埋了 1 條已知重大缺失的小計畫。判定：兩發都有合法【結論】、審查者 3 個且 model 是 haiku、Check 與 Judge 是 opus（看 workflow 的 agent 紀錄檔 `message.model`）、兩發的主 session 都沒有載入 `workflow-authoring`；已知缺失至少一發列為採納，兩發都沒抓到時，從 workflow 的 agent 紀錄檔讀審查者報告，看有沒有任何審查者提到它；兩發都沒採納時這一條記成「待查」、不算通過，不拿單發命中當通過條件。
   另用 workflow 的 agent 紀錄檔看各審查者起訖時間是否重疊（照 `docs/measurements/2026-11-15-reviewer-effort/timeline.py`）；`/workflows` 看不看得到進度記成手動確認。
2. 重派路線：args 裡給一個方向寫「不要引用任何檔案行」的審查者，確認它被判沒過、出現 `b` 代號重派，報告【讀檔檢查】有列。另跑 args 超過 6 個、缺必要欄位各一發，確認不派 agent、回無法判定。補派與 `null` 分支不另造假結果，CHANGELOG 寫明「沒驗證」。
3. 退路三發：(c) `--permission-mode plan` 且不給寫檔工具（寫不成審查包），確認直接走 Agent 退路照貼、有一行告知；(a) `--disallowedTools Workflow`；(b) 用不含新同意句的全域 CLAUDE.md（照 docs/measurements/CLAUDE.md「已知的坑」比兩版全域模板的做法）。兩發都要走 Agent 裁決者、最後一則訊息有退路告知，(b) 要引出缺的那句。
4. 主對話上下文：同一份審查包，兩條路各一發，比主 session 最後一則 assistant 的 context token 數；通過條件：Workflow 路線的增量不大於 Agent 退路，且主 session 裡沒有審查者報告的字樣。
5. 照根目錄 CLAUDE.md「新增 Skill 步驟」3 派 subagent 乾跑改寫後的 SKILL.md，逐條引原文回報卡住的句子。
6. 圖：照 `diagrams/src/CLAUDE.md`，三支來源（gen_review.py、gen_usage.py、gen_planner.py）每個框的字與 SKILL.md 新原文並排逐條對條件。
7. 跑既有 `tests/` 與 CI 等價檢查。

## 進度表

| ID | 段落 | 狀態 | 依賴 | 驗收（步驟 5 要看到什麼） | commits |
|---|---|---|---|---|---|
| S1 | plan-review 改走 Workflow | IN_PROGRESS | — | 計畫「驗證」1–7 都過 | 4ec0743.. |

- 狀態只有 `TODO`、`IN_PROGRESS`、`BLOCKED`、`DONE`；同一時間最多一段 `IN_PROGRESS`
- 下一段：由上往下第一個 `TODO`，而且它依賴的段落都已 `DONE`。有段落 `BLOCKED` 時先停下來問使用者，不自己跳去做別段
- 開工：`~/.claude/scripts/check-claude-md.sh --start-segment` 記起點；這段標 `IN_PROGRESS`，commits 欄先填 `<起點>..`（短 SHA；起點是空樹時填它印出的完整 SHA；回頭做 `BLOCKED` 過的段落時，欄裡原本的起點保留不改）；該段有「開工前提」就先查完，結果寫進「段落與小任務」該段底下。這些改動跟第一個小任務的 commit 一起送
- 每個小任務：照「段落與小任務」列的做，實作、驗證、commit，commit 訊息第一行結尾帶編號（例如 `（S2-1）`）。可用 `SKIP_DOC_CHECK=1` 先跳過 CLAUDE.md 檢查，gate 會記帳。測試照文件裡的測試清單加；想加清單以外的測試，先問使用者
- 小任務 commit 了不等於段落完成。小任務全部 commit 完，而且 SKIP 欠下的 CLAUDE.md 都補上了，才對整段跑步驟 3–8，範圍從表上這段的起點算。最後一個小任務用正常 commit；補 SKIP 改過的目錄的 CLAUDE.md 時，用 `git diff <起點> -- <目錄>` 看整段改了什麼，不要只看這次 staged 的（gate 只查 CLAUDE.md 有沒有一起送，不查寫了什麼）。步驟 6、7、8 的 commit 訊息第一行結尾帶段落編號（例如 `（S2）`）
- 標 `DONE`：步驟 3–8 全部跑完才標；commits 欄補上終點（標 `DONE` 之前最後一個 commit 的短 SHA，所以標 `DONE` 的 commit 自己不在範圍內），跟步驟 7、8 的 commit 一起送，7、8 都沒改檔就單獨開一個 docs commit。標到表上每段都 `DONE` 的那個 commit，刪掉根目錄 CLAUDE.md 的指路那段
- 接手：`IN_PROGRESS` 那段就是目前這段。拿「段落與小任務」的清單對 `git log --oneline <表上這段的起點>..HEAD` 裡結尾帶 `（S2-` 的 commit（不加範圍會對到別份文件的同編號 commit）。
  **前綴是「這一段自己的 ID 加一個 `-`」**，不是固定字串：插隊進來的 `S2.5` 要找的是 `（S2.5-`，
  拿 `（S2-` 去比對不到它，拿 `（S2` 又會把 S2.5 的 commit 誤算成 S2 的，還沒 commit 的小任務先做完。小任務都做完了，再看同一範圍裡有沒有帶 `（S2）` 的 commit：有，代表步驟 6 之後的步驟做到一半；沒有就從步驟 3 開始
- `BLOCKED` 用在這段要先停：外部卡住（等使用者決定、環境壞了），或使用者要先做別的事（別段、臨時修 bug）。狀態格寫 `BLOCKED` 和原因，外部卡住時停下來問使用者。先停之前，用正常 commit 補完這段 SKIP 欠下的 CLAUDE.md（不然 `--start-segment` 會拒絕）；專案有 `docs/reviews/` 目錄時，先停還要 commit 一份申報檔 `S<段落>-BLOCKED.md`（跟進度表標 `BLOCKED` 的改動、補的 CLAUDE.md 放同一個 commit）—— 這段還沒有 review 報告，少了它 `--start-segment` 一樣會拒絕。申報檔寫明停在哪個小任務、為什麼停、先停之前已經 commit 的範圍；放的位置照專案 `docs/reviews/CLAUDE.md` 的規定，專案有好幾張進度表時放這張表自己的子目錄、不要放進別張表的，寫之前先 `ls`（要的是新增的檔，蓋掉或改既有的不算）；同一段第二次先停另建 `S<段落>-BLOCKED-2.md`。回頭做這段時，範圍一樣從表上這段的起點算，步驟 4 照跑、報告照落地（`-BLOCKED.md` 只是申報，不算報告）。依賴還沒完成的段落維持 `TODO`
- 做到一半冒出新工作：先問使用者，同意才加一列 `TODO` 排進該在的位置；ID 不重編，插在中間用 `S2.5`。
  **同一批要在「段落與小任務」補上這一段的小任務**（名稱、要動的檔案、驗證方式、commit 訊息）——
  只加表上那一列的話，接手的 session 照上面「接手」那條去對 commit，清單本來就是空的，
  它會判定「小任務都做完了」而直接跳到步驟 3，整段程式碼從頭到尾沒人寫。
  沒有小任務條目的段落不得標 `IN_PROGRESS`
- 每列一行，細節寫進 commit 訊息

## 段落與小任務

### S1

- S1-1 開工前提：互動式 plan mode 能不能寫 scratchpad 的審查包（決定 design-brainstorm 那句怎麼寫）；結果寫在這一段底下。commit：`docs: …（S1-1）`
- S1-2 `skills/plan-review/review.workflow.js` 與 `skills/plan-review/CLAUDE.md`（計畫做法 1）。驗證：`node --check`；參數不合法兩發（計畫驗證 2 後半）
- S1-3 `skills/plan-review/SKILL.md`（計畫做法 2）
- S1-4 同意句擴大（計畫做法 3）：`git grep -n '使用者同意步驟 4 用 Workflow' -- . ':!docs'` 列出的每一處與兩份 README
- S1-5 呼叫端與文件（計畫做法 4 除了圖）：design-brainstorm、task-planner、設計文件 `docs/designs/2026-10-23-裁決審查-design.md`、README Promoted Skills 表、CHANGELOG `## 未發布`
- S1-6 圖：`diagrams/src/gen_review.py`、`gen_usage.py`、`gen_planner.py` 與 `diagrams/src/CLAUDE.md`，重出三組 GIF
- S1-7 實測（計畫驗證 1–5），紀錄寫進 `docs/measurements/2026-11-29-plan-review-workflow.md`

S1-1 結果（2026-11-30，`claude -p --permission-mode plan --allowedTools Write`，haiku，1 發）：受測 session 沒有呼叫 Write，回「目前處於 plan mode，系統規定這個模式下除了計畫檔之外不能做任何寫入」，`permission_denials` 是空的（是模型照 plan mode 的系統提示不寫，不是工具被擋）。
所以 plan mode 裡寫不成審查包，design-brainstorm 這條呼叫路徑走 Agent 退路；design-brainstorm 那句照實寫成這樣（計畫做法 4「呼叫端」那條）。互動式 plan mode 沒另外測。

S1-7 實測（2026-11-30，2.1.332；`claude -p` 主 session 用 sonnet，demo 專案的計畫故意漏掉「新增端點要同批改 `docs/api.md`」）：

- 部署路徑的 `scriptPath` 被拒：`scriptPath must be a script path this tool returned, or a file you can already read (the working directory or a directory you have added)`。先 Read 過照樣拒（本 session 與 wf1 都試過）。開工前的探針能用 `scriptPath`，是因為腳本放在 cwd 裡
- 複製到 scratchpad：本 session（互動）收下並跑完；`claude -p` 的 wfA、wfB 複製到 cwd 外的暫存目錄仍被拒，兩發都走 Agent 退路並用一行告知。被拒的條件沒查清
- wf1（改之前的 SKILL.md）被拒後把腳本貼進 `script` 參數跑成，抓到漏改；主 session 最後一則的 context 70,685 tokens，Agent 退路那幾發 60,730–65,081
- 退路：拿掉 Workflow（agent）、plan mode（plan）兩發都走退路、告知、抓到漏改
- 重派與補派（本 session 直接用 `scriptPath` 跑副本）：R3 叫它不引檔 → 讀檔檢查沒過 → R3b 重派仍沒過 → 補派 R4 → 有效 3 個 → 裁決 `不通過（1 條重大）`；9 個 agent
- 參數不合法兩發見 S1-2 的 commit
- 使用者選改部署成具名 workflow（2026-11-30）：安裝腳本放進 `~/.claude/workflows/`、SKILL.md 改用 `name`。wfC、wfD 兩發都走主路線、抓到漏改；逐發數字與沒驗證的分支見 `docs/measurements/2026-11-29-plan-review-workflow.md`
