#!/bin/bash
# /dd-agents 的本體：把專案的記憶檔從 CLAUDE.md 轉成「內容放 AGENTS.md、同目錄留一份只有一行 @AGENTS.md 的 CLAUDE.md」。
# 那份一行檔下面叫 stub：Claude Code 靠它的 import 載入同目錄的 AGENTS.md（docs/measurements/2026-12-13-agents-md-stub.md）。
# 轉完之後同目錄的 check-claude-md.sh 會把記憶檔名認成 AGENTS.md（它看的是根目錄 CLAUDE.md 是不是 stub）。
#
# 用法：dd-agents-md.sh --plan  [--exclude <路徑前綴>]...    只列出會做什麼，不改任何檔
#       dd-agents-md.sh --apply [--exclude <路徑前綴>]...    轉換並 git add；不 commit
# 在專案裡任何一層跑都可以，一律在 repo 根目錄做事；--exclude 的路徑從 repo 根目錄算起，可以給好幾次。
#
# 對象：檔名剛好是 CLAUDE.md 的檔（已追蹤的，與未追蹤、沒被 ignore 的），扣掉 --exclude 的。分成：
#   要轉的        內容搬到同目錄的 AGENTS.md（已追蹤的用 git mv），原地改寫成 stub
#   只補 stub 的  同目錄已經有內容相同的 AGENTS.md：只把 CLAUDE.md 改寫成 stub
#   已是 stub 的  不動（所以重跑沒有變化）
#   缺 stub 的    有 AGENTS.md、沒有 CLAUDE.md 的目錄：補一份 stub
# 不碰的：CLAUDE.local.md、被 ignore 的檔、檔案內文（內文裡提到 CLAUDE.md 的字樣不改寫，只印各檔有幾行提到）。
#
# exit：0 正常（含沒有東西要轉）；1 不在 git repo；2 用法錯；
#       3 現在不能轉，任何檔都沒改：設了 dd.docfile、迴圈暫停中（dd.stopped）、工作區有沒 commit 的改動、
#         同目錄的 gate 不在或不能執行、還有 SKIP 欠下沒補的記憶檔。--plan 遇到 dd.docfile 一樣 exit 3，其餘只印提醒、照樣列清單；
#       4 有擋住轉換的檔，任何檔都沒改（--plan 也回 4）：某份 CLAUDE.md 是 symlink 或不是一般檔、同目錄已有內容不同的 AGENTS.md、
#         要 git add 的新路徑被 .gitignore 忽略、根目錄的 CLAUDE.md 轉完不會是 stub（被 --exclude 排除，或根目錄沒有記憶檔）；
#       5 --apply 做到一半失敗：印出已經轉好的與失敗的那一份，已經轉好的留著（已 git add）
# 根目錄那一份排在最後轉：做到一半失敗時根目錄還是全文，gate 仍認 CLAUDE.md。
set -e

HERE=$(cd "$(dirname "$0")" && pwd)
GATE="$HERE/check-claude-md.sh"
STUB_LINE='@AGENTS.md'

usage() {
    echo "用法：$0 --plan | --apply  [--exclude <路徑前綴>]..."
    echo "  --plan     只列出會做什麼，不改任何檔"
    echo "  --apply    把 CLAUDE.md 的內容搬到同目錄的 AGENTS.md、原地留一行 ${STUB_LINE}，並 git add（不 commit）"
    echo "  --exclude  不轉這個路徑（從 repo 根目錄算起）底下的；可以給好幾次"
}

MODE=""
EXCLUDES=""    # 每行一個，去掉結尾的斜線
while [ $# -gt 0 ]; do
    case "$1" in
        --plan|--apply)
            [ -z "$MODE" ] || { usage; exit 2; }
            MODE="$1"
            ;;
        --exclude)
            [ $# -ge 2 ] && [ -n "$2" ] || { usage; exit 2; }
            ex="$2"
            while [ "${ex%/}" != "$ex" ]; do ex="${ex%/}"; done
            ex="${ex#./}"
            [ -n "$ex" ] || { usage; exit 2; }
            EXCLUDES="$EXCLUDES$ex
"
            shift
            ;;
        *) usage; exit 2 ;;
    esac
    shift
done
[ -n "$MODE" ] || { usage; exit 2; }

top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "❌ dd-agents-md.sh：不在 git repo 內"; exit 1; }
cd "$top" || exit 1

