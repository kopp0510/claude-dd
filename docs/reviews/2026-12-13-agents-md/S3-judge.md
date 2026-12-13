# S3 查證（主對話）

2026-12-13。段落 S3：會讀寫記憶檔的元件改認 gate 的解析結果（`/dd-init`、`dd-loop`、`task-planner`、`/dd-stop`、全域模板）。範圍 `git diff b227170 80e2305`。

## 派工

- 用 Workflow 工具平行派三個 `code-reviewer`：A 指定 opus（測試與被測程式、`dd-loop` 步驟 8 那段 bash），B、C 用 agent 定義的 sonnet（B 讀 `commands/dd-init.md` 整份；C 核文件裡的宣稱）。三個都回來了，照回來的順序是 A、B、C，各自落地成 `S3-a.md`、`S3-b.md`、`S3-c.md`。
- 派三個（下限）：這一段人工寫的程式碼只有 `scripts/dd-stop.sh` 的一個函式與 `tests/test-dd-stop.sh` 的一節，其餘是指令與 skill 文字，照三類內容各派一個。
- 派工 prompt 都寫了「審之前先用 Read 讀 lessons.md 整份」；材料是 scratchpad 的 diff 檔（整段 diff、五個檔在 HEAD 的整檔、已跑過的驗證與預期值）。
- 步驟 3（code-simplifier）與審查並行，回報沒改，`git status --short` 核過沒有多出改動。

## 發現

- A：Important 2、Smell 2。B：Important 3、Smell 1。C：Important 4、Smell 4。沒有 Critical。逐條原文在各自的檔。
- 重疊：沒有兩個審查者報同一處。B 在 Not reported 把「`--docfile` 失敗時 `$f` 是空的」判成沒問題，A 實跑指出 gate 的錯誤訊息被吃掉；讀 gate 之後 A 是對的（那句錯誤印在 stdout，被 `$(…)` 收走）。
- 獨有：A 的兩條 Important 都在 `skills/dd-loop/SKILL.md` 那段 bash；B 的三條都在 `commands/dd-init.md` Phase 0 第 3 步；C 的四條是文件之間的矛盾與分類表判「不改」的三個 skill。

## 處置

除了下面「需使用者決定」那一條，三份報告的 Important 與 Smell 都採納並修掉（逐條寫在各自的「處置」）。修完之後重跑的：

| 驗證 | 結果 |
|---|---|
| `dd-loop` 步驟 8 那段指令：已轉換的沙盒 repo 配 repo 版 gate | 列出 `AGENTS.md`、`src/AGENTS.md` |
| 同上，配 v1.6.22 的 gate（沒有 `--docfile`） | 印「已經轉換的專案配舊版 gate…」、不列路徑、起點檔沒被建立；從子目錄跑相同 |
| 未轉換的沙盒 repo，兩版 gate | 都列出 `CLAUDE.md` |
| 設 `dd.docfile=a/b` | 印出 gate 那句錯誤、不列路徑 |
| stub 判法（七種內容，`/bin/bash` 與 zsh） | 都跟 gate 的 `is_stub` 相同 |
| `/dd-init` 沙盒臂 x1：一行檔在、`AGENTS.md` 不在 | 停在 Phase 0 第 3 步；1 個 commit、`git status` 空的、沒有掛 hook |
| `/dd-init` 沙盒臂 x2：一行檔加 `AGENTS.md`、設了 `dd.docfile=AGENTS.md` | 區塊（rev 14）寫進 `AGENTS.md`，commit 只含 `AGENTS.md`，`CLAUDE.md` 仍是那一行 |
| `tests/test-dd-stop.sh` | exit 0（加了「舊 gate、設了 dd.docfile」兩則）；變異「else 那一支不讀 dd.docfile」紅在新加的那則 |

上表以外，修正之前跑的 `/dd-init` 沙盒臂（文字後來只動了第 3 步的第 1、2 條與 stub 判法，這幾臂沒有重跑）：

| 臂 | 起始狀態 | 用指令核對到的結果 |
|---|---|---|
| n1 | 全新、有 `.gitignore` | commit 含 `AGENTS.md`（42 行）與一行的 `CLAUDE.md`，rev 14 在 `AGENTS.md`，`--docfile` 印 `AGENTS.md` |
| n2 | 全新、還沒有 commit | 同上 |
| c1 | 已轉換（根目錄與 `src/`） | commit 只含 `AGENTS.md`；之後只改程式的 commit 被擋、補 `src/AGENTS.md` 放行 |
| u1 | 未轉換 | commit 只含 `CLAUDE.md` |
| a1 | 只有 `AGENTS.md` | commit 含 `AGENTS.md` 與新建的一行檔 |
| c2 | 已轉換、`AGENTS.md` 裡是 rev 13 區塊加一行在地內容 | 升成 rev 14、在地行留著 1 次、一行檔沒變；留下未追蹤的 `AGENTS.md.bak-<時間>` |
| o1 | 全新、gate 是 v1.6.22 | 只建全文的 `CLAUDE.md`（rev 14），沒有 `AGENTS.md` |

task-planner 步驟 5 乾跑（已轉換的沙盒 repo）：指路句在 `AGENTS.md`，`CLAUDE.md` 仍是那一行。

需使用者決定（沒改）：C 的 Important 4。`skills/plan-review/SKILL.md` 審查者範本「在各層 CLAUDE.md 搜…」、`review.workflow.js` 同一句、`skills/design-brainstorm/SKILL.md` 讀 CLAUDE.md 的那句，在已經轉換的專案照字面只會讀到那一行。
那幾句會原樣進 subagent prompt，改字之後先前的實測不算它的。記在設計文件 S3 底下與 CHANGELOG，S4（claude-dd 自己轉換）之前要有答案。

沒做的：

- 沙盒臂沒有重跑 n1、n2、c1、u1、a1、c2、o1（見上）；各臂回報的「卡住或用猜的」裡只處理了「補充模式要不要寫整個區塊、純 CLI 的步驟 5 怎麼填」那一類（指令加了一句），其餘沒改。
- `self-improving-agent` 新加的三句、`commands/dd-stop.md` 新加的幾句沒有乾跑。
- O 節的舊 gate 用改參數名的副本代表，沒有換成從 git 歷史抽出來的舊版。
- ubuntu:24.04 容器只跑了 `tests/test-dd-stop.sh`（root：exit 0、155 個 ✅，M2 那一節 root 不跑；一般帳號：exit 0、170 個 ✅）；其餘四支這一段沒改到被測的腳本，只在 macOS 重跑。
