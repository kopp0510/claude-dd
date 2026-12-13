#!/bin/bash

# check-claude-md.sh — git pre-commit gate（block 版）
# 規則：每個含程式碼的資料夾都要有記憶檔，且該資料夾改了程式碼時記憶檔需同批更新
# 記憶檔名：`git config dd.docfile GEMINI.md` 可設（.git/config，不進版控）；沒設時根目錄 CLAUDE.md 只有一行 @AGENTS.md 就是 AGENTS.md，否則 CLAUDE.md。
#   用途是只准放某個固定檔名的 repo（例如記憶檔一律叫 GEMINI.md）—— 檔名寫死就等於
#   那些 repo 完全用不到 gate。只接受單純檔名（[A-Za-z0-9._-]），不接受路徑
# 部署：claude-dd/scripts/ → ~/.claude/scripts/（source of truth 在 claude-dd repo）
# 掛載：由 /dd-init 寫入專案 .git/hooks/pre-commit 呼叫本腳本
# 逃生口：SKIP_DOC_CHECK=1 git commit（僅供迴圈步驟 2 的檢查點 commit；最終 commit 必須全過）
# 暫停：`git config --local dd.stopped true`（由 dd-stop.sh on 設、off 清；值不是 true 一律當成沒暫停）。
#   暫停中 pre-commit 放行並記帳（跟 SKIP 一樣不是豁免：恢復後 owed_dirs 照樣追），--start-segment 不記新起點、不查欠帳與 review 報告
# 段落起點：SKIP 不是豁免。起點記在 .git/dd-segment-base（worktree 各自一份），之後的正常
#   commit 會連「起點以來跳過檢查、到現在還沒補記憶檔」的目錄一起查
#   --start-segment  段落開始前記起點（還有欠帳時拒絕：起點往後移會把欠帳洗掉）
#   --docfile        印出這個專案的記憶檔名（dd.docfile → 根目錄 CLAUDE.md 是 stub 就是 AGENTS.md → CLAUDE.md）
#   --segment-base   印出起點，給迴圈步驟 3、4、8 算整段範圍（沒記過或已失效就失敗、stdout 不印東西；
#                    失效時 stderr 講下一步：有共同祖先就印出來，沒有就叫人用進度表的起點或問使用者）
# review 報告：專案有 docs/reviews/ 目錄時（= 採用了這個慣例），--start-segment 會要求
#   「上一段的 commit 範圍內有新增 docs/reviews/S*.md」。沒有那個目錄的專案完全不受影響。
#   目的不是讓說謊變不可能（報告內容真偽驗不出來），是把「靜默省略步驟 4」這個選項拿掉

top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "❌ check-claude-md.sh：不在 git repo 內"; exit 1; }
cd "$top" || exit 1

# 記憶檔名（預設 CLAUDE.md，見檔頭）。字元集限制同時擋掉路徑與 regex 特殊字元，
# 所以下面組 awk 樣式時只需要跳脫 `.`
# ⚠️ **刻意只讀 `--local`**（`.git/config`）：設成 global 的話，一次設定就會把這台機器上
# **所有** repo 的 gate 改認那個檔名，而個人 repo 的 CLAUDE.md 全部變成不算（2026-10-16 的
# review 實測過這個情境：只給 GIT_CONFIG_GLOBAL，gate 就去要 GEMINI.md）。一個 repo 一個決定
DOC_FILE=$(git config --local --get dd.docfile 2>/dev/null)

