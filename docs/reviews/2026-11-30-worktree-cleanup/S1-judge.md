# S1 查證（主對話）

範圍：`d0655ac..ba2c35a`（全域模板 §5.2 加 worktree 清理規則、CHANGELOG 未發布、`docs/measurements/2026-11-30-worktree-cleanup.md`）。沒有進度表，段落用 S1。

## 派工

- Workflow 工具 `parallel()` 派 3 個 `code-reviewer`：1 個 opus（實測證明了什麼、和 §5.3／§4.2／`worktree-manager` 是否矛盾）、2 個 sonnet（同批同步點；每句事實宣稱）。diff 只有 3 份文件，3 個夠
- 實際 model（`agent-*.meta.json`）：S1-a sonnet-claims `claude-sonnet-5-5`、S1-b sonnet-sync `claude-sonnet-5-5`、S1-c `opus`。字母照回來的順序
- 步驟 3 沒跑：diff 沒有程式碼

## 發現

- 讀檔檢查：3 份都引了 `templates/global/CLAUDE.md` 的行並與檔對得上
- 採納（Important）：§4.2 衝突；subagent worktree 收成果前被清；實測判定分不出沒建 worktree
- 採納（Smell）：清理程序與 `worktree-manager` 重複
- 駁回：S1-a 的 `WORKTREE_INFO.md` 每次會問 —— 那是 skill 既有行為（`skills/worktree-manager/SKILL.md` 收尾第 1 步），另訂例外會跟 skill 衝突
- 需使用者決定：無

## 處置

- 除了上面駁回那一項，全部採納，改法寫在各份的「處置」。改完重新部署、照同一支腳本再跑 3 發（u1–u3），3／3 清掉、jsonl 各有 1 次 `git worktree add` 與 1 次 `git worktree remove`
- 外部查證：
  - S1-b 問的 denials 與費用，主對話用 scratchpad 的 jsonl 核過，與紀錄一致（u 臂另記在紀錄）
  - S1-c 問的 t3–t5 有沒有真的建 worktree：每臂 `git worktree add` 都是 1
  - 原生 `isolation: worktree` 有改動時會不會留下：Agent 工具與 Workflow 工具的說明都寫沒改動才自動刪；有改動的情況沒實跑，紀錄列在「沒驗證」

## 重疊與獨有項

- 重疊：§4.2「刪除檔案/目錄」要先問，與新規則衝突（S1-a、S1-c 獨立抓到）
- 獨有：subagent 成果被提早清（S1-a）；實測判定沒有鑑別「沒建 worktree」（S1-c，opus）；與 skill 重複（S1-c）
- S1-b 無發現
