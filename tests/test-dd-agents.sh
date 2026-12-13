#!/bin/bash
# /dd-agents 的本體（scripts/dd-agents-md.sh）的情境測試：把專案的 CLAUDE.md 轉成「內容放 AGENTS.md、同目錄留一行 @AGENTS.md 的 CLAUDE.md」。
# CI 會在 ubuntu（bash 5）與 macOS（/bin/bash 3.2）各跑一次（.github/workflows/ci.yml）。
#
# 用法：tests/test-dd-agents.sh [dd-agents-md.sh 路徑] [gate 路徑]
# 都不給就取 repo 裡的 scripts/dd-agents-md.sh 與 scripts/check-claude-md.sh。兩支會被複製到暫存目錄的同一層
# （dd-agents-md.sh 找的是「跟自己同目錄」的 gate），拋棄式 repo 的 pre-commit 掛的也是那份 gate。
# 給別的路徑可以做變異測試：複製一份改壞一行，確認這裡會出現 ❌（變異對照見 scripts/CLAUDE.md）。
#
# 每個情境自己開一個乾淨的 repo（`newrepo`），互不相依。代號 A1–A12 對應設計文件
# docs/designs/2026-12-13-agents-md-design.md 的測試清單 T-A1–T-A12。
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC_CONV="${1:-$ROOT/scripts/dd-agents-md.sh}"
case "$SRC_CONV" in /*) ;; *) SRC_CONV="$PWD/$SRC_CONV" ;; esac
SRC_GATE="${2:-$ROOT/scripts/check-claude-md.sh}"
case "$SRC_GATE" in /*) ;; *) SRC_GATE="$PWD/$SRC_GATE" ;; esac
for f in "$SRC_CONV" "$SRC_GATE"; do
  [ -f "$f" ] || { echo "❌ 找不到 ${f}"; exit 2; }
done
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/out"
mkdir "$WORK/bin" "$WORK/bin-nogate"
cp "$SRC_CONV" "$WORK/bin/dd-agents-md.sh"
cp "$SRC_GATE" "$WORK/bin/check-claude-md.sh"
cp "$SRC_CONV" "$WORK/bin-nogate/dd-agents-md.sh"
chmod +x "$WORK/bin/dd-agents-md.sh" "$WORK/bin/check-claude-md.sh" "$WORK/bin-nogate/dd-agents-md.sh"
CONV="$WORK/bin/dd-agents-md.sh"
GATE="$WORK/bin/check-claude-md.sh"
printf '@AGENTS.md\n' > "$WORK/stub"
fail=0

ng() { echo "❌ $*"; fail=1; }
ok() { echo "✅ $*"; }
newrepo() {  # $1=目錄名（在 $WORK 底下）。建好、掛上 gate，cd 進去；還沒有 commit
  mkdir -p "$WORK/$1" && cd "$WORK/$1" || exit 2
  git init -q
  git config user.email ci@example.com
  git config user.name ci
  printf '#!/bin/sh\nexec "%s"\n' "$GATE" > .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit
}
# $1=說明 $2=預期 exit code 其餘=整條指令；輸出（stdout+stderr）留在 $OUT
run() {
  desc="$1"; want="$2"; shift 2
  set +e; "$@" > "$OUT" 2>&1; got=$?; set -e
  # 同 test-gate.sh：bash 3.2 不支援的寫法常常只印一行錯誤、結果照舊，輸出裡有 shell 錯誤就算失敗
  if grep -qE 'bad substitution|syntax error|command not found|invalid option|unbound variable|: line [0-9]+: ' "$OUT"; then
    ng "${desc}：輸出裡有 shell 錯誤"; sed 's/^/    /' "$OUT"; return
  fi
  if [ "$got" = "$want" ]; then ok "$desc"; else ng "${desc}：預期 exit ${want}，實際 exit ${got}"; sed 's/^/    /' "$OUT"; fi
}
# ⚠️ said／not_said 的字串不可以用 - 開頭（會被當成 grep 的選項，見 tests/CLAUDE.md）
said() { grep -qF "$1" "$OUT" || { ng "輸出沒提到：$1"; sed 's/^/    /' "$OUT"; }; }
not_said() { if grep -qF "$1" "$OUT"; then ng "輸出不該提到：$1"; sed 's/^/    /' "$OUT"; fi; }
ck() {  # $1=說明 其餘=要成立的指令
  desc="$1"; shift
  if "$@" > /dev/null 2>&1; then ok "$desc"; else ng "$desc"; fi
}
same() { cmp -s "$1" "$2"; }
is_stub_file() { [ -f "$1" ] && [ ! -L "$1" ] && cmp -s "$1" "$WORK/stub"; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
staged() { git -c core.quotePath=false diff --cached --name-only | grep -qxF "$1"; }
clean() { [ -z "$(git status --porcelain)" ]; }
# 整個 repo 的指紋：index、狀態、工作目錄每個檔的內容與 symlink 的目標。「任何檔都沒被改」就是前後兩次相同
fp() {
  { git status --porcelain; git ls-files -s
    find . -path ./.git -prune -o \( -type f -o -type l \) -print | LC_ALL=C sort | while IFS= read -r p; do
      if [ -L "$p" ]; then echo "L $p -> $(readlink "$p")"; else echo "F $p $(cksum < "$p")"; fi
    done; } | cksum
}
untouched() { [ "$(fp)" = "$1" ]; }
commit() { git add -A && git commit -qm "$1"; }

# A1 三層 CLAUDE.md
newrepo a1
echo "# 根" > CLAUDE.md
mkdir -p a/b && echo "# a 層" > a/CLAUDE.md && echo "# b 層" > a/b/CLAUDE.md && echo 1 > a/x.sh
commit init
mkdir "$WORK/a1-orig" && cp CLAUDE.md "$WORK/a1-orig/root" && cp a/CLAUDE.md "$WORK/a1-orig/a" && cp a/b/CLAUDE.md "$WORK/a1-orig/b"
echo "# 還沒追蹤" > a/b/u.md && mkdir u && echo "# 未追蹤的一層" > u/CLAUDE.md
run "A1 三層 CLAUDE.md：--apply exit 0" 0 "$CONV" --apply
said "都已 git add"   # commands/dd-agents.md 步驟 5 靠「轉好」「都已 git add」判成功
said "✅ 轉好 4 份"
ck "A1 根目錄 AGENTS.md 內容等於原本的 CLAUDE.md" same AGENTS.md "$WORK/a1-orig/root"
ck "A1 a/AGENTS.md 內容等於原本的 CLAUDE.md" same a/AGENTS.md "$WORK/a1-orig/a"
ck "A1 a/b/AGENTS.md 內容等於原本的 CLAUDE.md" same a/b/AGENTS.md "$WORK/a1-orig/b"
ck "A1 根目錄 CLAUDE.md 是 stub" is_stub_file CLAUDE.md
ck "A1 a/CLAUDE.md 是 stub" is_stub_file a/CLAUDE.md
ck "A1 a/b/CLAUDE.md 是 stub" is_stub_file a/b/CLAUDE.md
for p in CLAUDE.md AGENTS.md a/CLAUDE.md a/AGENTS.md a/b/CLAUDE.md a/b/AGENTS.md u/CLAUDE.md u/AGENTS.md; do
  ck "A1 ${p} 已 staged" staged "$p"
done
ck "A1 未追蹤的那一層也轉了：u/CLAUDE.md 是 stub" is_stub_file u/CLAUDE.md
ck "A1 沒有順手 add 別的未追蹤檔" test -z "$(git diff --cached --name-only | grep -xF a/b/u.md || true)"
ck "A1 沒有自己 commit" test "$(git rev-list --count HEAD)" = 1
ck "A1 轉完 gate 認的檔名是 AGENTS.md" test "$("$GATE" --docfile)" = AGENTS.md
rm a/b/u.md
run "A1 轉換的 commit 過得了 gate" 0 git commit -qm "chore: 記憶檔改成 AGENTS.md"
# 步驟 5 的情境：轉完之後 gate 照 AGENTS.md 管
echo 2 > a/x.sh && echo "更新" >> a/AGENTS.md
run "A1 轉完：改程式＋同目錄 AGENTS.md 的 commit 放行" 0 commit c2
echo 3 > a/x.sh
run "A1 轉完：只改程式的 commit 被擋" 1 commit c3
said "a/AGENTS.md"
git reset -q && git checkout -q -- a/x.sh

# A2 重跑
run "A2 重跑 --apply：exit 0" 0 "$CONV" --apply
said "沒有要轉的"
ck "A2 重跑之後工作區是乾淨的" clean

# A3 --plan 不改檔
newrepo a3
echo "# 根（提到 CLAUDE.md 一次）" > CLAUDE.md && mkdir a && echo "# a" > a/CLAUDE.md
commit init
F=$(fp)
run "A3 --plan：exit 0" 0 "$CONV" --plan
ck "A3 --plan 之後任何檔都沒被改" untouched "$F"
said "a/CLAUDE.md"
said "還沒改任何檔"
said "  CLAUDE.md：1 行"   # 內文提到 CLAUDE.md 的行數；a/CLAUDE.md 沒提到，不列
not_said "a/CLAUDE.md：1 行"
echo 改 >> a/CLAUDE.md
F=$(fp)
run "A3 工作區不乾淨時 --plan 照樣列清單：exit 0" 0 "$CONV" --plan
said "現在跑 --apply 會被拒絕"   # commands/dd-agents.md 步驟 3 靠這句停下
ck "A3 工作區不乾淨的 --plan 之後任何檔都沒被改" untouched "$F"
git checkout -q -- a/CLAUDE.md
run "A3 --apply：exit 0" 0 "$CONV" --apply
said "  AGENTS.md：1 行"   # 轉完之後那份清單列的是搬過去的檔名

# A4 已有內容不同的 AGENTS.md
newrepo a4
echo "# 根" > CLAUDE.md && mkdir a && echo "# a" > a/CLAUDE.md && echo "# 別的內容" > a/AGENTS.md
commit init
F=$(fp)
run "A4 已有內容不同的 AGENTS.md：--apply exit 4" 4 "$CONV" --apply
ck "A4 任何檔都沒被改（根目錄也沒轉）" untouched "$F"
said "a/AGENTS.md"
run "A4 --plan 也 exit 4" 4 "$CONV" --plan
ck "A4 --plan 之後任何檔都沒被改" untouched "$F"

# A5 已有內容相同的 AGENTS.md
newrepo a5
echo "# 根" > CLAUDE.md && mkdir a && echo "# a" > a/CLAUDE.md && cp a/CLAUDE.md a/AGENTS.md
commit init
cp a/AGENTS.md "$WORK/a5-agents"
run "A5 已有內容相同的 AGENTS.md：--apply exit 0" 0 "$CONV" --apply
said "只補 stub 的（同目錄已有內容相同的 AGENTS.md）：1 份"
ck "A5 a/CLAUDE.md 已 staged" staged a/CLAUDE.md
ck "A5 a/CLAUDE.md 是 stub" is_stub_file a/CLAUDE.md
ck "A5 a/AGENTS.md 沒變" same a/AGENTS.md "$WORK/a5-agents"
run "A5 commit 過得了 gate" 0 git commit -qm conv

# A6 symlink
newrepo a6
echo "# 根" > CLAUDE.md && mkdir s t && echo "# 真的檔" > t/real.md && ln -s ../t/real.md s/CLAUDE.md
commit init
F=$(fp)
run "A6 有一份 CLAUDE.md 是 symlink：--apply exit 4" 4 "$CONV" --apply
ck "A6 任何檔都沒被改" untouched "$F"
said "s/CLAUDE.md"
said "symlink"
run "A6 用 --exclude 排除它：exit 0" 0 "$CONV" --apply --exclude s
ck "A6 根目錄轉了" is_stub_file CLAUDE.md
ck "A6 s/CLAUDE.md 還是 symlink" test -L s/CLAUDE.md
ck "A6 沒有多出 s/AGENTS.md" absent s/AGENTS.md

# A7 CLAUDE.local.md 與被 ignore 的 CLAUDE.md
newrepo a7
echo "# 根" > CLAUDE.md && printf 'ig/\nCLAUDE.local.md\n' > .gitignore
commit init
mkdir ig && echo "# 被 ignore" > ig/CLAUDE.md && echo "# 本機" > CLAUDE.local.md
cp ig/CLAUDE.md "$WORK/a7-ig" && cp CLAUDE.local.md "$WORK/a7-local"
run "A7 --apply exit 0" 0 "$CONV" --apply
ck "A7 被 ignore 的 CLAUDE.md 沒變" same ig/CLAUDE.md "$WORK/a7-ig"
ck "A7 沒有多出 ig/AGENTS.md" absent ig/AGENTS.md
ck "A7 CLAUDE.local.md 沒變" same CLAUDE.local.md "$WORK/a7-local"
ck "A7 沒有多出 AGENTS.local.md" absent AGENTS.local.md
ck "A7 根目錄照樣轉了" is_stub_file CLAUDE.md
# 對照：CLAUDE.local.md 沒被 ignore（上面那個 repo 的被 .gitignore 擋在清單外，釘不住檔名比對）
newrepo a7b
echo "# 根" > CLAUDE.md
commit init
echo "# 本機" > CLAUDE.local.md && mkdir n && echo "# 別的檔名" > n/MY-CLAUDE.md
cp CLAUDE.local.md "$WORK/a7b-local" && cp n/MY-CLAUDE.md "$WORK/a7b-my"
run "A7 沒被 ignore 的 CLAUDE.local.md：--apply exit 0" 0 "$CONV" --apply
ck "A7 沒被 ignore 的 CLAUDE.local.md 沒變" same CLAUDE.local.md "$WORK/a7b-local"
ck "A7 沒有多出 AGENTS.local.md（沒被 ignore 的那個 repo）" absent AGENTS.local.md
ck "A7 檔名只是結尾像的（MY-CLAUDE.md）沒變" same n/MY-CLAUDE.md "$WORK/a7b-my"
ck "A7 CLAUDE.local.md 沒被 git add" test -z "$(git diff --cached --name-only | grep -F local || true)"

# A8 各種拒絕
newrepo a8
echo "# 根" > CLAUDE.md && echo 1 > x.sh
commit init
echo 2 > x.sh
F=$(fp)
run "A8 工作區有沒 commit 的改動：--apply exit 3" 3 "$CONV" --apply
ck "A8 工作區不乾淨：任何檔都沒被改" untouched "$F"
said "x.sh"
git checkout -q -- x.sh
# staged 的是文件不是程式碼：gate 不帶參數會放行，所以擋下它的只有工作區檢查看 index 的那一半
echo 改 >> CLAUDE.md && git add CLAUDE.md
F=$(fp)
run "A8 改動已經 staged（工作目錄與 index 相同）：--apply 照樣 exit 3" 3 "$CONV" --apply
ck "A8 只有 staged 的改動：任何檔都沒被改" untouched "$F"
said "工作區有還沒 commit 的改動"
git reset -q && git checkout -q -- CLAUDE.md
git config dd.docfile GEMINI.md
F=$(fp)
run "A8 設了 dd.docfile：--apply exit 3" 3 "$CONV" --apply
ck "A8 設了 dd.docfile：任何檔都沒被改" untouched "$F"
said "dd.docfile"
run "A8 設了 dd.docfile：--plan 也 exit 3" 3 "$CONV" --plan
git config --unset dd.docfile
run "A8 沒給 --plan 或 --apply：exit 2" 2 "$CONV"
run "A8 兩個都給：exit 2" 2 "$CONV" --plan --apply
run "A8 --exclude 後面沒有值：exit 2" 2 "$CONV" --apply --exclude
run "A8 不認得的參數：exit 2" 2 "$CONV" --apply --force
ck "A8 用法錯：任何檔都沒被改" untouched "$F"
mkdir "$WORK/nogit" && cd "$WORK/nogit" || exit 2
run "A8 不在 git repo：exit 1" 1 "$CONV" --apply
said "不在 git repo"

# A9 路徑含空白與中文
newrepo a9
echo "# 根" > CLAUDE.md && mkdir -p "中 文/子 層" && echo "# 中文層" > "中 文/CLAUDE.md" && echo "# 子層" > "中 文/子 層/CLAUDE.md"
commit init
cp "中 文/子 層/CLAUDE.md" "$WORK/a9-orig"
run "A9 路徑含空白與中文：--apply exit 0" 0 "$CONV" --apply
ck "A9 中 文/CLAUDE.md 是 stub" is_stub_file "中 文/CLAUDE.md"
ck "A9 中 文/子 層/AGENTS.md 內容等於原本的" same "中 文/子 層/AGENTS.md" "$WORK/a9-orig"
ck "A9 中 文/子 層/CLAUDE.md 已 staged" staged "中 文/子 層/CLAUDE.md"
run "A9 commit 過得了 gate" 0 git commit -qm conv

# A10 --exclude
newrepo a10
echo "# 根" > CLAUDE.md && mkdir -p docs/m/x docs/m2 && echo "# 凍結" > docs/m/x/CLAUDE.md && echo "# 別的目錄" > docs/m2/CLAUDE.md
commit init
cp docs/m/x/CLAUDE.md "$WORK/a10-orig"
run "A10 --plan --exclude docs/m：exit 0" 0 "$CONV" --plan --exclude docs/m
ck "A10 排除的那一組列出 docs/m/x/CLAUDE.md" test -n "$(sed -n '/排除/,$p' "$OUT" | grep -F 'docs/m/x/CLAUDE.md')"
ck "A10 要轉的那一組沒有 docs/m/x/CLAUDE.md" test -z "$(sed -n '/要轉/,/排除/p' "$OUT" | grep -F 'docs/m/x/CLAUDE.md')"
run "A10 --apply --exclude docs/m/（結尾帶斜線也可以）：exit 0" 0 "$CONV" --apply --exclude docs/m/
ck "A10 被排除的沒變" same docs/m/x/CLAUDE.md "$WORK/a10-orig"
ck "A10 沒有多出 docs/m/x/AGENTS.md" absent docs/m/x/AGENTS.md
ck "A10 前綴不會誤中 docs/m2：它轉了" is_stub_file docs/m2/CLAUDE.md
run "A10 commit 過得了 gate（被排除的目錄是還沒轉換的目錄）" 0 git commit -qm conv

# A11 中斷之後重跑：某目錄已是 AGENTS.md、沒有 CLAUDE.md
newrepo a11
echo "# 根" > CLAUDE.md && mkdir k j && echo "# k 的內容" > k/AGENTS.md && echo "# j" > j/CLAUDE.md
commit init
cp k/AGENTS.md "$WORK/a11-k"
run "A11 --plan 另列一組要補 stub 的" 0 "$CONV" --plan
said "k/CLAUDE.md"
run "A11 --plan --exclude k：缺 stub 的那一份也排除" 0 "$CONV" --plan --exclude k
not_said "k/CLAUDE.md"
run "A11 --apply：exit 0" 0 "$CONV" --apply
ck "A11 k/CLAUDE.md 補上 stub" is_stub_file k/CLAUDE.md
ck "A11 k/CLAUDE.md 已 staged" staged k/CLAUDE.md
ck "A11 k/AGENTS.md 沒變" same k/AGENTS.md "$WORK/a11-k"
ck "A11 其餘照轉" is_stub_file j/CLAUDE.md
run "A11 commit 過得了 gate" 0 git commit -qm conv

# A12 欠帳、gate 缺席、暫停中
newrepo a12
echo "# 根" > CLAUDE.md && mkdir a && echo "# a" > a/CLAUDE.md && echo 1 > a/x.sh
commit init
"$GATE" --start-segment > /dev/null
echo 2 > a/x.sh
git add -A && SKIP_DOC_CHECK=1 git commit -qm skip > /dev/null
F=$(fp)
run "A12 有 SKIP 欠下還沒補的記憶檔：--apply exit 3" 3 "$CONV" --apply
ck "A12 有欠帳：任何檔都沒被改" untouched "$F"
said "gate 的欠帳檢查（這次沒有 commit 被擋）"
said "未同步更新"   # gate 自己印的字：欠帳清單有原樣轉印出來
said "先補完"
# 環境留著 SKIP_DOC_CHECK=1 時 gate 會直接放行：轉換腳本要自己把它清掉再問
run "A12 有欠帳、環境留著 SKIP_DOC_CHECK=1：照樣 exit 3" 3 env SKIP_DOC_CHECK=1 "$CONV" --apply
ck "A12 環境留著 SKIP_DOC_CHECK=1：任何檔都沒被改" untouched "$F"
echo "補" >> a/CLAUDE.md
run "A12 補上欠的記憶檔：commit 放行" 0 commit pay
F=$(fp)
run "A12 gate 不在同目錄：--apply exit 3" 3 "$WORK/bin-nogate/dd-agents-md.sh" --apply
ck "A12 gate 不在：任何檔都沒被改" untouched "$F"
said "check-claude-md.sh"
newrepo a12s
echo "# 根" > CLAUDE.md
commit init
git config --local dd.stopped true
BASE_FILE="$(git rev-parse --git-path dd-segment-base)"
F=$(fp)
run "A12 迴圈暫停中：--apply exit 3" 3 "$CONV" --apply
ck "A12 暫停中：任何檔都沒被改" untouched "$F"
ck "A12 暫停中：起點檔沒被建立" absent "$BASE_FILE"
said "dd-stop off"

# A13 做到一半失敗（設計文件的清單沒有這一則）：z/ 不能寫，git mv 在那裡失敗。已經轉好的留著、根目錄那份排最後所以還沒轉
newrepo a13
echo "# 根" > CLAUDE.md && mkdir a z && echo "# a" > a/CLAUDE.md && echo "# z" > z/CLAUDE.md
commit init
cp CLAUDE.md "$WORK/a13-root"
if [ "$(id -u)" = 0 ]; then
  ok "A13 做到一半失敗的情境沒跑（root 寫得進唯讀目錄）"
else
  chmod 555 z
  run "A13 z/ 不能寫：--apply exit 5" 5 "$CONV" --apply
  chmod 755 z
  said "轉到 z/CLAUDE.md 時失敗"
  ck "A13 失敗訊息列出已經轉好的那一份" test -n "$(sed -n "/已經轉好、已 git add 的/,\$p" "$OUT" | grep -xF "     a/CLAUDE.md")"
  ck "A13 失敗的那一份沒有變成只剩 stub、內容不見" test -s z/CLAUDE.md
  ck "A13 失敗之前的那一份已經轉好" is_stub_file a/CLAUDE.md
  ck "A13 a/CLAUDE.md 已 staged" staged a/CLAUDE.md
  ck "A13 根目錄那份排最後：還是全文" same CLAUDE.md "$WORK/a13-root"
  ck "A13 gate 仍認 CLAUDE.md" test "$("$GATE" --docfile)" = CLAUDE.md
  run "A13 已經轉好的可以先 commit" 0 git commit -qm partial
  run "A13 重跑 --apply 接著轉完：exit 0" 0 "$CONV" --apply
  ck "A13 重跑之後 z/CLAUDE.md 是 stub" is_stub_file z/CLAUDE.md
  ck "A13 重跑之後根目錄是 stub" is_stub_file CLAUDE.md
fi

# A14 根目錄那一份不會變成 stub 的情況（步驟 4 審查加的，不在設計文件的清單裡）：gate 認不認 AGENTS.md 只看根目錄，子目錄先轉了反而沒人管
newrepo a14
echo "# 根" > CLAUDE.md && mkdir a && echo "# a" > a/CLAUDE.md
commit init
F=$(fp)
run "A14 --exclude 排除根目錄的 CLAUDE.md：exit 4" 4 "$CONV" --apply --exclude CLAUDE.md
ck "A14 排除根目錄：任何檔都沒被改" untouched "$F"
said "根目錄的 CLAUDE.md"
newrepo a14b
mkdir a && echo "# a" > a/CLAUDE.md
commit init
F=$(fp)
run "A14 根目錄沒有 CLAUDE.md 也沒有 AGENTS.md：exit 4" 4 "$CONV" --apply
ck "A14 根目錄沒有記憶檔：任何檔都沒被改" untouched "$F"
said "根目錄"

# A15 git add 會失敗的檔要在動手之前擋下（審查實跑到的：未追蹤的 CLAUDE.md、而 AGENTS.md 被 .gitignore 忽略）
newrepo a15
echo "# 根" > CLAUDE.md && echo "AGENTS.md" > .gitignore
commit init
mkdir u && echo "# 未追蹤" > u/CLAUDE.md
F=$(fp)
run "A15 未追蹤的 CLAUDE.md、AGENTS.md 被 ignore：exit 4" 4 "$CONV" --apply
ck "A15 任何檔都沒被改" untouched "$F"
said "u/AGENTS.md"
said "ignore"

# A16 第一層目錄名以 - 開頭
newrepo a16
echo "# 根" > CLAUDE.md && mkdir ./-x ./-y && echo "# 提到 CLAUDE.md" > ./-x/CLAUDE.md && cp ./-x/CLAUDE.md ./-x/AGENTS.md && echo "# y 提到 CLAUDE.md" > ./-y/CLAUDE.md
commit init
run "A16 目錄名以 - 開頭：--apply exit 0" 0 "$CONV" --apply
said "y/AGENTS.md：1 行"
ck "A16 內容相同的那一份只補 stub" is_stub_file ./-x/CLAUDE.md
ck "A16 另一份轉了" is_stub_file ./-y/CLAUDE.md
run "A16 commit 過得了 gate" 0 git commit -qm conv

exit $fail