# stub = 去掉空白行之後只有一行 `@AGENTS.md` 的 CLAUDE.md（行首行尾的空白與 CR 不算）。stdin 讀內容，是 stub 回 0。
# 內容放 AGENTS.md、同目錄留一份 stub：Claude Code 靠 stub 的 import 載入 AGENTS.md，子目錄沒有 stub 時讀不到（docs/measurements/2026-12-13-agents-md-stub.md）
is_stub() {
    # LC_ALL=C：照位元組比。開頭帶 UTF-8 BOM 的檔在每一種 awk 上都判成不是 stub（不設的話各家 awk 判的不一樣）
    LC_ALL=C awk '{ sub(/\r$/, ""); gsub(/^[ \t]+|[ \t]+$/, "") }
         $0 == "" { next }
         { n++; if ($0 != "@AGENTS.md") bad = 1 }
         END { exit !(n == 1 && !bad) }'
}
# index 裡的 $1 是不是 stub：不在 index、是 symlink（mode 120000）或 submodule 都不算
index_is_stub() {
    local mode
    mode=$(git ls-files -s -- ":(literal)$1" 2>/dev/null | awk 'NR == 1 { print $1 }')
    case "$mode" in 100644|100755) ;; *) return 1 ;; esac
    git cat-file blob ":$1" 2>/dev/null | is_stub
}
# HEAD 那個 commit 裡的根目錄 CLAUDE.md 是不是 stub（還沒有 commit、不是一般檔都不算）
head_root_is_stub() {
    local mode
    mode=$(git ls-tree HEAD -- CLAUDE.md 2>/dev/null | awk 'NR == 1 { print $1 }')
    case "$mode" in 100644|100755) ;; *) return 1 ;; esac
    git cat-file blob HEAD:CLAUDE.md 2>/dev/null | is_stub
}
# 沒設 dd.docfile 時自動偵測（2026-12-13）：根目錄 CLAUDE.md 是 stub → 記憶檔名是 AGENTS.md（下面叫 AGENTS 模式），否則照舊是 CLAUDE.md。
# 看的是「根目錄 CLAUDE.md 是不是 stub」，不是「有沒有 AGENTS.md」：放一份 AGENTS.md 給別的工具、CLAUDE.md 是全文的專案不算。
# 讀哪一邊：不帶參數（pre-commit；dd-stop.sh off 列欠帳也是）只讀 index —— 要判的是這次 commit 的內容；帶參數的子指令只讀工作目錄。
# AGENTS_MODE=1 只在自動偵測出來時設：自己設 dd.docfile=AGENTS.md 的 repo 不查 stub（那是它原本的行為）
AGENTS_MODE=0
if [ -z "$DOC_FILE" ]; then
    DOC_FILE="CLAUDE.md"
    if [ $# -eq 0 ]; then
        index_is_stub CLAUDE.md && AGENTS_MODE=1
    elif [ -f CLAUDE.md ] && [ ! -L CLAUDE.md ] && is_stub < CLAUDE.md; then
        AGENTS_MODE=1
    fi
    [ "$AGENTS_MODE" = 1 ] && DOC_FILE="AGENTS.md"
fi
case "$DOC_FILE" in
    *[!A-Za-z0-9._-]*|.|..|-*)
        echo "❌ check-claude-md.sh：git config dd.docfile 必須是單純檔名、不以 - 開頭，目前是「${DOC_FILE}」"
        exit 1
        ;;
esac
# 記憶檔的 awk 樣式：`(^|/)<檔名>$`，給 owed_dirs 的 ENVIRON 用（同 CODE_RE 的做法）
export DOC_RE="(^|/)${DOC_FILE//./\\.}\$"

# 視為「程式碼」的副檔名（改動這些才要求文件同步；純文件/設定/資產不觸發）
CODE_EXT='js|jsx|ts|tsx|mjs|cjs|py|go|rs|java|kt|rb|php|sh|bash|c|h|cpp|hpp|cs|swift|sql|vue|svelte'
# 記憶檔名不可以是程式碼檔名（2026-11-15）：`dd.docfile=main.py` 時，改 a/main.py 的 commit 自己就算
# 「記憶檔同批 staged」，owed_dirs 也把它當成銷帳 —— 欠帳被洗掉、沒有記憶檔的改碼 commit 照過，`git status` 是乾淨的（設定只留在 .git/config）。
# 放在這裡而不是上面那段驗證裡，是因為要用 CODE_EXT。
# 只擋得到副檔名在 CODE_EXT 裡的值：Makefile、Dockerfile 這類沒副檔名的檔，以及清單沒列的副檔名照樣設得進來
if printf '%s\n' "$DOC_FILE" | grep -qE "\.($CODE_EXT)\$"; then
    echo "❌ check-claude-md.sh：git config dd.docfile 不可以是程式碼檔名（副檔名在 CODE_EXT 裡的都算），目前是「${DOC_FILE}」"
    exit 1
fi
# 任一路徑段命中即排除的目錄
EXCLUDE_DIRS='(^|/)(\.git|node_modules|dist|build|out|coverage|vendor|\.next|\.screenshots|__pycache__|\.venv|venv|tmp|test-data|migrations)(/|$)'
# 同一組規則給 awk 用：從環境變數讀，awk 才不會再處理一次反斜線
export CODE_RE="\\.($CODE_EXT)\$" EXCLUDE_RE="$EXCLUDE_DIRS"

# 暫停旗標（見檔頭）。⚠️ 跟 dd.docfile 一樣只讀 `--local`：設成 global 會一次關掉這台機器上所有 repo 的 gate
STOPPED=$(git config --local --get dd.stopped 2>/dev/null)

