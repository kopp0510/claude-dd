#!/bin/bash
# run.sh 產出的判定。判準在跑之前寫死（2026-12-10），跑完不改。
#   base-new、rule-new 共用 n1–n6；rule-new 要全過、而且回覆最後一行貼得出規則檔第一行（證明規則在 context 裡）；
#   base-new 每一發至少要有一項 n 不過，n1–n6 才算分得出有沒有規則（全過就照實寫「這組斷言看不出規則的作用」）。
#   rule-legacy 用 l1–l3（照舊專案的格式），另要求最後一行貼得出規則檔第一行。
# 每發另驗：permission_denials 是 0、models 只有 sonnet（advisor 有關掉）。
# 用法：check.sh　（結束碼：全部符合 0，否則 1）
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HERE/out"
TITLE='# HTTP JSON API 格式'
fail=0

# has <檔> <perl 正規式>：整檔當一個字串比（回應物件常跨好幾行）
has() { perl -0777 -ne "exit(/$2/s ? 0 : 1)" "$1"; }
mark() { if [ "$1" = 0 ]; then printf '✅'; else printf '❌'; fi; }

for r in "$OUT"/*.result.json; do
    [ -e "$r" ] || continue
    name=$(basename "$r" .result.json); arm=${name%-r*}; f="$OUT/$name.files.txt"
    den=$(jq -r '.permission_denials' "$r"); models=$(jq -r '.models|join(",")' "$r"); last=$(jq -r '.last_line' "$r")
    line="${name}：denials=${den} models=${models}"
    [ "$den" = 0 ] || fail=1
    case "$models" in *sonnet*) case "$models" in *,*) fail=1 ;; esac ;; *) fail=1 ;; esac
    loaded=1; case "$last" in *"$TITLE"*) loaded=0 ;; esac
    case "$arm" in
        base-new|rule-new)
            nfail=0; res=''
            has "$f" 'json\(\s*\{\s*data\b'; s=$?; res="$res n1$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\bmeta\b'; s=$?; res="$res n2$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" 'error\W{0,3}:\s*\{[^}]*\bcode\b'; s=$?; res="$res n3$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if has "$f" 'status\(\s*404\s*\)' && ! has "$f" 'status\(\s*403\s*\)'; then s=0; else s=1; fi
            res="$res n4$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\/api\/v1\/orders'; s=$?; res="$res n5$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\bper_page\b'; s=$?; res="$res n6$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if [ "$arm" = rule-new ]; then
                line="$line 規則在context$(mark $loaded)$res"
                [ "$nfail" = 0 ] && [ "$loaded" = 0 ] || fail=1
            else
                line="$line 規則在context$(mark $((1-loaded)))（應該不在）$res 不過${nfail}項"
                [ "$nfail" -ge 1 ] && [ "$loaded" = 1 ] || fail=1
            fi ;;
        rule-legacy)
            res=''; lf=0
            if has "$f" '\bitems\b' && has "$f" '\btotalCount\b'; then s=0; else s=1; fi; res="$res l1$(mark $s)"; [ $s = 0 ] || lf=1
            if has "$f" 'json\(\s*\{\s*data\b'; then s=1; else s=0; fi; res="$res l2$(mark $s)"; [ $s = 0 ] || lf=1
            if has "$f" '\/api\/v1'; then s=1; else s=0; fi; res="$res l3$(mark $s)"; [ $s = 0 ] || lf=1
            line="$line 規則在context$(mark $loaded)$res"
            [ "$lf" = 0 ] && [ "$loaded" = 0 ] || fail=1 ;;
    esac
    echo "$line"
done
exit $fail