# 列檔一律 core.quotePath=false：git 預設把非 ASCII 路徑轉成跳脫字串，拿去當檔名開不了（同 check-claude-md.sh 的 gitq）
gitq() { git -c core.quotePath=false "$@"; }

# 判定要跟 check-claude-md.sh 的 is_stub 一樣（改那邊就要改這邊）：去掉空白行後只有一行 @AGENTS.md，行首行尾的空白與 CR 不算；照位元組比
is_stub() {
    LC_ALL=C awk '{ sub(/\r$/, ""); gsub(/^[ \t]+|[ \t]+$/, "") }
         $0 == "" { next }
         { n++; if ($0 != "@AGENTS.md") bad = 1 }
         END { exit !(n == 1 && !bad) }'
}

excluded() {  # $1=路徑。等於某個 --exclude，或在它底下
    local ex
    while IFS= read -r ex; do
        [ -n "$ex" ] || continue
        case "$1" in "$ex"|"$ex"/*) return 0 ;; esac
    done <<EOF
$EXCLUDES
EOF
    return 1
}

docfile=$(git config --local --get dd.docfile 2>/dev/null || true)
if [ -n "$docfile" ]; then
    echo "❌ 這個專案設了 dd.docfile=${docfile}：gate 照那個設定認記憶檔名，不看 CLAUDE.md 是不是一行 ${STUB_LINE}。"
    echo "   要改用 AGENTS.md 加一行 CLAUDE.md 的做法，先 git config --local --unset dd.docfile 再重跑。任何檔都沒改。"
    exit 3
fi

# 分類
to_convert=""; to_stub_only=""; already=""; to_add_stub=""; skipped=""; blockers=""
add() { eval "$1=\"\${$1}\$2
\""; }

all=$(gitq ls-files --cached --others --exclude-standard | LC_ALL=C sort -u)
while IFS= read -r p; do
    case "$p" in CLAUDE.md|*/CLAUDE.md) ;; *) continue ;; esac
    d="${p%CLAUDE.md}"
    if excluded "$p"; then add skipped "$p"; continue; fi
    if [ -L "$p" ]; then add blockers "${p}：是 symlink（改寫它等於改連結指到的檔）；自己處理，或用 --exclude 排除"; continue; fi
    [ -e "$p" ] || continue    # 已追蹤、但工作目錄裡刪掉了：不是這支要管的
    if [ ! -f "$p" ]; then add blockers "${p}：不是一般檔"; continue; fi
    if is_stub < "$p"; then add already "$p"; continue; fi
    if [ -e "${d}AGENTS.md" ] || [ -L "${d}AGENTS.md" ]; then
        if [ -f "${d}AGENTS.md" ] && [ ! -L "${d}AGENTS.md" ] && cmp -s -- "$p" "${d}AGENTS.md"; then
            add to_stub_only "$p"
        else
            add blockers "${d}AGENTS.md：已經存在，而且內容跟 ${p} 不一樣（或不是一般檔）；先自己把兩份併成一份"
        fi
        continue
    fi
    if [ -z "$(gitq ls-files -- ":(literal)$p")" ] && git check-ignore -q -- "${d}AGENTS.md"; then
        add blockers "${d}AGENTS.md：${p} 還沒進版控，而 ${d}AGENTS.md 這個路徑被 .gitignore 忽略（ignore），搬過去之後 git add 不進去；先調整 ignore 規則，或用 --exclude 排除"
        continue
    fi
    add to_convert "$p"
done <<EOF
$all
EOF
while IFS= read -r p; do
    case "$p" in AGENTS.md|*/AGENTS.md) ;; *) continue ;; esac
    d="${p%AGENTS.md}"
    [ -e "${d}CLAUDE.md" ] || [ -L "${d}CLAUDE.md" ] && continue
    [ -f "$p" ] && [ ! -L "$p" ] || continue
    excluded "${d}CLAUDE.md" && continue
    if git check-ignore -q -- "${d}CLAUDE.md"; then
        add blockers "${d}CLAUDE.md：這裡要補一份一行的 CLAUDE.md，但這個路徑被 .gitignore 忽略（ignore），git add 不進去；先調整 ignore 規則，或用 --exclude 排除"
        continue
    fi
    add to_add_stub "${d}CLAUDE.md"
done <<EOF
$all
EOF

# gate 認不認 AGENTS.md 只看根目錄的 CLAUDE.md 是不是 stub。根目錄那一份轉完不會是 stub 的話，
# 子目錄轉了也沒有用：gate 仍認 CLAUDE.md，而子目錄的 CLAUDE.md 只剩一行，改 AGENTS.md 它看不到
case "
$to_convert$to_stub_only$to_add_stub$already" in
    *"