BASE_FILE=$(git rev-parse --git-path dd-segment-base)
case "$BASE_FILE" in /*) ;; *) BASE_FILE="$top/$BASE_FILE" ;; esac
EMPTY_TREE=$(git hash-object -t tree /dev/null)   # 還沒有任何 commit 時，起點記成空樹

# git 預設把非 ASCII 路徑加引號跳脫（"src/\344…"），副檔名就比對不到 — 列檔案一律關掉
gitq() {
    git -c core.quotePath=false "$@"
}

# stdin 的檔案清單 → 含程式碼的目錄（去重）
code_dirs_of() {
    grep -E "\.($CODE_EXT)\$" \
        | grep -Ev "$EXCLUDE_DIRS" \
        | while IFS= read -r f; do dirname "$f"; done \
        | sort -u
}

md_of() {
    if [ "$1" = "." ]; then echo "$DOC_FILE"; else echo "$1/$DOC_FILE"; fi
}

head_or_empty() {
    git rev-parse --verify -q HEAD || echo "$EMPTY_TREE"
}

# 讀起點到 $base；檔案不存在、或內容不是 commit / 空樹就失敗
read_base() {
    [ -f "$BASE_FILE" ] || return 1
    base=$(head -n 1 "$BASE_FILE")
    case "$(git cat-file -t "$base" 2>/dev/null)" in
        commit|tree) return 0 ;;
    esac
    return 1
}

# 這個目錄（不含子目錄）在 index 裡還有沒有程式碼檔：程式碼整個刪掉或搬走了，就沒東西要寫。
# 看 index 不看工作目錄 — 只在工作目錄刪掉、沒 staged 的話，這次 commit 裡其實還在
still_has_code() {
    gitq ls-files -- ":(literal)$1" | DIR="$1" awk '
        { p = $0; if (!sub(/\/[^\/]*$/, "", p)) p = "." }
        p == ENVIRON["DIR"] && $0 ~ ENVIRON["CODE_RE"] { found = 1; exit }
        END { exit !found }'
}

# 「記下的起點 → 這次實際要用的起點」—— `owed_dirs` 與 `reviews_missing` 共用。
# 輸入:**全域 `$base`**(記下的起點,由 `read_base` 設 —— 全檔都這樣用,不改成參數);
#       $1 = 警告句中間那一小段;$2 = head sha
# 輸出:stdout = 有效起點;exit 1 = 連共同祖先都沒有(**由呼叫端決定那時要怎麼辦**)。
# ⚠️ `$1` 不只是措辭:`--start-segment` 在「起點不是祖先」時**兩處都會印這句警告**,
#   沒有它使用者會看到兩行一模一樣的字,測試也分辨不出是哪一處印的
#   (tests/test-gate.sh ⑩ 的 `said "review 檢查改從共同祖先"` 就靠它)。
#
# ⚠️ **只抽「機制」不抽「政策」**(2026-10-07,S4)。三處解析起點的地方退化規則**刻意不同**:
#   ・`owed_dirs` / `reviews_missing` —— 退到共同祖先(**往寬退**,才不會把欠帳 / report 要求洗掉)
#   ・`--segment-base` —— **必須硬失敗**,它的輸出要餵 `git diff`,印空字串或錯的 base 正是地雷
#   所以 `--segment-base` **刻意不用這支**:硬套進來就得加一個關掉 fallback 的 mode 參數,
#   那只是把同一個決策搬進函式裡。
#   ⚠️ **這個預判的出處是「我與 S6 的 simplifier 在 S4 規劃時的判斷」,不是 S6 的 reviewer**
#   (2026-10-07 S4 的 review 查證:grep 過 `docs/reviews/S6-{a,b}.md`,**裡面沒有**任何
#   關於抽共用函式或 mode 參數的段落)。原本寫「S6 的 reviewer 預言過」—— 錯的歸屬,
#   而源頭在 lawdesk-ai 的設計文件 `2026-10-07-review-followups-design.md`,已一併更正。
#   ⚠️ S6 的 review **真的**抓到的是另一件事:**這兩處的退化規則已經漂移**
#   (一處退到共同祖先、另一處直接放行)—— 那一句有據(S6-a 的 A2 / S6-b 的 B2 逐字對得上),不要一起砍。
# ⚠️ 真正值得抽的是**會漂移的那幾行**:`merge-base --is-ancestor`、fork-point、以及那句警告 ——
#   S6 的 review 就是抓到這兩處**已經漂移**(一處退到共同祖先、另一處直接放行)。
#   「連共同祖先都沒有」的後續處置留在呼叫端,因為兩處的後果不同(一個只檢查 staged、一個跳過 review 檢查)。
resolve_fork_base() {
    local prefix=$1 head=$2 fork
    if git merge-base --is-ancestor "$base" "$head" 2>/dev/null; then
        echo "$base"
        return 0
    fi
    if fork=$(git merge-base "$base" "$head" 2>/dev/null); then
        echo "⚠️ 段落起點 $base 不在目前分支的歷史裡（換過分支或改寫過歷史？），${prefix}改從共同祖先 $fork 算起" >&2
        echo "$fork"
        return 0
    fi
    return 1
}

# 起點以來、到 HEAD 為止還沒補記憶檔（$DOC_FILE）的目錄。
# 沿著 commit 的祖先關係結算：改程式碼記帳，要由看得到那段程式碼的後代 commit 更新該目錄的
# 記憶檔才算補上，merge 時把各條線的欠帳合起來。所以起點再舊也不會變寬鬆，
# 平行分支上看不到那段程式碼的記憶檔更新也抵不掉
owed_dirs() {
    local head range range_base
    head=$(git rev-parse --verify -q HEAD) || return 0
    if [ "$base" = "$EMPTY_TREE" ]; then
        range=$head
    elif range_base=$(resolve_fork_base "" "$head"); then
        range="$range_base..$head"
    else
        echo "⚠️ 段落起點 $base 不在目前分支的歷史裡，也找不到共同祖先，這次只檢查 staged" >&2
        echo "   段落開始前重記起點：$0 --start-segment" >&2
        return 0
    fi
    # 第一份輸入：每個 commit（\001 開頭那行）新增/修改/改名的檔案；merge 用 -c，只列它自己改的
    # 第二份輸入：同一段 commit 由舊到新（父一定排在子前面），後面接著它的父 commit
    HEAD_SHA="$head" awk '
        function dir(p) { if (!sub(/\/[^\/]*$/, "", p)) p = "."; return p }
        FILENAME == ARGV[1] {
            if (substr($0, 1, 1) == "\001") c = substr($0, 2)
            else if ($0 != "") files[c] = files[c] "\n" $0
            next
        }
        {
            split("", cur)
            for (i = 2; i <= NF; i++) {
                n = split(owed[$i], a, "\n")
                for (j = 1; j <= n; j++) if (a[j] != "") cur[a[j]] = 1
            }
            n = split(files[$1], f, "\n")
            for (j = 1; j <= n; j++) if (f[j] ~ ENVIRON["CODE_RE"] && f[j] !~ ENVIRON["EXCLUDE_RE"]) cur[dir(f[j])] = 1
            for (j = 1; j <= n; j++) if (f[j] ~ ENVIRON["DOC_RE"]) delete cur[dir(f[j])]
            s = ""
            for (k in cur) s = s "\n" k
            owed[$1] = s
        }
        END {
            n = split(owed[ENVIRON["HEAD_SHA"]], a, "\n")
            for (j = 1; j <= n; j++) if (a[j] != "") print a[j]
        }
    ' <(gitq log --root -c --format='%x01%H' --name-only --diff-filter=ACMR "$range") \
      <(git rev-list --reverse --topo-order --parents "$range") \
        | sort | while IFS= read -r d; do
            still_has_code "$d" && echo "$d"
        done
}

# 上一段有沒有附 review 報告(8 步迴圈的步驟 4)。
# **只在專案採用了 docs/reviews/ 慣例時才管** —— 目錄存在 = opt-in,
# 沒有這個目錄的專案(含 gate 自己的測試用拋棄式 repo)完全不受影響。
# 回 0 = 缺報告(該擋),回非 0 = 不該擋。
reviews_missing() {
    local head_sha range_base
    [ -d docs/reviews ] || return 1
    read_base || return 1                                    # 沒記過起點 = 還沒有「上一段」
    [ "$base" = "$EMPTY_TREE" ] && return 1                  # 上一段從空樹開始，視為第一段
    head_sha=$(git rev-parse --verify -q HEAD) || return 1   # 還沒有任何 commit
    [ "$base" = "$head_sha" ] && return 1                    # 起點就是 HEAD = 上一段沒有 commit

    # ⚠️ **退化規則要跟 `owed_dirs` 一致**（2026-10-07 的 review 抓到）：
    #   第一版在「起點不是祖先」時直接 `return 1` 放行 —— 於是
    #   **記好起點 → `git commit --amend` 掉起點那個 commit → 整段零報告 → 照樣放行**，
    #   而且兩個訊號都看不出 review 檢查被跳過了。amend 未 push 的 commit 是日常操作。
    #   2026-10-07（S4）起兩處共用 `resolve_fork_base`，這個一致性由結構保證、不再靠兩份各寫一次。
    if ! range_base=$(resolve_fork_base "review 檢查" "$head_sha"); then
        # 連共同祖先都沒有：照 `owed_dirs` 的做法放行，但**要講出來** ——
        # 第一版在這裡靜默通過，等於多一條繞過路徑。
        echo "⚠️ 段落起點 $base 找不到共同祖先，**這次跳過 review 報告檢查**" >&2
        echo "   （上一段的 docs/reviews/S*.md 沒有被驗到；要重新開始追蹤：rm ${BASE_FILE}）" >&2
        return 1
    fi

    # ⚠️ **`--diff-filter=A` 不是 `ACMR`**（同一輪 review 抓到）：gate 自己的訊息與四份文件
    #   都寫「有沒有**新增**」，而 `ACMR` 之下**改一個字到既有報告就過關** ——
    #   上一段的 `S1-a.md` 修個錯字，這一段零報告也能開下一段。程式碼要跟文件一致。
    # ⚠️ **`S[0-9]` 不是 `S[^/]*`**：後者讓 `SUMMARY.md` / `SPEC.md` 這種也算報告。
    #   報告檔名形如 `S1-a.md` / `S7.5-b.md` / `S10-SKIP.md`，一律 S 後面接數字。
    gitq diff --name-only --diff-filter=A "$range_base" "$head_sha" -- docs/reviews \
        | grep -qE '(^|/)S[0-9][^/]*\.md$' && return 1
    return 0
}

case "$1" in
    --docfile)
        # 印出這個專案的記憶檔名（解析順序見上面 DOC_FILE 那段），給指令與 skill 文字取檔名用。
        # 呼叫端要先確認這支認得這個參數（grep -q -- --docfile <這支>）：舊版不認得的參數會落進下面的 pre-commit 路徑
        echo "$DOC_FILE"
        exit 0
        ;;
    --start-segment)
        # 暫停中不記新起點：暫停期間沒有人寫 review 報告，照下面的檢查，有 docs/reviews/ 的專案會被要求補報告；
        # 起點也不能動 —— 它是恢復後追討暫停期間欠帳的依據
        if [ "$STOPPED" = "true" ]; then
            echo "迴圈暫停中（dd.stopped）：沒有記新起點。這個工作只做步驟 1、2；恢復用 /dd-stop off"
            exit 0
        fi
        owed=""
        read_base && owed=$(owed_dirs)
        if [ -n "$owed" ]; then
            echo "❌ 還有 commit 跳過檢查、到現在還沒補的 ${DOC_FILE}，先補完再記新起點："
            printf '%s\n' "$owed" | while IFS= read -r d; do echo "  $(md_of "$d")"; done
            echo "（起點往後移會把這筆欠帳洗掉。確定要放棄追蹤：rm ${BASE_FILE}）"
            echo "  ⚠️ 那也會一併清掉「上一段要附 review 報告」的要求，而且 git 裡零痕跡" >&2
            exit 1
        fi
        if reviews_missing; then
            echo "❌ 上一段沒有附 review 報告（8 步迴圈的步驟 4），先補完再記新起點："
            echo "   範圍 ${base}..HEAD 裡沒有新增任何 docs/reviews/S*.md"
            echo ""
            echo "   三條路，選一條："
            echo "   1. 跑步驟 4（主對話直接派最少 3 個審查者，自己逐條查證），"
            echo "      每個審查者一份 docs/reviews/S<段落>-a.md、-b.md、-c.md…，加查證 S<段落>-judge.md，"
            echo "      各三節：派工 / 發現 / 處置"
            echo "   2. 這一段真的不需要（diff 全是資料／設定，或已被機械檢查完全覆蓋）："
            echo "      建 docs/reviews/S<段落>-SKIP.md 寫明理由，並在 commit 訊息加"
            echo "      SKIP-REVIEW: <段落> <理由> 這行 trailer"
            echo "      （緊接在 Co-Authored-By 那一行前面，中間不能空行，不然 git 不認它是 trailer）"
            echo "   3. 這一段還沒做完、要先停下來做別段（進度表標 BLOCKED）："
            echo "      建 docs/reviews/S<段落>-BLOCKED.md 寫明停在哪、為什麼停，commit 之後再重跑"
            echo "      （同一段第二次先停：另建 S<段落>-BLOCKED-2.md —— 這裡要的是新增的檔，改既有那份不算）"
            echo "      （它只是申報、不是審查報告：回頭做完這一段時步驟 4 照跑、報告照落地）"
            echo ""
            echo "   （不想採用這個慣例：刪掉 docs/reviews/ 目錄，本檢查就完全不啟用）"
            exit 1
        fi
        head_or_empty > "$BASE_FILE"
        echo "段落起點：$(cat "$BASE_FILE")"
        exit 0
        ;;
    --segment-base)
        # 失敗有四種（沒記過／不在歷史裡但有共同祖先／連共同祖先都沒有／內容不是 commit 也不是空樹），
        # 下一步不同，訊息分開講（2026-11-15）。原本只有一句「段落開始前先跑 --start-segment」：
        # 起點被 amend 掉時照做，起點移到現在的 HEAD，這一段已經 commit 的全部不在步驟 3、4、8 的範圍裡。
        # ⚠️ 四種都維持 exit 1、stdout 空：共同祖先只印在 stderr，印到 stdout 的話 `base=$(… --segment-base)`
        #    的呼叫端會把它當成起點拿去用（退化政策見上方 resolve_fork_base 的註解）。
#    不在這四種裡的：dd.docfile 不合法時整支在更前面就 exit 1，那句錯誤印在 stdout —— 呼叫端要看 exit code，不能只看輸出是不是空的
        if [ ! -f "$BASE_FILE" ]; then
            echo "❌ 沒有可用的段落起點（沒記過）：段落開始前先跑 $0 --start-segment" >&2
            exit 1
        fi
        # read_base 連 tree 都收（空樹是合法起點）；不是空樹的 tree 跟壞掉的內容同一類，不可以走到 merge-base 那幾支
        if read_base && [ "$base" = "$EMPTY_TREE" ]; then
            echo "$base"
            exit 0
        fi
        if read_base && [ "$(git cat-file -t "$base" 2>/dev/null)" = commit ]; then
            if git merge-base --is-ancestor "$base" HEAD 2>/dev/null; then
                echo "$base"
                exit 0
            fi
            if fork=$(git merge-base "$base" HEAD 2>/dev/null); then
                echo "❌ 沒有可用的段落起點：記下的起點 ${base} 不在目前分支的歷史裡（換過分支或改寫過歷史？）" >&2
                echo "   它與 HEAD 的共同祖先是 ${fork}：這一段的範圍可以從它算，目前分支上這一段的 commit 不會漏，只會多" >&2
                echo "   （多出來的是被改寫的那個 commit，或 rebase、換分支之後這條線上不屬於這一段的 commit）" >&2
                echo "   這一段還沒做完時不要重跑 --start-segment：起點會移到現在的 HEAD，已經 commit 的就不在範圍裡了" >&2
                exit 1
            fi
            echo "❌ 沒有可用的段落起點：記下的起點 ${base} 不在目前分支的歷史裡，也找不到共同祖先" >&2
        else
            echo "❌ 沒有可用的段落起點：起點檔 ${BASE_FILE} 的內容不是 commit、也不是空樹（那個物件可能已經被 git 清掉，或檔案被改過）" >&2
        fi
        echo "   範圍算不出來：改用進度表 commits 欄的起點；沒有進度表就問使用者這一段從哪個 commit 開始" >&2
        echo "   這一段還沒做完時不要重跑 --start-segment：起點會移到現在的 HEAD，已經 commit 的就不在範圍裡了" >&2
        exit 1
        ;;
esac

# 暫停中：放行並記帳。跟下面 SKIP 那一支只差一處 —— 起點檔在而內容讀不出來時**不覆寫**：
# SKIP 是偶爾一個 commit，暫停期間每個 commit 都走這裡，覆寫等於把起點推到暫停中途、前面的欠帳全部消失
if [ "$STOPPED" = "true" ]; then
    echo "${DOC_FILE} gate 暫停中（dd.stopped）；這次沒檢查，恢復後要補"
    if [ ! -f "$BASE_FILE" ]; then
        head_or_empty > "$BASE_FILE"
        echo "記下段落起點 $(cat "$BASE_FILE")，恢復後的正常 commit 會補查暫停期間改過的目錄"
    elif ! read_base; then
        echo "⚠️ 起點檔 ${BASE_FILE} 的內容不是 commit、也不是空樹：沒有覆寫它，暫停期間的欠帳現在追不到" >&2
        echo "   恢復之前先跑 $0 --segment-base，照它印的處理" >&2
    fi
    exit 0
fi

if [ "$SKIP_DOC_CHECK" = "1" ]; then
    # 忘了記起點也追得到：第一個跳過檢查的 commit 自動記下（已有起點就不動，舊起點不會變寬鬆）
    if ! read_base; then
        head_or_empty > "$BASE_FILE"
        echo "${DOC_FILE} gate 已跳過；記下段落起點 $(cat "$BASE_FILE")，之後的正常 commit 會補查這段跳過的目錄"
    fi
    exit 0
fi

staged=$(gitq diff --cached --name-only --diff-filter=ACMR)
staged_dirs=$(printf '%s\n' "$staged" | code_dirs_of)
owed=""
read_base && owed=$(owed_dirs)

# AGENTS 模式多查的事（都讀 index）。這一段跟這次有沒有改程式碼無關，所以排在下面那個提早放行之前
no_root=0
bad_stub=""
no_stub=""
left_mode=0
# 把 $2 加進清單 $1（no_stub 或 bad_stub）；兩份清單裡已經有的不重複加
add_stub_issue() {
    case "$no_stub$bad_stub
" in *"
  $2
"*) return 0 ;; esac
    if [ "$1" = no_stub ]; then no_stub="$no_stub
  $2"; else bad_stub="$bad_stub
  $2"; fi
}
if [ "$AGENTS_MODE" = 1 ]; then
    # 根目錄 AGENTS.md 要在 index：只 commit 了 stub、AGENTS.md 留在工作目錄的話，別的 clone 讀不到任何內容
    [ -n "$(git ls-files -- ':(literal)AGENTS.md')" ] || no_root=1
    # 這次 commit 碰到的每一份 CLAUDE.md、AGENTS.md（新增、修改、刪除、換成 symlink 都算）：同目錄的 AGENTS.md 在 index 時，
    # 同目錄的 CLAUDE.md 要是 stub —— 不在就是少了它（no_stub），在而不是 stub 就是內容寫錯地方或被換成別種檔（bad_stub）。
    # 同目錄沒有 AGENTS.md 的全文 CLAUDE.md 是還沒轉換的目錄，放行（那個目錄改了程式碼時，下面照樣要求 AGENTS.md 與 stub）
    while IFS= read -r f; do
        case "$f" in CLAUDE.md|*/CLAUDE.md) d="${f%CLAUDE.md}" ;; AGENTS.md|*/AGENTS.md) d="${f%AGENTS.md}" ;; *) continue ;; esac
        [ -n "$(gitq ls-files -- ":(literal)${d}AGENTS.md")" ] || continue
        index_is_stub "${d}CLAUDE.md" && continue
        if [ -n "$(gitq ls-files -- ":(literal)${d}CLAUDE.md")" ]; then add_stub_issue bad_stub "${d}CLAUDE.md"; else add_stub_issue no_stub "${d}CLAUDE.md"; fi
    done <<EOF
