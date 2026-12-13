#!/bin/bash
# CLAUDE.md gate（scripts/check-claude-md.sh）的情境測試：段落起點、SKIP 欠帳、中文與含空白的路徑。
# 檔尾的 ⑯ 另測本 repo 自用的 pre-commit 與根目錄 AGENTS.md 大小上限（scripts/githooks/）。
# CI 會在 ubuntu（bash 5）與 macOS（/bin/bash 3.2）各跑一次（.github/workflows/ci.yml）。
#
# 用法：tests/test-gate.sh [gate 腳本路徑] [大小檢查腳本路徑] [pre-commit 路徑]
# 都不給就取 repo 裡的 scripts/check-claude-md.sh、scripts/githooks/claude-md-size.sh、scripts/githooks/pre-commit。
# 給別的路徑可以做變異測試：複製一份改壞一行，確認這裡會出現 ❌（scripts/AGENTS.md 的規定）。
# 後兩個只有 ⑯ 用到；只換後面的，前面的給空字串：tests/test-gate.sh "" <改壞的 claude-md-size.sh>
#
# 2026-09-11 修的漏洞：gate 原本只看「這次 commit」staged 的檔案。rental-line 段落 1
# 第一個 commit 用 SKIP 建了 4 個沒有 CLAUDE.md 的程式碼目錄，最後一個 commit 沒改
# 程式碼，gate 就放行了。現在記段落起點，正常 commit 時把起點以來欠的目錄一起查
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GATE="${1:-$ROOT/scripts/check-claude-md.sh}"
case "$GATE" in /*) ;; *) GATE="$PWD/$GATE" ;; esac
[ -x "$GATE" ] || { echo "❌ 找不到可執行的 ${GATE}"; exit 2; }
SIZE_CHECK="${2:-$ROOT/scripts/githooks/claude-md-size.sh}"
case "$SIZE_CHECK" in /*) ;; *) SIZE_CHECK="$PWD/$SIZE_CHECK" ;; esac
HOOK="${3:-$ROOT/scripts/githooks/pre-commit}"
case "$HOOK" in /*) ;; *) HOOK="$PWD/$HOOK" ;; esac
for f in "$SIZE_CHECK" "$HOOK"; do
  [ -f "$f" ] || { echo "❌ 找不到 ${f}"; exit 2; }
done
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT   # 本機會拿來重跑、做變異測試，暫存檔與拋棄式 repo 要清掉
OUT="$WORK/out"
mkdir "$WORK/repo" && cd "$WORK/repo" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
fail=0
expect() {  # $1=說明 $2=預期（pass / block） 其餘=指令
  desc="$1"; want="$2"; shift 2
  if "$@" > "$OUT" 2>&1; then got=pass; else got=block; fi
  # bash 3.2 不支援的寫法常常只印一行錯誤、結果照舊：輸出裡出現 shell 錯誤就算失敗，
  # 否則 macOS（/bin/bash 3.2）那個 CI job 會照樣全綠。bash 報腳本錯誤一律是「<腳本>: line N: …」，
  # 用這個前綴才抓得到 shopt、${a[-1]}、[ -v ] 這類清單外的錯誤；syntax error 另列，awk 的語法錯誤沒有前綴
  if grep -qE 'bad substitution|syntax error|command not found|invalid option|unbound variable|: line [0-9]+: ' "$OUT"; then
    echo "❌ ${desc}：輸出裡有 shell 錯誤"; sed 's/^/    /' "$OUT"; fail=1; return
  fi
  if [ "$got" = "$want" ]; then
    echo "✅ $desc"
  else
    echo "❌ ${desc}：預期 ${want}，實際 ${got}"; sed 's/^/    /' "$OUT"; fail=1
  fi
}
commit() { git add -A && git commit -qm "$1"; }
skip_commit() { git add -A && SKIP_DOC_CHECK=1 git commit -qm "$1"; }
said() { grep -qF "$1" "$OUT" || { echo "❌ 輸出沒提到：$1"; sed 's/^/    /' "$OUT"; fail=1; }; }
not_said() { if grep -qF "$1" "$OUT"; then echo "❌ 輸出不該提到：$1"; sed 's/^/    /' "$OUT"; fail=1; fi; }
stdout_empty() {  # $1=說明 其餘=指令。stderr 丟掉，只看 stdout（`expect` 把兩者併在一起，分不出來）
  desc="$1"; shift
  if [ -z "$("$@" 2>/dev/null)" ]; then echo "✅ $desc"; else echo "❌ ${desc}：stdout 不是空的"; fail=1; fi
}
base_is() { [ "$(cat "$BASE_FILE" 2>/dev/null)" = "$1" ] || { echo "❌ 起點應為 ${1}，實際是 $(cat "$BASE_FILE" 2>/dev/null)"; fail=1; }; }

# 1. rental-line 段落 1：起點在第一個 commit 之前（還沒有 HEAD）
expect "還沒有 HEAD 也能記起點" pass "$GATE" --start-segment
base_is "$(git hash-object -t tree /dev/null)"
mkdir src && echo a > src/a.js
expect "SKIP 的檢查點 commit 放行" pass skip_commit c1
echo readme > README.md
expect "之後只改 README 的正常 commit 要擋（src 欠 CLAUDE.md）" block commit c2
said "src/CLAUDE.md"
echo doc > src/CLAUDE.md
expect "補上 src/CLAUDE.md 就放行" pass commit c3
echo more >> README.md
expect "欠的補完，之後不再追討" pass commit c4

# 2. 有欠帳時不准重記起點（起點往後移會把欠帳洗掉）
expect "沒有欠帳時可以重記起點" pass "$GATE" --start-segment
base_is "$(git rev-parse HEAD)"
echo b > src/b.js
expect "SKIP 改 src/b.js（起點不動）" pass skip_commit c5
base_is "$(git rev-parse HEAD~1)"
expect "有欠帳時拒絕重記起點" block "$GATE" --start-segment
said "先補完再記新起點"
base_is "$(git rev-parse HEAD~1)"
echo doc2 >> src/CLAUDE.md
expect "補完放行" pass commit c6

# 3. 起點再舊也不能變寬鬆：舊的 CLAUDE.md 更新抵不掉之後才 SKIP 的程式碼
echo c > src/c.js && echo doc3 >> src/CLAUDE.md
expect "X：程式碼和 CLAUDE.md 一起 commit" pass commit x
echo d > src/d.js
expect "Y：SKIP 只改程式碼" pass skip_commit y
echo z >> README.md
expect "Z：只改 README 也要擋（Y 欠的帳）" block commit z
said "src/CLAUDE.md"
echo doc4 >> src/CLAUDE.md
expect "補上放行" pass commit z2

# 4. 沒 SKIP 的 commit 規則不變：改到的目錄這次就要一起 staged CLAUDE.md
echo e >> src/a.js
expect "起點之後更新過 CLAUDE.md，這次沒 staged 仍要擋" block commit n1
said "未一起 staged"
echo doc5 >> src/CLAUDE.md
expect "同批補上放行" pass commit n2

# 5. --segment-base：有起點就印；沒有就失敗，不能印空字串給 git diff 吃
expect "有起點時印得出來" pass "$GATE" --segment-base
said "$(cat "$BASE_FILE" 2>/dev/null || echo 沒有起點檔)"
rm -f "$BASE_FILE"
expect "沒有起點時要失敗" block "$GATE" --segment-base

# 6. 忘了記起點：第一個 SKIP 自動記下；之後再 SKIP，起點也不動
echo f > src/f.js
expect "沒記起點直接 SKIP" pass skip_commit auto1
[ -f "$BASE_FILE" ] || { echo "❌ SKIP 沒有自動記下起點"; fail=1; }
said "$(cat "$BASE_FILE" 2>/dev/null || echo 沒有起點檔)"
mkdir p && echo 1 > p/x.js
expect "再 SKIP p/x.js（起點不動）" pass skip_commit auto2
base_is "$(git rev-parse HEAD~2)"
echo r >> README.md
expect "兩個 SKIP 欠的目錄都要擋" block commit auto3
said "src/CLAUDE.md"
said "p/CLAUDE.md"
echo doc6 >> src/CLAUDE.md && echo pdoc > p/CLAUDE.md
expect "補上放行" pass commit auto4

# 7. 起點被改寫、不在目前分支的歷史裡：改從共同祖先算，欠帳不能跟著消失
expect "重記起點" pass "$GATE" --start-segment
git checkout -qb br-rewritten && echo s > side.txt
expect "另一條線上的 commit（模擬被改寫的起點）" pass commit side
side=$(git rev-parse HEAD)
git checkout -q -
mkdir r && echo 1 > r/a.js
expect "SKIP r/a.js" pass skip_commit r1
echo "$side" > "$BASE_FILE"
expect "起點失效時 --segment-base 要失敗" block "$GATE" --segment-base
echo q >> README.md
expect "起點失效：從共同祖先算，照樣擋 r 欠的帳" block commit w1
# ⚠️ **這句子字串兩條路都會中**(2026-10-07 S4 的 review 抓到):退化放行的 fallback 訊息
#    「…不在目前分支的歷史裡,**也**找不到共同祖先…」含同一段字,所以把 fork-point 整支拿掉時
#    **這一則不會變紅**。要分辨得用後半句。
said "改從共同祖先 "    # 後面那個空格:fallback 訊息是「也找不到共同祖先,」,不含這個形狀
said "r/CLAUDE.md"
expect "起點失效也不准重記起點把欠帳洗掉" block "$GATE" --start-segment
echo rdoc > r/CLAUDE.md
expect "補上放行" pass commit w2
mkdir w && echo 1 > w/a.js
expect "staged 的程式碼目錄照查" block commit w3
said "w/CLAUDE.md"
echo wdoc > w/CLAUDE.md
expect "同批補上放行" pass commit w4

# 8. 欠帳的目錄後來沒有程式碼了：沒東西要補。看的是 index，只在工作目錄刪掉不算
expect "重記起點（取代失效的起點）" pass "$GATE" --start-segment
mkdir gone && echo g > gone/g.js
expect "SKIP 建 gone/g.js（沒有 CLAUDE.md）" pass skip_commit g1
git rm -rq gone
expect "刪掉整個 gone/ 的正常 commit 放行" pass commit g2
expect "目錄已刪，重記起點不再拒絕" pass "$GATE" --start-segment
mkdir mv && echo m > mv/m.js && echo '{}' > mv/data.json
expect "SKIP 建 mv/m.js" pass skip_commit mv1
git mv mv/m.js src/m.js && echo doc7 >> src/CLAUDE.md
expect "程式碼搬進 src（同批更新 src/CLAUDE.md），mv 只剩 data.json：放行" pass commit mv2
mkdir keep && echo k > keep/k.js
expect "SKIP 建 keep/k.js" pass skip_commit k1
rm -rf keep && echo k >> README.md && git add README.md
expect "只在工作目錄刪掉、沒 staged：commit 裡還有 keep/k.js，要擋" block git commit -qm k2
said "keep/CLAUDE.md"
git checkout -- keep
echo kdoc > keep/CLAUDE.md
expect "補上放行" pass commit k3

# 9. merge：平行分支上看不到那段程式碼的 CLAUDE.md 更新不算補上；merge commit 自己補的算
expect "重記起點" pass "$GATE" --start-segment
git checkout -qb br-feat
mkdir feat && echo f > feat/a.js
export GIT_AUTHOR_DATE=2030-01-01T00:00:00 GIT_COMMITTER_DATE=2030-01-01T00:00:00
expect "br-feat 上 SKIP 建 feat/a.js（日期較早）" pass skip_commit f1
git checkout -q -
mkdir -p feat && echo fdoc > feat/CLAUDE.md
export GIT_AUTHOR_DATE=2030-01-02T00:00:00 GIT_COMMITTER_DATE=2030-01-02T00:00:00
expect "主線先建 feat/CLAUDE.md（看不到 feat/a.js，日期較晚）" pass commit m1
unset GIT_AUTHOR_DATE GIT_COMMITTER_DATE
git merge -q --no-edit br-feat
echo mm >> README.md
expect "merge 後的正常 commit 要擋：主線那份 CLAUDE.md 沒看過 feat/a.js" block commit m2
said "feat/CLAUDE.md"
echo fdoc2 >> feat/CLAUDE.md
expect "補上放行" pass commit m3
git checkout -qb br-feat2
mkdir feat2 && echo f > feat2/a.js
expect "br-feat2 上 SKIP 建 feat2/a.js" pass skip_commit f2
git checkout -q -
git merge -q --no-commit --no-ff br-feat2
echo f2doc > feat2/CLAUDE.md && git add feat2/CLAUDE.md
expect "merge commit 自己補上 feat2/CLAUDE.md：放行" pass git commit -qm merge2
echo y >> README.md
expect "之後不再追討 feat2" pass commit after2

# 10. 非 ASCII 路徑也要查（git 預設把中文路徑加引號跳脫，原本比對不到副檔名）
mkdir 功能 && echo 1 > 功能/a.js
expect "staged 中文目錄的程式碼、沒有 CLAUDE.md：要擋" block commit u1
said "功能/CLAUDE.md"
echo doc > 功能/CLAUDE.md
expect "補上放行" pass commit u2
mkdir 模組 && echo 1 > 模組/b.js
expect "SKIP 中文目錄的程式碼" pass skip_commit u3
echo u >> README.md
expect "之後的正常 commit 要擋 模組/CLAUDE.md" block commit u4
said "模組/CLAUDE.md"
echo doc > 模組/CLAUDE.md
expect "補上放行" pass commit u5

# 11. 根目錄的程式碼（路徑沒有斜線，目錄算成「.」）和含空白的目錄名也要查
echo 1 > top.js && mkdir "my dir" && echo 1 > "my dir/a.js"
expect "SKIP 根目錄與含空白目錄的程式碼" pass skip_commit t1
echo t >> README.md
expect "之後的正常 commit 要擋這兩個目錄" block commit t2
# 整行比對：根目錄這時還沒有 CLAUDE.md，要列在「缺少」清單；said 是子字串比對，「  CLAUDE.md（」開頭的行也會中
grep -qx '  CLAUDE.md' "$OUT" || { echo "❌ 輸出沒有列出根目錄的 CLAUDE.md"; sed 's/^/    /' "$OUT"; fail=1; }
said "my dir/CLAUDE.md"
echo doc > CLAUDE.md
expect "只補根目錄：my dir 還欠，照擋" block commit t3
said "my dir/CLAUDE.md"
echo doc > "my dir/CLAUDE.md"
expect "補上放行" pass commit t4
echo t >> README.md
expect "之後不再追討這兩個目錄" pass commit t5
# 根目錄已經有 CLAUDE.md 時：它的路徑是其他目錄 CLAUDE.md 路徑的字尾，別的目錄更新 CLAUDE.md 不能抵掉它
echo 2 >> top.js
expect "SKIP 改根目錄程式碼" pass skip_commit t6
echo more >> "my dir/CLAUDE.md"
expect "只 staged my dir/CLAUDE.md：根目錄還欠，照擋" block commit t7
said "  CLAUDE.md（段落起點之後"
echo more >> CLAUDE.md
expect "補上根目錄放行" pass commit t8
# 同批 staged 這條路也要認得含空白的目錄名
echo 1 > "my dir/b.js" && echo more2 >> "my dir/CLAUDE.md"
expect "含空白目錄的程式碼和它的 CLAUDE.md 同批：放行" pass commit t9

# ---- review 報告的強制(2026-10-07,S6)----
# 規則:專案有 docs/reviews/ 目錄時(= 採用了這個慣例),--start-segment 要求
# 「上一段的 commit 範圍內有新增 docs/reviews/S*.md」。
# ⚠️ **上面 61 項全部跑在沒有 docs/reviews/ 的拋棄式 repo 裡** —— 那正是 opt-in 的證明:
#    沒有這個目錄的專案完全不受影響,所以舊測試一項都不用改。
mkdir -p docs/reviews
echo '# 報告格式' > docs/reviews/CLAUDE.md
echo 1 > r.js && echo doc >> CLAUDE.md
expect "建立 docs/reviews/ 的那個 commit" pass commit r0

# ① 剛採用慣例時,上一段本來就沒報告 → 擋。這是真實的導入路徑,不是邊角情況
BEFORE_BASE=$(cat "$BASE_FILE" 2>/dev/null)   # 要在跑 gate 之前讀,之後讀就變成拿它自己比它自己
expect "剛採用慣例:上一段沒報告,照擋" block "$GATE" --start-segment
said "上一段沒有附 review 報告"
said "docs/reviews/S<段落>-SKIP.md"
base_is "$BEFORE_BASE"   # 被擋下時起點不可以被搬動

# ② 文件寫的出路:補一份 SKIP 申報 → 放行
echo '# S0 跳過 review:採用本慣例之前的段落' > docs/reviews/S0-SKIP.md
expect "補上 SKIP 申報的 commit" pass commit r1
expect "有 S<N>-SKIP.md:放行" pass "$GATE" --start-segment
base_is "$(git rev-parse HEAD)"

# ③ 下一段只改程式碼、沒附報告 → 拒絕
echo 2 > r.js && echo doc2 >> CLAUDE.md
expect "段落內的 commit" pass commit r2
expect "上一段沒附 review 報告:拒絕記新起點" block "$GATE" --start-segment
base_is "$(git rev-parse 'HEAD~1')"

# ④ 補上 S<N>-a.md / -b.md → 放行
echo '# S1 審查 — a' > docs/reviews/S1-a.md
echo '# S1 審查 — b' > docs/reviews/S1-b.md
expect "補上兩份報告的 commit" pass commit r3
expect "有 S<N>-a.md:放行" pass "$GATE" --start-segment
base_is "$(git rev-parse HEAD)"

# ⑤ 只改 docs/reviews/CLAUDE.md 不算報告(它不是 S 開頭)
echo 3 > r.js && echo doc3 >> CLAUDE.md
echo '改了格式說明' >> docs/reviews/CLAUDE.md
expect "只改報告格式說明的 commit" pass commit r4
expect "docs/reviews/CLAUDE.md 不算報告:照擋" block "$GATE" --start-segment

# ⑥ **只「修改」既有報告不算** —— gate 的訊息與五份文件都寫「有沒有**新增**」,
#    所以用 `--diff-filter=A`。第一版用 `ACMR`,於是上一段的 S1-a.md 改個錯字,
#    這一段零報告也能開下一段(reviewer 實測抓到)。
echo 4 > r.js && echo doc4 >> CLAUDE.md
echo '補一句處置' >> docs/reviews/S1-a.md
expect "只改既有報告的 commit" pass commit r4a
expect "只『修改』既有報告不算新增:照擋" block "$GATE" --start-segment
said "沒有新增任何 docs/reviews/S*.md"

# ⑦ **起點 commit 被改寫(amend / rebase)之後,檢查不可以靜默消失** ——
#    第一版在「起點不是祖先」時直接放行,於是 `git commit --amend` 掉起點那個 commit
#    就能讓整段的 review 要求蒸發(reviewer 實跑抓到)。現在退到共同祖先繼續算,
#    與同檔 `owed_dirs` 的退化規則一致。
echo '# S2 審查 — a' > docs/reviews/S2-a.md
expect "補報告放行" pass commit r4b
expect "重記起點" pass "$GATE" --start-segment
echo 5 > r.js && echo doc5 >> CLAUDE.md
expect "段落內的 commit" pass commit r4c
# 改寫 HEAD(起點之後),起點本身仍在。包進 expect:裸跑的話,變異版 gate 擋下它時 set -e 會中止整支,
# 後面的情境一則都沒跑到、總數對不上(2026-10-19 拿「pre-commit 也查報告」的變異實測:停在這行,繞過①根本沒跑)
expect "改寫段落內的 HEAD(git commit --amend)放行" pass git commit -q --amend -m 'r4c amended'
# ⚠️ **這一則 amend 的是「段落內的 HEAD」,起點本身仍是祖先** —— 走的是 `resolve_fork_base` 的第一支
#    (起點是祖先就直接用它),**沒有**跑到 fork-point 退化。上面那句註解原本寫「起點 commit 被改寫」,
#    名稱與實際不符(2026-10-07 S4 修正)。
#    ⚠️ **fork-point 退化本來就有測** —— 既有的情境 7 就是(對 `owed_dirs`);
#    ⑩ 補的是**對 `reviews_missing`** 的那一半,而且 ⑩ 也不是「改寫起點 commit」,
#    是從 `base^` 開新線讓起點不再是祖先(效果相同、寫法不同)。
expect "amend 段落內的 commit(起點仍是祖先):仍然照擋(零報告)" block "$GATE" --start-segment
said "沒有新增任何 docs/reviews/S*.md"

# ⑧ `docs/reviews/SUMMARY.md` 這種不是報告(pattern 是 S 後面接數字)
echo 6 > r.js && echo doc6 >> CLAUDE.md
echo '# 總覽' > docs/reviews/SUMMARY.md
expect "新增 SUMMARY.md 的 commit" pass commit r4d
expect "SUMMARY.md 不算報告:照擋" block "$GATE" --start-segment

# ---- 已知的三條繞過路徑(2026-10-19)----
# `scripts/AGENTS.md` 寫明 review 報告的強制「不是閉環」,列了三條繞過路徑。這一段把那三句話
# 跟 gate 的實際行為綁在一起:哪天 gate 改了(例如 pre-commit 也開始查報告),這裡會變紅。
# 釘住繞過行為的那幾則,說明以「繞過①」「繞過②」「繞過③」開頭,編號跟 scripts/AGENTS.md 一致
# (⚠️ 跟上面的情境 ①–⑧ 是兩套編號)。每一則都配一則對照:同一個狀態、只差那個繞過動作,結果相反
# —— 放行才是因為繞過、不是別的原因。變異實測(哪個變異 → 哪幾則變紅)記在 scripts/AGENTS.md 那條底下。
#
# 先結清 ⑧ 留下的那一段(它到現在還是零報告),順便走一次**正常流程**:報告 commit 之後還有
# 步驟 6 的 commit,所以報告不在 HEAD 那個 commit。
# ⚠️ 這個形狀跟下面的繞過②在 gate 眼裡一模一樣(gate 只看起點..HEAD 有沒有新增報告,沒有「段落」的概念),
#    所以想堵②的改法會讓這一則一起紅 —— 那是把正常流程擋了,是回歸,不是堵到了
#    (docs/reviews/2026-10-18-pstack-gaps/S1-a.md 的 A1)。
echo '# S3 審查 — a' > docs/reviews/S3-a.md
expect "結清 ⑧ 那一段:步驟 4 的報告 commit" pass commit by0r
echo 10 > r.js && echo doc10 >> CLAUDE.md
expect "結清 ⑧ 那一段:報告之後還有步驟 6 的 commit" pass commit by0
expect "正常流程:報告不在 HEAD 那個 commit,開下一段照樣放行(起點 = by0)" pass "$GATE" --start-segment
BY0=$(git rev-parse HEAD)
base_is "$BY0"

# 繞過① 跑完這一段但永遠不開下一段:pre-commit 不查報告(它收到 0 個參數、拿不到 commit 訊息),
#   擋點只在「開下一段」那個時點。
#   ⚠️ 放行那則不能用起點之後的**第一個** commit:那時 HEAD 就是起點、範圍是空的,就算 pre-commit 也查報告
#   (`reviews_missing` 的 `[ "$base" = "$head_sha" ] && return 1`)照樣放行,什麼都釘不住
#   (同目錄 S1-b.md 的 B1,實測)。所以先做一個 commit,對照與放行都在 HEAD=by1、起點=by0。
echo 11 > r.js && echo doc11 >> CLAUDE.md
expect "段落內第一個零報告 commit(替對照準備狀態)" pass commit by1
expect "對照:HEAD=by1、起點=by0,開下一段就擋" block "$GATE" --start-segment
said "上一段沒有附 review 報告"
echo 12 > r.js && echo doc12 >> CLAUDE.md
expect "繞過①:同一個狀態下的正常 commit 照樣放行(pre-commit 不查報告)" pass commit by1b

# 繞過② 漏跑一次 --start-segment:起點沒搬動,起點..HEAD 橫跨兩段,上一段的報告把這一段的要求頂掉。
#   對照:HEAD 與檔案完全相同、只差起點檔 —— 起點對(by2)就擋、起點舊(by0)就放行。
#   ⚠️ gate 現在分不出它跟上面的「正常流程」,所以堵不掉:拿「只算 HEAD 那個 commit 新增的報告」試著堵它,
#   正常流程那則會一起紅(變異實測記在 scripts/AGENTS.md)。
echo '# S4 審查 — a' > docs/reviews/S4-a.md
expect "這一段補上報告(這時本該重記起點,但漏了)" pass commit by2
BY2=$(git rev-parse HEAD)
echo 13 > r.js && echo doc13 >> CLAUDE.md
expect "下一段零報告的 commit" pass commit by3
base_is "$BY0"      # 繞過① 的對照被擋下,擋下不寫入,所以起點還在 by0
echo "$BY2" > "$BASE_FILE"
expect "對照:有照規矩在 by2 重記起點的話,開下一段要擋" block "$GATE" --start-segment
said "上一段沒有附 review 報告"
echo "$BY0" > "$BASE_FILE"
expect "繞過②:起點還在 by0,上一段的 S4-a.md 把這一段頂掉,放行" pass "$GATE" --start-segment
base_is "$(git rev-parse HEAD)"

# 繞過③ rm 掉起點檔:欠帳那一關與報告那一關都靠起點檔算範圍,檔案不在就一起關掉,
#   新起點直接記成 HEAD,之前的欠帳跟著洗掉。
#   「git 裡零痕跡」那半句不另外斷言:起點檔在 .git/ 底下,git status 本來就看不到它,
#   斷言了也是恆真的(tests/AGENTS.md 講「恆真」斷言的那條)。
#   ⚠️ 對照的 said 挑「還有 commit 跳過檢查」:「先補完再記新起點」兩個擋點的訊息都有,誰擋都會中。
mkdir by && echo 1 > by/a.js
expect "SKIP 建 by/a.js(沒有 CLAUDE.md,這一段也沒附報告)" pass skip_commit by4
echo b >> README.md && git add README.md
expect "對照:rm 之前,只改 README 的正常 commit 要擋(by/ 欠 CLAUDE.md)" block git commit -qm by5
said "by/CLAUDE.md"
expect "對照:rm 之前,開下一段也擋" block "$GATE" --start-segment
said "還有 commit 跳過檢查"
rm -f "$BASE_FILE"
expect "繞過③:rm 掉起點檔,開下一段放行(兩個擋點一起關掉)" pass "$GATE" --start-segment
expect "繞過③:by/ 的欠帳被洗掉,同一個 README commit 現在放行" pass git commit -qm by5
echo bydoc > by/CLAUDE.md
expect "收尾:補上 by/CLAUDE.md,不把沒有文件的程式碼目錄留給後面的情境" pass commit by6

# ⑨ 退出慣例的路要走得通:刪掉目錄就完全不啟用
rm -rf docs/reviews
expect "刪掉 docs/reviews/ 的 commit" pass commit r5
expect "沒有 docs/reviews/ 目錄:本檢查不啟用" pass "$GATE" --start-segment

# ⑩⑪ **三處「起點 → 有效範圍」的退化政策各自的行為**(2026-10-07 S4)。
# ⚠️ 這一段的存在理由:`check-claude-md.sh` 有**三處**在解析起點,而政策**刻意不同** ——
#    `owed_dirs` 與 `reviews_missing` 退到共同祖先(往寬退,才不會把欠帳 / report 要求洗掉),
#    `--segment-base` **必須硬失敗**(它的輸出要餵 `git diff`,印空字串或錯的 base 正是地雷)。
#    沒有這一段的話,把 `--segment-base` 也改成「退到共同祖先」的變異**不會有任何測試變紅**。
# ⚠️ 放在最後面是因為情境 ⑨ 把 docs/reviews 刪了,這裡要自己重建。
# ⚠️ 另外:**這幾則必須在「沒有 CLAUDE.md 欠帳」的狀態下跑** —— 否則 `--start-segment` 會
#    擋在欠帳那一關,`said` 斷言的 review 訊息根本不會出現(第一版就是這樣「為了錯的理由而通過」)。
mkdir -p docs/reviews && echo '# S9 審查 — a' > docs/reviews/S9-a.md
echo 7 > r.js && echo doc7 >> CLAUDE.md
expect "重建 docs/reviews 並補報告" pass commit r6a
expect "重記起點(起點 = r6a)" pass "$GATE" --start-segment
BASE_BEFORE=$(cat "$BASE_FILE")
echo 8 > r.js && echo doc8 >> CLAUDE.md
expect "段落內再一個 commit(零報告)" pass commit r6b

# 切到「起點的父」開新線:起點 r6a 不再是 HEAD 的祖先,而共同祖先 r6a^ 存在。
# 用正常 commit(同批更新 CLAUDE.md)才不會留下 SKIP 欠帳。
git checkout -q -b sideline "${BASE_BEFORE}^"
# ⚠️ **`docs/reviews/` 要在新線上重建** —— 這個檢查是 opt-in,判準是**工作目錄裡有沒有那個目錄**
#    (`[ -d docs/reviews ] || return 1`)。而 `r6a` 才是建目錄的那個 commit,它不在這條線上,
#    所以不重建的話整個檢查不啟用、測試會「為了錯的理由而通過」(第一版就是這樣)。
#    放的是 `CLAUDE.md` 而**不是** `S*.md`:目錄要存在,但範圍內不可以有新增的報告。
mkdir -p docs/reviews && echo '格式說明' > docs/reviews/CLAUDE.md
echo 9 > r.js && echo doc9 >> CLAUDE.md
expect "新線上的正常 commit(有 docs/reviews 目錄但零報告)" pass commit r6c
base_is "$BASE_BEFORE"      # 起點檔是 worktree 自己的,切 branch 不會動它

expect "起點不是祖先:--segment-base 必須硬失敗" block "$GATE" --segment-base
said "沒有可用的段落起點"

expect "起點不是祖先:reviews_missing 退到共同祖先,照樣擋" block "$GATE" --start-segment
# ⚠️ 斷言**帶 prefix 的那句**。`owed_dirs` 與 `reviews_missing` 共用 `resolve_fork_base`,
#    兩處的警告都含「改從共同祖先」—— 只斷言那五個字的話,`owed_dirs` 印了就過關,
#    分辨不出 `reviews_missing` 有沒有真的走到退化那一支。prefix 參數就是為此存在。
said "review 檢查改從共同祖先"
said "沒有新增任何 docs/reviews/S*.md"

# ⑪ 連共同祖先都沒有:兩處都要**放行但講出來**。
# ⚠️ 這是唯一允許的「放行」,所以必須斷言那**兩句**警告真的印出來 ——
#    第一版 `reviews_missing` 在這裡靜默通過,等於多一條繞過路徑(S6 的 review 抓到)。
# ⚠️⚠️ **兩句 said 都要挑「只有一處會印」的字串**:兩處的警告都含「找不到共同祖先」,
#    只斷言那五個字的話,`owed_dirs` 印了就過關。2026-10-07 實測這個洞:把
#    `reviews_missing` 的這一支改成 `return 0`(擋)、或整個拿掉它的警告,**90 項全綠**
#    —— 等於那一支完全沒測到。所以改斷言 `只檢查 staged`(只有 `owed_dirs` 印)
#    與 `跳過 review 報告檢查`(只有 `reviews_missing` 印)。
git checkout -q --orphan unrelated
git rm -rq --cached . >/dev/null 2>&1 || true
# ⚠️ **用 `git clean` 而不是列檔名**(2026-10-07 S4 的 review 抓到):原本那串 `rm -rf` 列的是
#    `r.js README.md src docs 'api server'` —— 而 **`api server` 在這個測試 repo 裡從來不存在**
#    (那是全域 CLAUDE.md 的範例名,我從範例抄而不是從實際的測試抄;真正建過的是 `my dir`),
#    同時漏掉 `p/ r/ w/ keep/ mv/ feat/ feat2/ 功能/ 模組/ 'my dir'/ top.js/ side.txt` 十幾個。
#    `commit()` 是 `git add -A`,所以那些目錄會被一起 commit 進 r7 —— 今天能過只因為它們此時
#    各自都已經有 CLAUDE.md。**之後若在 ⑪ 之前插一個「留下沒有 CLAUDE.md 的程式碼目錄」的情境,
#    r7 會變成 block、紅在 ⑪ 而病因在新情境。** 改成與內容無關的寫法就不會再有這個耦合。
git clean -xdfq 2>/dev/null || true
# ⚠️ **`docs/reviews/` 刪掉後要重建** —— 同 ⑩ 的理由:這個檢查是 opt-in,判準是**工作目錄裡
#    有沒有那個目錄**(`[ -d docs/reviews ] || return 1`)。上面那行 `rm -rf` 把 docs 一起刪了,
#    不重建的話 `reviews_missing` 第一行就 return,下面那句斷言永遠測不到(修正前就是這樣)。
#    放 `CLAUDE.md` 而**不是** `S*.md`:目錄要存在,但範圍內不可以有新增的報告。
mkdir -p docs/reviews && echo '格式說明' > docs/reviews/CLAUDE.md
mkdir -p lone && echo x > lone/x.js && echo doc > lone/CLAUDE.md && echo root > CLAUDE.md
expect "無關歷史上的第一個 commit" pass commit r7
# ⚠️ 起點檔到這裡還是 `BASE_BEFORE`,**因為 ⑩ 的 `--start-segment` 是被擋下的(擋下不寫入)**。
#    下面那個 `--start-segment` 會通過並覆蓋它,所以這個斷言只能放在這裡。
base_is "$BASE_BEFORE"

expect "沒有共同祖先:--segment-base 照樣硬失敗" block "$GATE" --segment-base
# 2026-11-15:這一支要講「範圍算不出來、改用進度表的起點或問使用者」,不可以叫人重記起點
#   (照做的話起點移到現在,這一段已經 commit 的就不在範圍裡)。
said "也找不到共同祖先"       # 這一支自己的第一行(這個 OUT 裡只有 --segment-base 的輸出,owed_dirs 沒跑)
said "進度表"
said "不要重跑"
not_said "段落開始前先跑"
stdout_empty "沒有共同祖先:stdout 是空的" "$GATE" --segment-base
expect "沒有共同祖先:放行,但要講出來(不可靜默)" pass "$GATE" --start-segment
said "只檢查 staged"             # owed_dirs 那一處
said "跳過 review 報告檢查"       # reviews_missing 那一處

# ⚠️⚠️ **⑩⑪ 之後不要再接情境** —— 它們收尾在 orphan branch `unrelated` 上,
#    工作目錄被 `git clean -xdfq` 清空過(只留下這一段自己建的 `lone/` 與 `CLAUDE.md`),起點檔也被最後那個
#    `--start-segment` 覆蓋過。要加新情境請加在 ⑨ 之前,或自己重建需要的狀態。

# ⑫ **記憶檔名可設**(`git config dd.docfile`,2026-10-16)。
# ⚠️ 自己開一個乾淨的 repo:上面 ⑩⑪ 收尾在 orphan branch、工作目錄被 `git clean` 清過、
#    起點檔也被覆蓋過,所以這一段不碰那個 repo 的狀態(照檔尾那條警告的精神)。
# ⚠️ 這幾則要**同時**釘住三條路徑,因為檔名在三處各自出現:
#    `md_of()`(路徑組出來對不對)、訊息字串、以及 `owed_dirs` 的 awk 樣式(銷帳認不認)。
#    只測前兩者的話,把 awk 那行留成寫死的 `CLAUDE\.md` **不會有任何一則變紅**。
mkdir "$WORK/docfile" && cd "$WORK/docfile" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
git config dd.docfile GEMINI.md

# ①記憶檔是 GEMINI.md:同批 staged 就過關(`md_of()` 認得)
mkdir -p a && echo 1 > a/x.sh && echo doc > a/GEMINI.md && echo root > GEMINI.md
expect "dd.docfile=GEMINI.md:只有 GEMINI.md 也過關" pass commit g1

# ②CLAUDE.md 不算:設了 dd.docfile 之後它只是普通檔案
mkdir -p b && echo 1 > b/y.sh && echo doc > b/CLAUDE.md
expect "dd.docfile=GEMINI.md:只有 CLAUDE.md 要擋" block commit g2
said "缺少 GEMINI.md 的目錄"
said "b/GEMINI.md"
echo doc > b/GEMINI.md
expect "補上 b/GEMINI.md 後過關" pass commit g2b

# ③欠帳也要認 GEMINI.md(`owed_dirs` 的 awk 樣式)。
#    ⚠️ 關鍵的一則是最後那個「補 GEMINI.md 就銷帳」—— awk 那行若寫死 CLAUDE.md,
#    它會判定欠帳沒清掉而繼續擋,這一則就會變紅。
expect "記段落起點" pass "$GATE" --start-segment
mkdir -p c && echo 1 > c/z.sh
expect "SKIP 建了沒有記憶檔的目錄" pass skip_commit g3
echo other > GEMINI.md
expect "欠帳未補:下一個正常 commit 照樣擋" block commit g4
said "c/GEMINI.md"
echo doc > c/GEMINI.md
expect "補上 c/GEMINI.md:同批 staged 放行" pass commit g4b
# ⚠️⚠️ **這一則才是釘住 awk 樣式的那個** —— 再一個**完全不碰 c** 的 commit:
#    c 的欠帳要由上一個 commit 更新 `c/GEMINI.md` 來銷(走 `owed_dirs` 的 `DOC_RE`),
#    而不是靠「這次一起 staged」那條路。
#    ⚠️ 2026-10-16 實測:上面那則**單獨不夠** —— awk 那行改回寫死 `CLAUDE\.md` 時它照樣綠
#    (放行的理由是同批 staged,不是銷帳),整個變異 0 紅。
mkdir -p d && echo 1 > d/w.sh && echo doc > d/GEMINI.md
expect "c 的欠帳已銷:只動 d 的 commit 放行" pass commit g4c

# ④非法值要擋,而且要講得出原因(路徑、空白、regex 特殊字元都在同一個字元集規則裡)
git config dd.docfile ../evil.md
expect "dd.docfile 帶路徑:拒絕執行" block "$GATE" --segment-base
said "必須是單純檔名"
git config dd.docfile 'GE MINI.md'
expect "dd.docfile 含空白:拒絕執行" block "$GATE" --segment-base
# ⚠️ **`-` 開頭要單獨擋**(2026-10-16 的 review 抓到):字元集本身放行 `-`,而
#    `md_of "."` 是 `echo "$DOC_FILE"` —— bash 內建 echo 把 `-n` / `-e` 當選項吃掉,
#    根目錄的記憶檔路徑就變成**空字串**(`[ -f "" ]` 恆假、訊息也印不出檔名)。
git config dd.docfile -n
expect "dd.docfile 以 - 開頭:拒絕執行" block "$GATE" --segment-base
said "不以 - 開頭"
git config --unset dd.docfile
# ⚠️ **先讓工作樹有東西可 commit** —— 2026-10-16 的 review 抓到:這一則原本緊接在 g4c 之後,
#    那時 index 是空的,`git add -A && git commit` **本身就會回非 0**(nothing to commit),
#    於是「block」有兩個原因同時成立、斷言恆真。`said` 也要挑只有欠帳清單才會印的字串:
#    標頭「❌ CLAUDE.md gate」在恆真的情況下照樣會出現。
echo note > README.md
expect "沒設 dd.docfile:回到預設(c/d 的欠帳改認 CLAUDE.md)" block commit g5
said "c/CLAUDE.md"

# ⑤ **global / system scope 不可以漏進來**(2026-10-16 的 review 實測出這個情境)。
# 一次 `git config --global dd.docfile GEMINI.md` 就會把這台機器上所有 repo 的 gate 改名,
# 個人 repo 的 CLAUDE.md 全部變成不算 —— 所以 gate 只讀 `--local`。
# ⚠️ 這一則有牙:`--local` 改回 `--get` 時,c 與 d 的 GEMINI.md 會把欠帳銷掉而放行。
printf '[dd]\n\tdocfile = GEMINI.md\n' > "$WORK/fakeglobal"
export GIT_CONFIG_GLOBAL="$WORK/fakeglobal"
expect "dd.docfile 設在 global:gate 不理它,照用 CLAUDE.md" block "$GATE"
said "c/CLAUDE.md"
unset GIT_CONFIG_GLOBAL

# ⑬ **dd.docfile 不可以是程式碼檔名**(2026-11-15)。
# 修的洞:`git config dd.docfile main.py` 之後,改 `a/main.py` 的 commit 自己就算「記憶檔同批更新」,
#   `owed_dirs` 也把它當成銷帳 —— 欠帳被洗掉、沒有 CLAUDE.md 的改碼 commit 照過,`git status` 是乾淨的(設定只留在 .git/config)。
# ⚠️ 斷言用 `--start-segment` 與真的 commit,不用 `--segment-base`:全新 repo 的 `--segment-base`
#   本來就會失敗(沒記過起點),拿它斷言 block 是恆真的 —— 釘得住的只剩那句 `said`。
mkdir "$WORK/docfile-code" && cd "$WORK/docfile-code" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
git config dd.docfile main.py
expect "dd.docfile=main.py:--start-segment 拒絕執行" block "$GATE" --start-segment
said "不可以是程式碼檔名"
# ⚠️ notes.sh 這則要排在下面那個 commit 之前:拿掉新檢查的變異版會讓 c1 進歷史、變成欠帳,
#   排在後面的話這則 expect 會被欠帳頂住照樣 block(為了錯的理由綠),只剩它的 said 有牙(2026-11-15 審查抓到)
git config dd.docfile notes.sh
expect "dd.docfile=notes.sh:--start-segment 拒絕執行" block "$GATE" --start-segment
said "不可以是程式碼檔名"
git config dd.docfile main.py
mkdir -p a && echo 1 > a/main.py
expect "dd.docfile=main.py:改 a/main.py 的 commit 不可以自己當記憶檔" block commit c1
said "不可以是程式碼檔名"
# 對照:不是程式碼副檔名的檔名照常可用(同一個 repo、同一個狀態,只差設定值)
git config dd.docfile AGENTS.txt
expect "dd.docfile=AGENTS.txt:--start-segment 照常" pass "$GATE" --start-segment
echo doc > a/AGENTS.txt
expect "dd.docfile=AGENTS.txt:a/AGENTS.txt 同批 staged 就過關" pass commit c2

# ⑭ **起點失效時 `--segment-base` 講得出下一步**(2026-11-15)。
# 修的洞:記好起點 → `git commit --amend` 掉起點那個 commit → `--segment-base` exit 1,訊息只有一句
#   「段落開始前先跑 --start-segment」。照做的話起點移到現在的 HEAD,`git diff <起點>` 是 0 行 ——
#   這一段已經 commit 的全部不在步驟 3、4、8 的範圍裡(拋棄式 repo 實跑)。
# 「連共同祖先都沒有」那一支的斷言在 ⑪(那裡已經有孤兒分支的狀態)。
# ⚠️ 這一段只 commit `.txt` 與 CLAUDE.md:要測的是起點,不要讓「缺 CLAUDE.md」那條路混進來。
mkdir "$WORK/segbase" && cd "$WORK/segbase" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
echo root > CLAUDE.md
expect "⑭ 第一個 commit" pass commit s0
# 對照:從沒記過起點時照舊叫人先記(修之前就是綠的)
expect "沒記過起點:--segment-base 失敗" block "$GATE" --segment-base
said "段落開始前先跑"
stdout_empty "沒記過起點:stdout 是空的" "$GATE" --segment-base
echo 1 > a.txt
expect "⑭ 起點要用的 commit" pass commit s1
expect "⑭ 記起點(= s1)" pass "$GATE" --start-segment
OLD_BASE=$(cat "$BASE_FILE")
FORK=$(git rev-parse HEAD^)
echo 2 > a.txt
expect "amend 掉起點那個 commit" pass git commit -qa --amend -m s1b
echo 3 > a.txt
expect "amend 之後再一個 commit" pass commit s2
expect "起點被 amend 掉:--segment-base 硬失敗" block "$GATE" --segment-base
said "$FORK"                 # 共同祖先要印出來(完整 sha),範圍從它算
said "不要重跑"               # 明講不要重記起點
not_said "段落開始前先跑"     # 舊訊息那句不可以再出現在這一支
# ⚠️ 共同祖先只能印在 stderr:stdout 一有東西,`base=$(… --segment-base)` 的呼叫端就會拿去餵 `git diff`
stdout_empty "起點被 amend 掉:stdout 是空的" "$GATE" --segment-base
base_is "$OLD_BASE"          # --segment-base 只讀,起點檔不可以被動到
# 起點檔在、但內容不是 commit(那個物件被 git 清掉、或檔案壞了):修之前併在「沒記過」那句裡,一樣叫人重記
echo not-a-commit > "$BASE_FILE"
expect "起點檔內容不是 commit:--segment-base 硬失敗" block "$GATE" --segment-base
said "內容不是 commit"
said "進度表"
said "不要重跑"
not_said "段落開始前先跑"
stdout_empty "起點檔內容不是 commit:stdout 是空的" "$GATE" --segment-base
# 起點檔是 tree、但不是空樹:`read_base` 連 tree 都收,第一版因此走到「也找不到共同祖先」那一句(2026-11-15 審查抓到)
git rev-parse 'HEAD^{tree}' > "$BASE_FILE"
expect "起點檔是不是空樹的 tree:--segment-base 硬失敗" block "$GATE" --segment-base
said "內容不是 commit"
not_said "也找不到共同祖先"

# ⑮ **段落先停(進度表標 BLOCKED)去做別段時的申報檔**(2026-11-15)。
# 修的洞:有 `docs/reviews/` 的專案,一段做到一半標 BLOCKED、要開別段時,`--start-segment` 以
#   「上一段沒有附 review 報告」擋下,而訊息只列兩條路(跑步驟 4／SKIP 申報),兩條都不適用:
#   這一段還沒做完、不是不需要審。task-planner 的規則區塊也只交代補 CLAUDE.md(拋棄式 repo 實跑)。
# ⚠️ gate 的判定沒改:`S1-BLOCKED.md` 本來就命中 `S[0-9][^/]*\.md`。「commit 之後放行」那則修之前就綠,
#   是把這個行為釘住的特性測試;有牙的是 `said "S<段落>-BLOCKED.md"`。
mkdir "$WORK/blocked" && cd "$WORK/blocked" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
mkdir -p docs/reviews && echo '格式說明' > docs/reviews/CLAUDE.md && echo root > CLAUDE.md
expect "⑮ 第一個 commit(有 docs/reviews/)" pass commit b0
expect "⑮ 記 S1 的起點" pass "$GATE" --start-segment
S1_BASE=$(cat "$BASE_FILE")
mkdir -p a && echo 1 > a/x.sh && echo doc > a/CLAUDE.md
expect "⑮ S1 做到一半的 commit(CLAUDE.md 同批)" pass commit b1
expect "S1 先停、要開別段:沒報告照樣擋" block "$GATE" --start-segment
said "上一段沒有附 review 報告"
# ⚠️ 字串不可以用 `-` 開頭:`said` 是 `grep -qF "$1"`,`-BLOCKED.md` 會被當成 grep 的選項(grep 報錯回 2),
#   於是這一則**永遠紅** —— 第一版就這樣寫,修好 gate 之後它還是紅,才發現紅的原因不是 gate
said "S<段落>-BLOCKED.md"     # 訊息要列出段落先停時的申報方式
said "它只是申報"             # 以及「不是審查報告、回頭做完時步驟 4 照跑」那一行
# 對照:只建檔、沒 commit 還是擋(放行要靠範圍裡真的新增了這個檔,不是工作目錄有就算)
echo 'S1 先停:使用者要先做 S2' > docs/reviews/S1-BLOCKED.md
expect "只建 S1-BLOCKED.md 沒 commit:照樣擋" block "$GATE" --start-segment
base_is "$S1_BASE"            # 擋下不寫入
expect "⑮ commit S1-BLOCKED.md" pass commit b2
# scripts/AGENTS.md「已知的繞過路徑」的 ④:申報檔只看檔名,這一則變紅 = gate 開始看內容或不收這個檔名了
expect "繞過④ S1-BLOCKED.md 已 commit:開下一段放行" pass "$GATE" --start-segment
# 同一段第二次先停(回頭做了一點又要停):gate 用 `--diff-filter=A`,改既有的 S1-BLOCKED.md 不算新增 ——
#   照第 3 條路「建 S1-BLOCKED.md」做會再被擋一次,所以訊息要講另建 `-BLOCKED-2.md`(2026-11-15 拋棄式 repo 實跑)
echo 2 > a/x.sh && echo doc2 > a/CLAUDE.md
expect "⑮ 回頭做 S1 的 commit" pass commit b3
echo '又停一次' >> docs/reviews/S1-BLOCKED.md
expect "⑮ 只改既有的 S1-BLOCKED.md" pass commit b4
expect "第二次先停:只改既有的 S1-BLOCKED.md 照樣擋" block "$GATE" --start-segment
said "S<段落>-BLOCKED-2.md"
echo '第二次先停' > docs/reviews/S1-BLOCKED-2.md
expect "⑮ commit S1-BLOCKED-2.md" pass commit b5
expect "第二次先停:新增 S1-BLOCKED-2.md 之後放行" pass "$GATE" --start-segment

# ⑰ **暫停旗標 dd.stopped**（2026-11-17）。`git config --local dd.stopped true` 由 scripts/dd-stop.sh on 設、off 清。
# 暫停中：pre-commit 放行並記帳（恢復後 owed_dirs 照樣追）、--start-segment 不記新起點也不查欠帳與 review 報告。
# 自己開兩個乾淨 repo（第二個有 docs/reviews/）。每一則的說明都以「⑰」開頭：做變異對照之前先 `grep -c '^✅ ⑰'` 確認這一段有跑到。
# ⚠️ 「恢復後要補 a/」那兩則靠的是暫停中第一個 commit 自動記下的起點，中間不可以手動寫起點檔（壞起點檔那一則因此放在第二個 repo）。
mkdir "$WORK/stop" && cd "$WORK/stop" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
echo root > CLAUDE.md
mkdir -p a b && echo 1 > a/x.sh && echo doc > a/CLAUDE.md && echo 1 > b/y.sh && echo doc > b/CLAUDE.md
expect "⑰ 第一個 commit" pass commit s0
S0=$(git rev-parse HEAD)

# 對照，以及三種「不算暫停」：值不是 true、只設在 global
echo 2 > a/x.sh
expect "⑰ 沒暫停：改 a/ 不補文件要擋（對照）" block commit s1
git config --local dd.stopped false
expect "⑰ dd.stopped=false 不算暫停：照樣擋" block commit s1
git config --local dd.stopped 1
expect "⑰ dd.stopped=1 不算暫停：照樣擋" block commit s1
git config --local --unset dd.stopped
printf '[dd]\n\tstopped = true\n' > "$WORK/fakeglobal-stop"
export GIT_CONFIG_GLOBAL="$WORK/fakeglobal-stop"
expect "⑰ dd.stopped 只設在 global：不算暫停，照樣擋" block commit s1
unset GIT_CONFIG_GLOBAL
if [ -e "$BASE_FILE" ]; then echo "❌ ⑰ 被擋下的 commit 不該留下起點檔"; fail=1; fi

# 暫停中：放行、講得出自己在暫停、沒有起點檔時記下這個 commit 之前的 HEAD
git config --local dd.stopped true
expect "⑰ 暫停中：改 a/ 不補文件的 commit 放行" pass commit s1
said "gate 暫停中"
base_is "$S0"
echo 3 > a/x.sh
expect "⑰ 暫停中：再一個 commit 放行" pass commit s2
base_is "$S0"                 # 起點檔已經在：不動
# 暫停中 --start-segment：這時 a/ 有欠帳，沒暫停的話會被「先補完再記新起點」擋下
expect "⑰ 暫停中 --start-segment：不擋" pass "$GATE" --start-segment
said "迴圈暫停中"
not_said "段落起點："
base_is "$S0"                 # 不記新起點

# 恢復：暫停期間改過的 a/ 要補，連沒碰 a/ 的 commit 也擋
git config --local --unset dd.stopped
echo 2 > b/y.sh && echo doc2 > b/CLAUDE.md
expect "⑰ 恢復後：只動 b/（有補文件）的 commit 被擋" block commit s3
said "a/CLAUDE.md"
said "段落起點之後有 commit 跳過檢查"
echo doc2 > a/CLAUDE.md
expect "⑰ 恢復後：補上 a/CLAUDE.md 就放行" pass commit s3
# 上一則放行是因為 a/CLAUDE.md 同批 staged；要釘住欠帳銷掉了，得再一個完全不碰 a/ 的 commit（同 ⑫③）
echo 3 > b/y.sh && echo doc3 > b/CLAUDE.md
expect "⑰ 恢復後：a/ 的欠帳已銷，只動 b/ 的 commit 放行" pass commit s4

# 第二個 repo：有 docs/reviews/ 的專案，以及起點檔內容壞掉
mkdir "$WORK/stop2" && cd "$WORK/stop2" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
mkdir -p docs/reviews && echo '格式說明' > docs/reviews/CLAUDE.md && echo root > CLAUDE.md
expect "⑰ 第二個 repo 的第一個 commit（有 docs/reviews/）" pass commit r0
expect "⑰ 第二個 repo 記起點" pass "$GATE" --start-segment
R_BASE=$(cat "$BASE_FILE")
mkdir -p a && echo 1 > a/x.sh && echo doc > a/CLAUDE.md
expect "⑰ 第二個 repo：有補文件的 commit" pass commit r1
expect "⑰ 沒暫停、上一段沒有 review 報告：--start-segment 擋（對照）" block "$GATE" --start-segment
said "上一段沒有附 review 報告"
git config --local dd.stopped true
expect "⑰ 暫停中、沒有 review 報告：--start-segment 不擋" pass "$GATE" --start-segment
said "迴圈暫停中"
base_is "$R_BASE"
# 起點檔在、內容讀不出來：放行但不覆寫（SKIP 那一支會覆寫；暫停期間每個 commit 都走這裡，覆寫等於把前面的欠帳洗掉）
echo not-a-sha > "$BASE_FILE"
echo 2 > a/x.sh
expect "⑰ 暫停中、起點檔內容壞掉：commit 放行" pass commit r2
said "沒有覆寫它"
base_is "not-a-sha"

# ⑱ **記憶檔名自動偵測與 AGENTS 模式**（2026-12-13；設計在 docs/designs/2026-12-13-agents-md-design.md 的 D1、D2）。
# 「stub」= 去掉空白行後只有一行 `@AGENTS.md` 的 CLAUDE.md。沒設 dd.docfile、根目錄 CLAUDE.md 是 stub → 記憶檔名是 AGENTS.md（AGENTS 模式），
# 這時 gate 另外查：index 有根目錄 AGENTS.md、要求記憶檔的目錄有同目錄的 stub、staged 的 CLAUDE.md 旁邊有 AGENTS.md 時不可以有 stub 以外的內容。
# 自己開三個乾淨 repo。每一則的說明都以「⑱」開頭：做變異對照之前先 `grep -c '^✅ ⑱'` 確認這一段有跑到。
newrepo18() {
  mkdir "$WORK/$1" && cd "$WORK/$1" || exit 2
  git init -q
  git config user.email ci@example.com
  git config user.name ci
  printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit
}
docfile_is() {  # $1=說明 $2=預期的檔名
  if got=$("$GATE" --docfile 2>/dev/null); then :; else got="(exit 非 0)${got}"; fi
  if [ "$got" = "$2" ]; then echo "✅ $1"; else echo "❌ ${1}：--docfile 印「${got}」，預期 ${2}"; fail=1; fi
}
undo18() { git reset -q && git checkout -q -- . && git clean -qfd; }

# 沒轉換的專案：根目錄是全文 CLAUDE.md，另外放一份 AGENTS.md 給別的工具 —— 不可以被當成 AGENTS 模式
newrepo18 ag1
echo "# 全文" > CLAUDE.md && echo "# 給別的工具" > AGENTS.md
mkdir a && echo 1 > a/x.sh && echo doc > a/CLAUDE.md
expect "⑱ 沒轉換：第一個 commit" pass commit g0
docfile_is "⑱ 沒轉換（根目錄全文 CLAUDE.md、另有 AGENTS.md）：記憶檔名是 CLAUDE.md" CLAUDE.md
echo 2 > a/x.sh && echo doc > a/AGENTS.md
expect "⑱ 沒轉換：改 a/ 只補 a/AGENTS.md 要擋" block commit g1
said "a/CLAUDE.md"
echo doc2 > a/CLAUDE.md
expect "⑱ 沒轉換：補 a/CLAUDE.md 就放行" pass commit g1

# 已轉換的專案
newrepo18 ag2
printf '@AGENTS.md\n' > CLAUDE.md && echo "# 根" > AGENTS.md
mkdir a && echo 1 > a/x.sh && echo doc > a/AGENTS.md && printf '@AGENTS.md\n' > a/CLAUDE.md
expect "⑱ 已轉換：第一個 commit" pass commit h0
docfile_is "⑱ 已轉換（根目錄 CLAUDE.md 是 stub）：記憶檔名是 AGENTS.md" AGENTS.md
echo 2 > a/x.sh
expect "⑱ 已轉換：只改 a/ 的程式要擋" block commit h1
said "a/AGENTS.md"
echo doc2 >> a/AGENTS.md
expect "⑱ 已轉換：改程式＋a/AGENTS.md、stub 已在：放行" pass commit h1
# stub 的容許寫法
printf '\n\n@AGENTS.md' > CLAUDE.md
docfile_is "⑱ stub 前面有空白行、結尾沒有換行：算 stub" AGENTS.md
printf '  @AGENTS.md  \r\n\n' > CLAUDE.md
docfile_is "⑱ stub 前後有空白、CRLF：算 stub" AGENTS.md
printf '@AGENTS.md\n多一行\n' > CLAUDE.md
docfile_is "⑱ 多一行字：不算 stub" CLAUDE.md
git checkout -q -- CLAUDE.md
# dd.docfile 有設就以它為準
git config dd.docfile GEMINI.md
docfile_is "⑱ 根目錄是 stub 但設了 dd.docfile=GEMINI.md：以設定為準" GEMINI.md
# 自己設 dd.docfile=AGENTS.md：不查 stub（既有行為）
git config dd.docfile AGENTS.md
mkdir n && echo 1 > n/y.sh && echo doc > n/AGENTS.md
expect "⑱ 自己設 dd.docfile=AGENTS.md：新目錄沒有 stub 也放行" pass commit h2
git config --unset dd.docfile
# 不帶參數（pre-commit）讀的是 index 的根目錄 CLAUDE.md：工作目錄那份被改成全文、沒 staged，這次 commit 仍照 AGENTS 模式判
echo "# 改成全文但沒有 add" > CLAUDE.md && echo 3 > a/x.sh
git add a/x.sh
expect "⑱ 根目錄 CLAUDE.md 只在工作目錄被改成全文：commit 仍照 index 判成 AGENTS 模式" block git commit -qm h2b
said "a/AGENTS.md"
undo18
# 新目錄只有 AGENTS.md、沒有 stub
mkdir m && echo 1 > m/z.sh && echo doc > m/AGENTS.md
expect "⑱ AGENTS 模式：新目錄只有 AGENTS.md、沒有 stub 要擋" block commit h3
said "m/CLAUDE.md"
said "Claude Code 靠它載入同目錄的 AGENTS.md"   # 修法那幾行才有的字（標題行也有 @AGENTS.md，拿它比釘不住修法）
printf '@AGENTS.md\n' > m/CLAUDE.md
expect "⑱ AGENTS 模式：補上 m/CLAUDE.md（stub）就放行" pass commit h3
# 內容寫進 stub
echo "內容寫錯地方" >> a/CLAUDE.md
expect "⑱ AGENTS 模式：a/CLAUDE.md 有 stub 以外的內容要擋（只改文件）" block commit h4
said "a/CLAUDE.md"
said "stub 以外的內容"
undo18
# 還沒轉換的目錄：全文 CLAUDE.md、沒有 AGENTS.md
mkdir old && echo "全文" > old/CLAUDE.md
expect "⑱ AGENTS 模式：還沒轉換的目錄（全文 CLAUDE.md、沒有 AGENTS.md）只改文件放行" pass commit h5
echo 1 > old/o.sh && echo "更多" >> old/CLAUDE.md
expect "⑱ AGENTS 模式：還沒轉換的目錄改了程式碼要擋" block commit h6
said "old/AGENTS.md"
said "old/CLAUDE.md"   # 全文的 CLAUDE.md 不算 stub：stub 那一半也要列出來
undo18
# 子目錄的 CLAUDE.md 是 symlink：不算 stub
# 連結目標故意寫成 @AGENTS.md：symlink 在 index 裡的內容就是目標字串，gate 不看 mode 的話這份會被當成 stub
rm m/CLAUDE.md && ln -s '@AGENTS.md' m/CLAUDE.md
echo 2 > m/z.sh && echo doc2 >> m/AGENTS.md
expect "⑱ AGENTS 模式：m/CLAUDE.md 是 symlink 不算 stub，要擋" block commit h7
said "m/CLAUDE.md"
# 這一則兩條路都會抓到它（碰到的檔、改碼的目錄）：只列一次
if [ "$(grep -c "m/CLAUDE.md" "$OUT")" = 1 ]; then echo "✅ ⑱ 同一份 CLAUDE.md 只列一次"; else echo "❌ ⑱ 同一份 CLAUDE.md 只列一次：列了 $(grep -c "m/CLAUDE.md" "$OUT") 次"; fail=1; fi
undo18
# 下面幾則都沒有改程式碼：stub 被拿掉、被換掉，或 AGENTS.md 沒有 stub
git rm -q a/CLAUDE.md
expect "⑱ AGENTS 模式：只刪 a/CLAUDE.md（沒改程式碼）要擋" block git commit -qm h8
said "a/CLAUDE.md"
said "Claude Code 靠它載入同目錄的 AGENTS.md"
undo18
rm a/CLAUDE.md && ln -s '@AGENTS.md' a/CLAUDE.md
expect "⑱ AGENTS 模式：只把 a/CLAUDE.md 換成 symlink（沒改程式碼）要擋" block commit h9
said "a/CLAUDE.md"
said "不是一般檔"
undo18
mkdir docs18 && echo doc > docs18/AGENTS.md
expect "⑱ AGENTS 模式：只有文件的新目錄，AGENTS.md 沒有 stub 要擋" block commit h10
said "docs18/CLAUDE.md"
undo18
printf '\357\273\277@AGENTS.md\n' > CLAUDE.md
docfile_is "⑱ 開頭帶 BOM：不算 stub" CLAUDE.md
git checkout -q -- CLAUDE.md
# 根目錄的 stub 被寫進內容、被刪掉：不可以靜靜退回認 CLAUDE.md
echo "規則寫錯地方" >> CLAUDE.md
expect "⑱ 根目錄 stub 被寫進內容、AGENTS.md 還在：要擋" block commit h11
said "根目錄的 CLAUDE.md 不再是一行 @AGENTS.md"
undo18
git rm -q CLAUDE.md
expect "⑱ 根目錄 stub 被刪掉、AGENTS.md 還在：要擋" block git commit -qm h12
said "根目錄的 CLAUDE.md 不再是一行 @AGENTS.md"
undo18
# 取消轉換：根目錄改回全文，AGENTS.md 同一個 commit 拿掉
git rm -q AGENTS.md && echo "# 改回全文" > CLAUDE.md
expect "⑱ 取消轉換（根目錄改回全文、AGENTS.md 一起 git rm）：放行" pass commit h13
docfile_is "⑱ 取消轉換之後：記憶檔名是 CLAUDE.md" CLAUDE.md

# 根目錄是 stub 但 AGENTS.md 不在 index
newrepo18 ag3
printf '@AGENTS.md\n' > CLAUDE.md && echo readme > README.md
docfile_is "⑱ 根目錄是 stub、沒有 AGENTS.md：記憶檔名仍是 AGENTS.md" AGENTS.md
expect "⑱ 根目錄是 stub、沒有 AGENTS.md：commit 要擋" block commit k0
said "根目錄的 AGENTS.md"
echo "# 根" > AGENTS.md
git reset -q 2>/dev/null || true
git add CLAUDE.md README.md
expect "⑱ stub 已 staged、AGENTS.md 在工作目錄但沒追蹤：commit 要擋" block git commit -qm k0
said "根目錄的 AGENTS.md"
expect "⑱ AGENTS.md 一起 staged：放行" pass commit k0

# ⑯ **根目錄 AGENTS.md 大小上限**（2026-11-16）。被測的是 scripts/githooks/ 的 pre-commit 與 claude-md-size.sh
#   （本 repo 自用、不部署；兩種跑法各擋什麼、已知繞得過的路在 scripts/githooks/AGENTS.md）。
# 拋棄式 repo 照這個 repo 的配置：scripts/githooks/ 放 hook 與大小檢查、scripts/check-claude-md.sh 放 gate、
#   core.hooksPath 指到 scripts/githooks。沒寫「直接跑」的都是真的 git commit，經過 pre-commit（大小檢查 → gate）。
# 代號 A–R 的清單在 tests/AGENTS.md（test-gate.sh 那一列）；scripts/githooks/AGENTS.md「情境與變異對照」那張表用同一組代號。
# 上限用小數字、tag 用 v0.0.N。
# ⚠️ 情境一路接下去（後面的靠前面留下的 HEAD、tag、上限檔）：變異版讓前面一則該擋的放行，後面會跟著紅，
#   那些連鎖不算那個變異自己的證據。
# ⚠️ E 的「下一個 commit…放行」是發版前的已知缺口、N 的「只 commit 別的檔」是 git 本來的行為，兩則都是特性測試：
#   變紅 = 行為變了，回頭改 scripts/githooks/AGENTS.md 講它們的那幾句。
mkdir "$WORK/size" && cd "$WORK/size" || exit 2
git init -q
git config user.email ci@example.com
git config user.name ci
mkdir -p scripts/githooks
cp "$HOOK" scripts/githooks/pre-commit
cp "$SIZE_CHECK" scripts/githooks/claude-md-size.sh
cp "$GATE" scripts/check-claude-md.sh
chmod +x scripts/githooks/pre-commit scripts/githooks/claude-md-size.sh scripts/check-claude-md.sh
echo doc > scripts/CLAUDE.md
echo doc > scripts/githooks/CLAUDE.md
git config core.hooksPath scripts/githooks
LIM=scripts/githooks/claude-md-max-bytes
CHK=scripts/githooks/claude-md-size.sh
mk() { head -c "$1" /dev/zero | tr '\0' 'x' > AGENTS.md; }     # 剛好 $1 bytes
lim() { printf '# 說明\n%s\n' "$1" > "$LIM"; }

# A 找不到上限檔：擋（fail-closed）
mk 50
expect "⑯ A 還沒有任何 commit、沒有上限檔，第一個 commit 帶根目錄 AGENTS.md：擋" block commit a1
said "找不到上限檔 scripts/githooks/claude-md-max-bytes（還沒有 v* tag）"
git rm -q --cached AGENTS.md
expect "⑯ A 第一個 commit 不帶 AGENTS.md：放行" pass git commit -qm a2
# 後面的情境都接在這個 commit 上：建不起來就直接講（裸跑的話 set -e 會靜靜結束，看起來像只紅了前面幾則）
C0=$(git rev-parse -q --verify HEAD) || { echo "❌ ⑯ 第一個 commit 沒建起來，A 之後的情境沒有跑"; exit 1; }
expect "⑯ A 有 HEAD 了、還是沒有上限檔，新增 AGENTS.md：擋" block commit a3
said "找不到上限檔"
expect "⑯ A 直接跑：哪裡都沒有上限檔，不通過" block "$CHK"
said "找不到上限檔 scripts/githooks/claude-md-max-bytes（還沒有 v* tag）"

# B 加進上限檔的那個 commit 自己過得去（HEAD 還沒有上限檔，讀 index）
lim 100
expect "⑯ B 上限檔 100 與 AGENTS.md 50 同一個 commit：放行" pass commit b1
said "根目錄 AGENTS.md 0 → 50 bytes，上限 100（取自 index：還沒有 v* tag）"
expect "⑯ B 直接跑（不帶參數）：通過" pass "$CHK"
said "✅ 根目錄 AGENTS.md 50 bytes，上限 100（取自工作目錄：還沒有 v* tag）"

# C 超過上限
mk 150
expect "⑯ C AGENTS.md 變 150：擋" block commit c1
said "根目錄 AGENTS.md 50 → 150 bytes，上限 100（取自 HEAD：還沒有 v* tag）"
said "先問使用者"

# D 最新的 tag 還沒有上限檔
git tag v0.0.0 "$C0"
expect "⑯ D 最新的 tag 還沒有上限檔，AGENTS.md 變 150：擋" block commit d1
said "（取自 HEAD：v0.0.0 還沒有這個檔，發下一版之後改以 tag 為準）"
expect "⑯ D 直接跑：工作目錄 150 超過 100" block "$CHK"
said "❌ 根目錄 AGENTS.md 150 bytes，超過上限 100（取自工作目錄：v0.0.0 還沒有這個檔，發下一版之後改以 tag 為準）"

# E 發版前：同一個 commit 調高沒有用；分兩個 commit 過得去（已知缺口）
lim 200
expect "⑯ E 同一個 commit 調高上限檔並讓 AGENTS.md 變 150：擋" block commit e1
said "上限 100（取自 HEAD"
git reset -q
git add "$LIM"
expect "⑯ E 只 commit 上限檔 200：放行，大小檢查不印" pass git commit -qm e2
not_said "根目錄 AGENTS.md"
expect "⑯ E 下一個 commit AGENTS.md 才變 150：放行（發版前的已知缺口）" pass commit e3
said "根目錄 AGENTS.md 50 → 150 bytes，上限 200（取自 HEAD：v0.0.0 還沒有這個檔"

# F、G 有帶上限檔的 tag 之後：調高要等下一個 tag
git tag v0.0.1
lim 300
mk 250
expect "⑯ F 同一個 commit 調高上限檔並讓 AGENTS.md 變 250：擋" block commit f1
said "根目錄 AGENTS.md 150 → 250 bytes，上限 200（取自 v0.0.1）"
git reset -q
git add "$LIM"
expect "⑯ G 只 commit 上限檔 300：放行，大小檢查不印" pass git commit -qm g1
not_said "根目錄 AGENTS.md"
expect "⑯ G 下一個 commit AGENTS.md 變 250：照擋（上限還是 v0.0.1 的 200）" block commit g2
said "上限 200（取自 v0.0.1）"

# H 邊界
git tag v0.0.2
mk 300
expect "⑯ H AGENTS.md 剛好 300：放行" pass commit h1
said "根目錄 AGENTS.md 150 → 300 bytes，上限 300（取自 v0.0.2）"
expect "⑯ H 直接跑：剛好 300 通過" pass "$CHK"
said "✅ 根目錄 AGENTS.md 300 bytes，上限 300（取自 v0.0.2）"
mk 301
expect "⑯ H 301：擋" block commit h2
git reset -q
mk 300

# I 最新的 tag 照版本號排，不照字典序
lim 400
git add "$LIM"
expect "⑯ I 只 commit 上限檔 400" pass git commit -qm i1
git tag v0.0.10
mk 350
expect "⑯ I 最新的 tag 是 v0.0.10 不是 v0.0.2，AGENTS.md 變 350：放行" pass commit i2
said "根目錄 AGENTS.md 300 → 350 bytes，上限 400（取自 v0.0.10）"

# J tag 有上限檔時，index 裡刪掉它也沒用
git rm -q --cached "$LIM"
mk 450
git add AGENTS.md
expect "⑯ J index 裡刪掉上限檔、AGENTS.md 變 450：照 tag 的 400 擋" block git commit -qm j1
said "上限 400（取自 v0.0.10）"
git reset -q
mk 350

# K 已經超過上限（上限被調低）時：變小放行、再變大才擋；直接跑一律不通過
lim 120
git add "$LIM"
expect "⑯ K 只 commit 上限檔 120" pass git commit -qm k1
git tag v0.0.12
mk 340
expect "⑯ K 超過上限但變小（350 → 340）：放行，大小檢查不印" pass commit k2
not_said "根目錄 AGENTS.md"
mk 345
expect "⑯ K 超過上限又變大（340 → 345）：擋" block commit k3
said "根目錄 AGENTS.md 340 → 345 bytes，上限 120（取自 v0.0.12）"
git reset -q
mk 340
expect "⑯ K 直接跑：340 超過 120" block "$CHK"
said "❌ 根目錄 AGENTS.md 340 bytes，超過上限 120（取自 v0.0.12）"

# L --staged 看的是 index，不是工作目錄
mk 330
git add AGENTS.md
mk 500
expect "⑯ L index 是變小的（330）、工作目錄更大（500）：放行" pass git commit -qm l1
mk 335
git add AGENTS.md
mk 100
expect "⑯ L index 是變大的（335）、工作目錄改回小的（100）：擋" block git commit -qm l2
said "根目錄 AGENTS.md 330 → 335 bytes"
git reset -q
mk 330

# M SKIP_DOC_CHECK=1 只跳過 gate
mk 336
expect "⑯ M SKIP_DOC_CHECK=1 不跳過大小上限" block skip_commit m1
said "根目錄 AGENTS.md 330 → 336 bytes"
git reset -q
mk 330

# N git commit -a 與指定路徑的 commit：hook 看到的是要 commit 的那一版
mk 337
expect "⑯ N git commit -am 讓它變大：擋" block git commit -qam n1
said "根目錄 AGENTS.md 330 → 337 bytes"
expect "⑯ N 指定路徑 commit AGENTS.md 讓它變大：擋" block git commit -qm n2 AGENTS.md
said "根目錄 AGENTS.md 330 → 337 bytes"
git add AGENTS.md
echo other > other.txt
git add other.txt
expect "⑯ N 變大的 AGENTS.md 已 add、指定路徑只 commit 別的檔：放行" pass git commit -qm n3 other.txt
not_said "根目錄 AGENTS.md"
if [ "$(git diff --cached --name-only)" = "AGENTS.md" ]; then echo "✅ ⑯ N AGENTS.md 還留在 index、沒被 commit"; else echo "❌ ⑯ N AGENTS.md 還留在 index、沒被 commit：預期 index 只剩 AGENTS.md，實際 $(git diff --cached --name-only | tr '\n' ' ')"; fail=1; fi
git reset -q
mk 330

# O 不帶參數的模式（CI 用）
mk 100
expect "⑯ O AGENTS.md 縮到 100 並 commit" pass commit o1
expect "⑯ O 直接跑：通過" pass "$CHK"
said "✅ 根目錄 AGENTS.md 100 bytes，上限 120（取自 v0.0.12）"
not_said "發下一版之後才生效"
expect "⑯ O 從子目錄直接跑：量的還是根目錄那一份" pass sh -c 'cd scripts && githooks/claude-md-size.sh'
said "✅ 根目錄 AGENTS.md 100 bytes，上限 120（取自 v0.0.12）"
mv AGENTS.md AGENTS.md.bak
expect "⑯ O 直接跑：工作目錄沒有 AGENTS.md，不通過" block "$CHK"
said "找不到 AGENTS.md"
mv AGENTS.md.bak AGENTS.md
lim 999
expect "⑯ O 工作目錄的上限檔改成 999：通過，多印一行" pass "$CHK"
said "工作目錄的上限檔寫 999，發下一版之後才生效"
echo abc > "$LIM"
expect "⑯ O 工作目錄的上限檔不是整數：不通過" block "$CHK"
said "不存在或內容不合法"
printf '100\n200\n' > "$LIM"
expect "⑯ O 工作目錄的上限檔有兩行數字：不通過" block "$CHK"
said "不存在或內容不合法"
printf '%s\n' 123456789012345678901234567890 > "$LIM"
expect "⑯ O 工作目錄的上限檔 30 位數：不通過" block "$CHK"
said "不存在或內容不合法"
rm "$LIM"
expect "⑯ O 工作目錄沒有上限檔：不通過" block "$CHK"
said "不存在或內容不合法"
lim 120

# P 最新 tag 的上限檔不合法：變大的 commit 一律擋（fail-closed），別的 commit 不受影響
echo abc > "$LIM"
git add "$LIM"
expect "⑯ P 只 commit 不合法的上限檔（hook 不查上限檔本身）" pass git commit -qm p1
git tag v0.0.13
mk 101
expect "⑯ P 最新 tag 的上限檔不合法，AGENTS.md 變大：擋" block commit p2
said "上限檔內容不合法（取自 v0.0.13）"
git reset -q
mk 100
echo x > other.txt
expect "⑯ P 同一個狀態只改別的檔：放行" pass commit p3
expect "⑯ P 直接跑：不通過" block "$CHK"
said "上限檔內容不合法（取自 v0.0.13）"

# Q 大小檢查過了之後 gate 還是有跑到
echo 'echo hi' > scripts/x.sh
git add scripts/x.sh
expect "⑯ Q 改 scripts/ 的程式碼、沒附 scripts/CLAUDE.md：gate 擋" block git commit -qm q1
said "gate：commit 已擋下"
git reset -q
rm scripts/x.sh

# R 不認得的參數
rc=0
"$CHK" --bogus > "$OUT" 2>&1 || rc=$?
if [ "$rc" = 2 ]; then echo "✅ ⑯ R 不認得的參數（exit 2）"; else echo "❌ ⑯ R 不認得的參數（exit 2）：預期 exit 2，實際 exit ${rc}"; sed 's/^/    /' "$OUT"; fail=1; fi

exit $fail