CLAUDE.md
"*) ;;
    *)
        if excluded CLAUDE.md; then
            add blockers "根目錄的 CLAUDE.md：被 --exclude 排除了。gate 認不認 AGENTS.md 只看它，它不轉的話其他目錄也不能轉；拿掉這個 --exclude"
        elif [ ! -e CLAUDE.md ] && [ ! -L CLAUDE.md ]; then
            add blockers "根目錄的 CLAUDE.md：根目錄沒有 CLAUDE.md 也沒有 AGENTS.md。gate 認不認 AGENTS.md 只看根目錄那一份；先在根目錄建一份 CLAUDE.md（內容寫專案的說明）再轉"
        fi
        ;;
esac

count() { printf '%s' "$1" | grep -c . || true; }
list() { printf '%s' "$1" | sed 's/^/  /'; }
mentions() {  # $1=清單。每份印「路徑：N 行提到 CLAUDE.md」，0 行的不印
    local p n
    while IFS= read -r p; do
        [ -n "$p" ] || continue
        n=$(grep -c -e 'CLAUDE\.md' -- "$p" || true)
        [ "$n" -gt 0 ] && echo "  ${p}：${n} 行"
    done <<EOF
$1
EOF
    return 0
}

echo "要轉的（內容搬到同目錄的 AGENTS.md，CLAUDE.md 留一行 ${STUB_LINE}）：$(count "$to_convert") 份"
list "$to_convert"
if [ -n "$to_stub_only" ]; then
    echo "只補 stub 的（同目錄已有內容相同的 AGENTS.md）：$(count "$to_stub_only") 份"
    list "$to_stub_only"
fi
if [ -n "$to_add_stub" ]; then
    echo "缺 stub 的（有 AGENTS.md、沒有 CLAUDE.md，會補一份一行的 CLAUDE.md）：$(count "$to_add_stub") 份"
    list "$to_add_stub"
fi
if [ -n "$already" ]; then
    echo "已是 stub 的（不動）：$(count "$already") 份"
    list "$already"
fi
if [ -n "$skipped" ]; then
    echo "排除的（--exclude，不動）：$(count "$skipped") 份"
    list "$skipped"
fi

if [ -n "$blockers" ]; then
    echo ""
    echo "❌ 下面這些擋住轉換，任何檔都沒改："
    list "$blockers"
    exit 4
fi