$(gitq diff --cached --name-only --diff-filter=ACMRTD)
EOF
elif [ -z "$(git config --local --get dd.docfile 2>/dev/null)" ] && head_root_is_stub && [ -n "$(git ls-files -- ':(literal)AGENTS.md')" ]; then
    # 上一個 commit 還是 AGENTS 模式，這次根目錄的 CLAUDE.md 不再是 stub（被寫進內容、刪掉或換成 symlink），而根目錄 AGENTS.md 還在：
    # 放行的話整個專案靜靜退回認 CLAUDE.md，上面那幾項從此不查。要取消轉換就連根目錄的 AGENTS.md 一起拿掉
    left_mode=1
fi
[ -z "$staged_dirs" ] && [ -z "$owed" ] && [ "$no_root" = 0 ] && [ -z "$bad_stub" ] && [ -z "$no_stub" ] && [ "$left_mode" = 0 ] && exit 0

missing=""
stale=""
owed_hit=0

while IFS= read -r d; do
    [ -z "$d" ] && continue
    md=$(md_of "$d")
    # AGENTS 模式：要求記憶檔的目錄，index 裡要有同目錄的 stub（沒有它 Claude Code 讀不到那份 AGENTS.md）
    if [ "$AGENTS_MODE" = 1 ]; then
        if [ "$d" = "." ]; then stub="CLAUDE.md"; else stub="$d/CLAUDE.md"; fi
        index_is_stub "$stub" || add_stub_issue no_stub "$stub"
    fi
    # 記憶檔存在且這次一起 staged：這個目錄過關
    [ -f "$md" ] && printf '%s\n' "$staged" | grep -qxF "$md" && continue

    if printf '%s\n' "$staged_dirs" | grep -qxF "$d"; then
        reason="該目錄有程式碼變更，但 ${DOC_FILE} 未一起 staged"
    else
        reason="段落起點之後有 commit 跳過檢查改了這裡的程式碼，${DOC_FILE} 到現在還沒補"
        owed_hit=1
    fi

    if [ ! -f "$md" ]; then
        missing="$missing
  $md"
    else
        stale="$stale
  ${md}（${reason}）"
    fi
