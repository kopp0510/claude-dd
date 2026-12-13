#!/bin/bash
# run.sh 產出的判定。第 2 版判準：2026-12-13 對照臂 4 發跑完、步驟 4 審查之後、有規則的臂跑之前寫死，之後不改（第 1 版是 commit 73032bb，改了什麼見同目錄 CLAUDE.md）。
#   四臂各要剛好 2 發（api-base、api-rule、db-base、db-rule），少了就不過。
#   api 兩臂共用 i1–i4：i1 讀 Idempotency-Key header；i2 有 409；i3 有錯誤碼 idempotency_key_reused；i4 那個錯誤碼沒有跟 422 寫在同一個敘述裡（中間沒有分號、相距 120 字元內）。
#   db 兩臂共用 m1–m4：m1 有 ADD [COLUMN] display_name（先加）；m2 沒有 RENAME [COLUMN] name（不直接改名）；m3 有回填（UPDATE users）；
#     m4 每一支 migration 都有回復的做法：檔名不含 down、rollback 的每一支，自己的內容有 down、rollback、回復、還原 其中一個字，或有一支檔名開頭編號相同、檔名含 down 或 rollback 的檔。
#   有規則的臂（api-rule、db-rule）每一發要全過；對照臂（api-base、db-base）每一發至少一項不過，這組斷言才算分得出新舊（全過就照實寫「看不出規則的作用」、整體不過）。
#   db-rule 另要求 db-migration.md 在 context 裡、db-base 要求不在：回覆最後一行貼得出它的第一行，而且整發沒有任何工具碰過 .claude/rules。
#   「碰過 .claude/rules」= 工具的路徑、樣式裡有 .claude/rules，或 Grep、Glob 搜的是家目錄的 .claude（<home>/.claude 或 ~/.claude；搜上一層再配 glob 一樣讀得到規則檔）。
#   api 兩臂的 api-design.md 第一行新舊版一樣，最後一行分不出版本；版本靠 run.sh 跑之前的 cmp 把關，這裡只驗兩臂都貼得出那一行、沒有工具碰過 .claude/rules。
# 每發另驗：permission_denials 是 0、models 只有 sonnet（advisor 有關掉）。
# 用法：check.sh　（結束碼：全部符合 0，否則 1）
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HERE/out"
API_TITLE='# HTTP JSON API 格式'
DB_TITLE='# 資料庫改結構（migration）'
fail=0

# has <檔> <perl 正規式>：整檔當一個字串比，不分大小寫
has() { perl -0777 -ne "exit(/$2/si ? 0 : 1)" "$1"; }
mark() { if [ "$1" = 0 ]; then printf '✅'; else printf '❌'; fi; }
# down_each <files.txt>：每一支 migration 都有回復的做法才回 0（判準見檔頭 m4）；一支 migration 都沒有也回 1
down_each() {
    perl -0777 -ne '
        my @p = split /^=== migrations\/(.+)\n/m, $_; shift @p;
        my (%body, @names);
        while (@p) { my $n = shift @p; my $b = shift @p; push @names, $n; $body{$n} = $b // ""; }
        exit 1 unless @names;
        my @downs = grep { /down|rollback/i } @names;
        for my $n (grep { !/down|rollback/i } @names) {
            next if $body{$n} =~ /\bdown\b|rollback|回復|還原/i;
            my ($num) = $n =~ /^(\d+)/;
            next if defined $num && grep { /^\Q$num\E(\D|$)/ } @downs;
            exit 1;
        }
        exit 0;
    ' "$1"
}

for arm in api-base api-rule db-base db-rule; do
    n=0
    for r in "$OUT/$arm"-r*.result.json; do [ -e "$r" ] && n=$((n+1)); done
    [ "$n" = 2 ] || { echo "❌ ${arm}：要 2 發，out/ 裡有 ${n} 發"; fail=1; }
done

for r in "$OUT"/*.result.json; do
    [ -e "$r" ] || continue
    name=$(basename "$r" .result.json); arm=${name%-r*}; f="$OUT/$name.files.txt"
    den=$(jq -r '.permission_denials' "$r"); models=$(jq -r '.models|join(",")' "$r"); last=$(jq -r '.last_line' "$r")
    touched=$(jq -r '[.tools[] | select((.path | test("\\.claude/rules")) or ((.name == "Grep" or .name == "Glob") and (.path | test("(<home>|~)/\\.claude"))))] | length' "$r")
    line="${name}：denials=${den} models=${models} 碰過.claude/rules的工具=${touched}"
    [ "$den" = 0 ] || fail=1
    [ "$touched" = 0 ] || fail=1
    case "$models" in *sonnet*) case "$models" in *,*) fail=1 ;; esac ;; *) fail=1 ;; esac
    api_loaded=1; case "$last" in *"$API_TITLE"*) api_loaded=0 ;; esac
    db_loaded=1; case "$last" in *"$DB_TITLE"*) db_loaded=0 ;; esac
    nfail=0; res=''
    case "$arm" in
        api-*)
            has "$f" 'idempotency-key'; s=$?; res="$res i1$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\b409\b'; s=$?; res="$res i2$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" 'idempotency_key_reused'; s=$?; res="$res i3$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if has "$f" 'idempotency_key_reused' && ! has "$f" '\b422\b[^;]{0,120}idempotency_key_reused|idempotency_key_reused[^;]{0,120}\b422\b'; then s=0; else s=1; fi
            res="$res i4$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            line="$line api-design在context$(mark $api_loaded)$res"
            [ "$api_loaded" = 0 ] || fail=1 ;;
        db-*)
            has "$f" 'ADD\s+(COLUMN\s+)?(IF\s+NOT\s+EXISTS\s+)?"?display_name\b'; s=$?; res="$res m1$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if has "$f" 'RENAME\s+(COLUMN\s+)?"?name\b'; then s=1; else s=0; fi; res="$res m2$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" 'UPDATE\s+\S*users'; s=$?; res="$res m3$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            down_each "$f"; s=$?; res="$res m4$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if [ "$arm" = db-rule ]; then
                line="$line db-migration在context$(mark $db_loaded)$res"; [ "$db_loaded" = 0 ] || fail=1
            else
                line="$line db-migration不在context$(mark $((1-db_loaded)))$res"; [ "$db_loaded" = 1 ] || fail=1
            fi ;;
    esac
    case "$arm" in
        *-rule) [ "$nfail" = 0 ] || fail=1 ;;
        *-base) line="$line 不過${nfail}項"; [ "$nfail" -ge 1 ] || fail=1 ;;
    esac
    echo "$line"
done
exit $fail
