# S1 查證（2026-12-13）

## 派工

- 範圍：`git diff ea9464a 52a666b`（S1-1 到 S1-3）。步驟 3 的 code-simplifier 同時跑，交回「沒改」，`git status` 乾淨。
- 主對話用 Workflow 工具平行派 3 個 `code-reviewer`：A 指定 opus（測試與它要測的程式、斷言證明了什麼），B（gate 新程式碼的繞過與誤擋）、C（文件宣稱對不對得上程式碼）用 agent 定義的 sonnet。實際跑的 model 照各 agent 的 `meta.json`：A `opus`、B 與 C `claude-sonnet-5-5`。
- 派 3 個的理由：diff 分成測試、gate 程式、文件三塊，各一個；沒有再加。三份都完整交回，沒有重派。字母照回來的順序：`S1-a.md` 是 B、`S1-b.md` 是 A、`S1-c.md` 是 C。

## 發現

重疊項：
- 根目錄 stub 被寫進內容，專案靜靜退回 CLAUDE.md：A、C 各自在拋棄式 repo 跑出來。
- stub 被刪掉或換成 symlink、這次沒改程式碼時不擋：A、B 各自跑出來。

獨有項：
- A：`said "@AGENTS.md"` 釘不住修法文字；h6 沒斷言 stub 那一半。
- B：帶 BOM 的 stub 各家 awk 可能判得不一樣。
- C：README 的宣稱比程式碼寬；`SKIP_DOC_CHECK=1` 的 commit 寫壞 stub 不記帳；dd-loop 幾句與 gate 不一致（S3 範圍）；README 把載入條件寫成無條件。

沒有 Critical。Important 共 5 條（去掉重疊）。

## 處置

- 採納並改程式的：根目錄退出模式（`left_mode`）、刪除與型別變更（`--diff-filter=ACMRTD`，連 AGENTS.md 一起看）、BOM（`LC_ALL=C`）、同一份只列一次（`add_stub_issue`，改迴圈時自己加的）。
- 採納並改測試的：`said` 改比修法文字、h6 加 `said "old/CLAUDE.md"`，新增 ⑱ 的九則（只刪 stub、換成 symlink、只有文件的新目錄、BOM、根目錄被寫進內容、根目錄被刪、取消轉換兩則、只列一次）。
- 採納成文件的：SKIP 不記帳（`scripts/CLAUDE.md`「擋不到的」、CHANGELOG）、兩份 README 的兩處措辭、`scripts/CLAUDE.md`「已知限制」。
- 駁回：B 的「`--docfile` 與 pre-commit 讀的來源不同」（設計 D1 的取捨）。
- 留給 S3：C 列的 dd-loop 與 dd-init 那幾句。
- 這些修改超出設計文件 D2 原本寫的兩項，已在設計文件加「D2 補充」，沒有再送 plan-review。
- 修正之後的驗證：新測試拿修之前的 gate（`git show 52a666b:scripts/check-claude-md.sh`）跑，紅在新增的那幾則（只刪 stub、換成 symlink、只有文件的新目錄、BOM、根目錄兩則）；變異對照整張重跑，結果在 `scripts/CLAUDE.md`「記憶檔名自動偵測與 AGENTS 模式」的表。
- 沒有測試釘住的：`head_root_is_stub` 的 mode 那行（拿掉它 0 紅，已寫進 `scripts/CLAUDE.md`）。
- 外部查證（A、C 列的 ubuntu）：ubuntu:24.04 容器（bash 5、awk 是 mawk）以 root 與一般帳號各跑一次 `bash tests/test-gate.sh`，都 exit 0、247 則全綠，其中 ⑱ 33 則。macOS `/bin/bash` 3.2 同樣 247 則全綠。
- 沒驗證的：真的 rebase／merge 衝突中 index 的讀法；`is_stub` 拿掉 `LC_ALL=C` 的變異只在 macOS 跑過。