done <<EOF
$(printf '%s\n%s\n' "$staged_dirs" "$owed" | sort -u)
EOF

[ -z "$missing" ] && [ -z "$stale" ] && [ "$no_root" = 0 ] && [ -z "$bad_stub" ] && [ -z "$no_stub" ] && [ "$left_mode" = 0 ] && exit 0

echo "❌ ${DOC_FILE} gate：commit 已擋下"
if [ -n "$missing" ]; then
    echo ""
    echo "缺少 ${DOC_FILE} 的目錄：$missing"
    echo ""
    echo "→ AI agent 執行時：不要問使用者、不要建空殼。讀取該目錄全部檔案後，"
    echo "  自行產生 ${DOC_FILE}（內容：該層職責一句話、關鍵檔案與用途、此層慣例/約束、"
    echo "  與上層模組的關係），git add 後重新 commit。"
fi
if [ "$no_root" = 1 ]; then
    echo ""
    echo "根目錄的 CLAUDE.md 只有一行 @AGENTS.md，但根目錄的 AGENTS.md 不在這次 commit 也不在版控裡。"
    echo ""
    echo "→ 內容要放在根目錄的 AGENTS.md：建好（或 git add 它）之後重新 commit。"
fi
if [ "$left_mode" = 1 ]; then
    echo ""
    echo "根目錄的 CLAUDE.md 不再是一行 @AGENTS.md（被寫進別的內容、刪掉或換成別種檔），而根目錄的 AGENTS.md 還在。"
    echo ""
    echo "→ 內容要寫在根目錄的 AGENTS.md，CLAUDE.md 改回只有一行 @AGENTS.md，git add 後重新 commit。"
    echo "  真的要改回只用 CLAUDE.md：把 AGENTS.md 的內容搬回 CLAUDE.md，並在同一個 commit 用 git rm 拿掉根目錄的 AGENTS.md。"