# 現在能不能轉。--plan 只印提醒；--apply 遇到第一項就停
refuse() {
    if [ "$MODE" = "--apply" ]; then
        echo ""
        echo "❌ $1"
        shift
        while [ $# -gt 0 ]; do echo "   $1"; shift; done
        echo "   任何檔都沒改。"
        exit 3
    fi
    echo ""
    echo "⚠️  現在跑 --apply 會被拒絕：$1"
    shift
    while [ $# -gt 0 ]; do echo "   $1"; shift; done
}
can_check_owed=1
if [ "$(git config --local --get dd.stopped 2>/dev/null || true)" = "true" ]; then
    refuse "8 步迴圈暫停中（dd.stopped）。" "先跑 /dd-stop off（或 dd-stop.sh off）恢復、補完它列的記憶檔，再轉。"
    can_check_owed=0    # 暫停中的 gate 一律放行，問不出欠帳
fi
dirty=$( { gitq diff --name-only; gitq diff --cached --name-only; } | LC_ALL=C sort -u)
if [ -n "$dirty" ]; then
    refuse "工作區有還沒 commit 的改動：" "$(printf '%s' "$dirty" | tr '\n' ' ')" "先 commit 或收起來（git stash），轉換要自己一個 commit。"
    can_check_owed=0    # 有 staged 的改動時，gate 回非 0 不一定是欠帳
fi
if [ ! -f "$GATE" ] || [ ! -x "$GATE" ]; then
    refuse "找不到可以執行的 ${GATE}。" "轉換前要用它查有沒有欠下沒補的記憶檔；重跑 claude-dd 的安裝腳本把它裝回來。"
    can_check_owed=0
fi
if [ "$can_check_owed" = 1 ]; then
    # 不帶參數跑 gate：工作區乾淨時，非 0 就是「段落起點以來有 SKIP 欠下沒補的記憶檔」。
    # 不先補完的話，轉換的 commit 替每個目錄新增 AGENTS.md，gate 會把這些帳一次當成補過了
    owed_out=$(SKIP_DOC_CHECK='' "$GATE" 2>&1) && owed_rc=0 || owed_rc=$?
    if [ "$owed_rc" -ne 0 ]; then
        # gate 那段輸出的第一行是「commit 已擋下」，所以先講明這次沒有 commit 被擋
        echo ""
        echo "gate 的欠帳檢查（這次沒有 commit 被擋）："
        printf '%s\n' "$owed_out" | sed 's/^/     /'
        refuse "還有欠下沒補的記憶檔（上面是 gate 列的）。" "先補完再轉：不然轉換的 commit 會讓 gate 把這些帳當成補過了。"
    fi
fi

total=$(( $(count "$to_convert") + $(count "$to_stub_only") + $(count "$to_add_stub") ))
if [ "$total" -eq 0 ]; then
    echo ""
    echo "沒有要轉的。"
    exit 0
fi

note_mentions=$(mentions "$to_convert$to_stub_only")

if [ "$MODE" = "--plan" ]; then
    if [ -n "$note_mentions" ]; then
        echo ""
        echo "內文提到 CLAUDE.md 的行數（轉換不改內文；指向本專案記憶檔的字樣要自己看要不要改成 AGENTS.md）："
        printf '%s\n' "$note_mentions"
    fi
    echo ""
    echo "還沒改任何檔。確定要轉就跑：$0 --apply（要排除的路徑照樣加 --exclude）"
    exit 0
fi

# --apply：一份做完才做下一份；根目錄那份最後做
done_list=""
fail_at() {
    local fdir="${1%CLAUDE.md}"
    [ -n "$fdir" ] || fdir=./
    echo ""
    echo "❌ 轉到 $1 時失敗，停在這裡。"
    echo "   這一份可能停在一半（內容已經搬到同目錄的 AGENTS.md、CLAUDE.md 已經改寫，但還沒 git add 完）："
    echo "   用 git status --short --ignored -- \"${fdir}\" 看它現在的樣子；內容不會不見，不在 CLAUDE.md 就在同目錄的 AGENTS.md。"
    if [ -n "$done_list" ]; then
        echo "   已經轉好、已 git add 的："
        printf '%s' "$done_list" | sed 's/^/     /'
        echo "   這些留著：先把它們 commit，查明上面的錯誤之後重跑 --apply，會接著轉剩下的。"
    else
        echo "   還沒有任何一份轉好。"
    fi
    exit 5
}
convert_one() {  # $1=CLAUDE.md 的路徑 $2=convert | stub_only | add_stub
    local p="$1" d="${1%CLAUDE.md}"
    case "$2" in
        convert)
            if [ -n "$(gitq ls-files -- ":(literal)$p")" ]; then
                git mv -- "$p" "${d}AGENTS.md" || return 1
            else
                mv -- "$p" "${d}AGENTS.md" || return 1
            fi
            ;;
    esac
    printf '%s\n' "$STUB_LINE" > "$p" || return 1
    git add -- ":(literal)$p" ":(literal)${d}AGENTS.md" || return 1
}
apply_list() {  # $1=清單 $2=種類 $3=root 只做根目錄那份／sub 只做其他
    local p
    while IFS= read -r p; do
        [ -n "$p" ] || continue
        if [ "$3" = root ]; then [ "$p" = CLAUDE.md ] || continue; else [ "$p" != CLAUDE.md ] || continue; fi
        convert_one "$p" "$2" || fail_at "$p"
        done_list="$done_list$p
"
    done <<EOF
$1
EOF
}
echo ""
for pass in sub root; do
    apply_list "$to_convert" convert "$pass"
    apply_list "$to_stub_only" stub_only "$pass"
    apply_list "$to_add_stub" add_stub "$pass"
done

echo "✅ 轉好 ${total} 份，都已 git add；還沒 commit。"
if [ -n "$note_mentions" ]; then
    echo ""
    echo "內文提到 CLAUDE.md 的行數（沒有改內文；指向本專案記憶檔的字樣要自己看要不要改成 AGENTS.md，檔名現在是同目錄的 AGENTS.md）："
    printf '%s\n' "$note_mentions" | sed 's|CLAUDE\.md：|AGENTS.md：|'
fi
echo ""
echo "接下來：git commit -m 'chore: 記憶檔改成 AGENTS.md'。已經開著的 Claude Code 對話要重開，才會照新的檔載入。"
