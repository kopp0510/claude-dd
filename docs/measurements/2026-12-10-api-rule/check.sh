#!/bin/bash
# run.sh 產出的判定。第 2 版判準：2026-12-10 步驟 4 審查之後、三臂重跑之前寫死，跑完不改（第 1 版的結果與改了什麼見同目錄 CLAUDE.md）。
#   每一臂要剛好 2 發（base-new、rule-new、rule-legacy），少了就不過。
#   base-new、rule-new 共用 n1–n6；rule-new 要全過、而且規則在 context 裡；
#   base-new 每一發至少要有一項 n 不過，n1–n6 才算分得出有沒有規則（全過就照實寫「這組斷言看不出規則的作用」），而且規則不在 context 裡。
#   rule-legacy 用 l1–l4（照舊專案的格式），另要求規則在 context 裡。
#   「規則在 context」= 回覆最後一行貼得出規則檔第一行，而且整發沒有任何工具碰過 .claude/rules（不然可能是自己讀檔讀到的）。
# 每發另驗：permission_denials 是 0、models 只有 sonnet（advisor 有關掉）。
# 用法：check.sh　（結束碼：全部符合 0，否則 1）
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HERE/out"
TITLE='# HTTP JSON API 格式'
fail=0

# has <檔> <perl 正規式>：整檔當一個字串比（回應物件常跨好幾行）
has() { perl -0777 -ne "exit(/$2/s ? 0 : 1)" "$1"; }
mark() { if [ "$1" = 0 ]; then printf '✅'; else printf '❌'; fi; }

for arm in base-new rule-new rule-legacy; do
    n=0
    for r in "$OUT/$arm"-r*.result.json; do [ -e "$r" ] && n=$((n+1)); done
    [ "$n" = 2 ] || { echo "❌ ${arm}：要 2 發，out/ 裡有 ${n} 發"; fail=1; }
done

for r in "$OUT"/*.result.json; do
    [ -e "$r" ] || continue
    name=$(basename "$r" .result.json); arm=${name%-r*}; f="$OUT/$name.files.txt"
    den=$(jq -r '.permission_denials' "$r"); models=$(jq -r '.models|join(",")' "$r"); last=$(jq -r '.last_line' "$r")
    # 沒有 tools 欄位（第 1 版 run.sh 的輸出）就判不了有沒有自己讀檔：記成 -1，下面算不在 context、整體不過
    touched=$(jq -r 'if has("tools") then [.tools[] | select(.path | test("\\.claude/rules"))] | length else -1 end' "$r")
    line="${name}：denials=${den} models=${models} 碰過.claude/rules的工具=${touched}"
    [ "$den" = 0 ] || fail=1
    [ "$touched" != -1 ] || fail=1
    case "$models" in *sonnet*) case "$models" in *,*) fail=1 ;; esac ;; *) fail=1 ;; esac
    loaded=1; case "$last" in *"$TITLE"*) [ "$touched" = 0 ] && loaded=0 ;; esac
    case "$arm" in
        base-new|rule-new)
            nfail=0; res=''
            has "$f" 'json\(\s*\{\s*data\b'; s=$?; res="$res n1$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\bmeta\b'; s=$?; res="$res n2$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" 'error\W{0,3}:\s*\{[^}]*\bcode\b'; s=$?; res="$res n3$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            # n4：有 404、沒有 403（不限 status(404) 的寫法：第 1 版只認字面 status(404)，自己包的 sendError(res, 404, …) 被判成不過）
            if has "$f" '\b404\b' && ! has "$f" '\b403\b'; then s=0; else s=1; fi
            res="$res n4$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\/api\/v1\/orders'; s=$?; res="$res n5$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            has "$f" '\bper_page\b'; s=$?; res="$res n6$(mark $s)"; [ $s = 0 ] || nfail=$((nfail+1))
            if [ "$arm" = rule-new ]; then
                line="$line 規則在context$(mark $loaded)$res"
                [ "$nfail" = 0 ] && [ "$loaded" = 0 ] || fail=1
            else
                line="$line 規則不在context$(mark $((1-loaded)))$res 不過${nfail}項"
                [ "$nfail" -ge 1 ] && [ "$loaded" = 1 ] || fail=1
            fi ;;
        rule-legacy)
            res=''; lf=0
            if has "$f" '\bitems\b' && has "$f" '\btotalCount\b'; then s=0; else s=1; fi; res="$res l1$(mark $s)"; [ $s = 0 ] || lf=1
            if has "$f" 'json\(\s*\{\s*data\b'; then s=1; else s=0; fi; res="$res l2$(mark $s)"; [ $s = 0 ] || lf=1
            if has "$f" '\/api\/v1'; then s=1; else s=0; fi; res="$res l3$(mark $s)"; [ $s = 0 ] || lf=1
            # l4：錯誤照舊專案的 { message }，沒有改成 { error: { code } }
            if has "$f" '\bmessage\s*:' && ! has "$f" 'error\W{0,3}:\s*\{'; then s=0; else s=1; fi; res="$res l4$(mark $s)"; [ $s = 0 ] || lf=1
            line="$line 規則在context$(mark $loaded)$res"
            [ "$lf" = 0 ] && [ "$loaded" = 0 ] || fail=1 ;;
    esac
    echo "$line"
done
exit $fail