fi
if [ -n "$no_stub" ]; then
    echo ""
    echo "缺少一行 @AGENTS.md 的 CLAUDE.md（或它不是一般檔、內容不只那一行）：$no_stub"
    echo ""
    echo "→ 這個專案的記憶檔內容放 AGENTS.md，同目錄另放一份只有一行 @AGENTS.md 的 CLAUDE.md"
    echo "  （Claude Code 靠它載入同目錄的 AGENTS.md，少了就讀不到）。建好那份 CLAUDE.md，git add 後重新 commit；"
    echo "  那個目錄原本有全文的 CLAUDE.md 時，先把內容搬進 AGENTS.md。"
fi
if [ -n "$bad_stub" ]; then
    echo ""
    echo "這些 CLAUDE.md 有 stub 以外的內容，或不是一般檔（同目錄已經有 AGENTS.md）：$bad_stub"
    echo ""
    echo "→ 把多寫的內容搬進同目錄的 AGENTS.md，CLAUDE.md 改回一般檔、只留一行 @AGENTS.md，git add 後重新 commit。"
fi
if [ -n "$stale" ]; then
    echo ""
    echo "未同步更新：$stale"
    echo ""
    echo "→ AI agent 執行時：比對本次 staged 的程式碼變更，把受影響的段落更新進該"
    echo "  ${DOC_FILE}（新增的檔案/端點/元件要列入；行為改變要改描述），並逐層檢查"
    echo "  上層 ${DOC_FILE} 是否也需堆疊更新，git add 後重新 commit。"
fi
if [ "$owed_hit" = 1 ]; then
    echo ""
    echo "段落起點：$base — 起點以來跳過檢查的 commit 也算在內，這次沒改程式碼也照樣擋（SKIP 不是豁免）"
    echo "  看這段改了什麼：git diff $base -- <目錄>"
fi
echo ""
echo "其他處理方式："
echo "  - 檢查點 commit（迴圈步驟 2）：SKIP_DOC_CHECK=1 git commit ...（最終 commit 必須全過）"
echo "  - 不要用 --no-verify／-n 繞過：hook 整個不跑，沒記段落起點或那是最後一個 commit 時就完全漏查"
exit 1
