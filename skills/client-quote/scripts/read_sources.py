#!/usr/bin/env python3
"""盤點業者給的資料夾，把 Office 檔與信件轉成文字，並在估工時之前遮住金額。

用法：read_sources.py <資料夾> --out <輸出目錄> [--after-estimate]

預設（估工時之前）：檔名像預算、報價、實際工時的檔不轉、標「先不讀」；
文字裡有金額的檔另存一份遮住金額的版本。輸出只講檔名與行號，不印金額。
--after-estimate：不遮、不擋，全部轉出原文。

只用標準庫，支援 Python 3.9 以上。不改來源檔。
"""
import argparse
import email
import email.policy
import re
import sys
import zipfile
from html.parser import HTMLParser
from pathlib import Path
from xml.etree import ElementTree as ET

MAX_BYTES = 50 * 1024 * 1024
SKIP_DIRS = {"quote", "node_modules", "__pycache__"}
TEXT_EXT = {".txt", ".md", ".markdown", ".csv", ".tsv", ".json", ".yaml", ".yml", ".xml", ".log", ".rst"}
IMAGE_EXT = {".png", ".jpg", ".jpeg", ".gif", ".webp"}
OFFICE_EXT = {".docx", ".xlsx", ".pptx"}
HELD_NAME = re.compile(
    r"預算|預估|報價|价格|價格|估價|費用|合約|契約|實際工時|工時|budget|quot|price|pricing|cost|contract|timesheet|actual",
    re.I)
PRICE_WORD = re.compile(
    r"預算|報價|報价|开发费|開發費|維護費|维护费|總價|總額|費用|價格|價錢|金額|願意付|願意出|budget|quotation|price|\bfee\b", re.I)
CN = "一二三四五六七八九十百千兩零〇"
# 數量單位：「10 萬筆」是需求，不是錢
COUNT_UNIT = r"(?!\s*(?:筆|人|次|個|名|件|則|張|位|家|戶|檔|用戶|會員|使用者|字|種|台|支|條))"
MONEY = re.compile(
    r"(?:NT\$|US\$|TWD|NTD|USD|HK\$|RMB|CNY|\$|＄|￥|¥|新台幣|新臺幣|台幣|臺幣|美金|美元|人民幣)\s*\d[\d,，.]*\s*(?:億|百萬|萬|千|[kKmM]\b)?(?:\s*元)?"
    r"|\d[\d,，.]*\s*(?:億|百萬|萬|千)?\s*(?:元|塊|圓|美金|美元|台幣|臺幣)"
    r"|\d[\d,，.]*\s*(?:億|百萬|萬)" + COUNT_UNIT +
    r"|[" + CN + r"]+\s*(?:億|百萬|萬)" + COUNT_UNIT +
    r"|[" + CN + r"]+\s*元")
BARE = re.compile(r"\d[\d,，]{3,}(?:\.\d+)?|\d+(?:\.\d+)?\s*[kKmM]\b")
MASK = "〔金額已遮〕"


class Unreadable(Exception):
    """檔案讀不了；訊息直接給使用者看。"""


def mask(text):
    """回傳（遮住金額的文字, 有金額的行號）。"""
    lines, hits = [], []
    for n, line in enumerate(text.splitlines(), 1):
        new = MONEY.sub(MASK, line)
        if PRICE_WORD.search(line):
            new = BARE.sub(MASK, new)
        if new != line:
            hits.append(n)
        lines.append(new)
    return "\n".join(lines) + "\n", hits


def decode(raw):
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16"), True
    try:
        return raw.decode("utf-8-sig"), False
    except UnicodeDecodeError:
        pass
    for enc in ("cp950", "gb18030"):
        try:
            return raw.decode(enc), True
        except UnicodeDecodeError:
            continue
    raise Unreadable("認不出文字編碼")


def local(tag):
    return tag.rsplit("}", 1)[-1]


def xml_of(zf, name):
    if zf.getinfo(name).file_size > MAX_BYTES:
        raise Unreadable("內容解開後太大（{}）".format(name))
    raw = zf.read(name)
    if b"<!DOCTYPE" in raw[:4096] or b"<!ENTITY" in raw:
        raise Unreadable("XML 帶有 DOCTYPE，不解析")
    return ET.fromstring(raw)


def paragraphs(root):
    """docx、pptx 共用：每個 p 一行，表格的一列用 | 串起來。"""
    out = []

    def text_of(node):
        parts = []
        for x in node.iter():
            name = local(x.tag)
            if name == "t":
                parts.append(x.text or "")
            elif name == "tab":
                parts.append("\t")
            elif name in ("br", "cr"):
                parts.append(" ")
        return "".join(parts).strip()

    def walk(node):
        name = local(node.tag)
        if name == "tr":
            cells = [" ".join(filter(None, (text_of(p) for p in c.iter() if local(p.tag) == "p")))
                     for c in node if local(c.tag) == "tc"]
            if any(cells):
                out.append("| " + " | ".join(cells) + " |")
            return
        if name == "p":
            line = text_of(node)
            if line:
                out.append(line)
            return
        for child in node:
            walk(child)

    walk(root)
    return out


def numbered(names, pattern):
    found = [(int(m.group(1)), n) for n in names for m in [re.fullmatch(pattern, n)] if m]
    return [n for _, n in sorted(found)]


def read_docx(zf):
    names, out = zf.namelist(), []
    out += paragraphs(xml_of(zf, "word/document.xml"))
    for label, pat in (("頁首", r"word/header\d*\.xml"), ("頁尾", r"word/footer\d*\.xml"),
                       ("註腳", r"word/footnotes\.xml"), ("章節附註", r"word/endnotes\.xml"),
                       ("註解", r"word/comments\.xml")):
        for n in sorted(x for x in names if re.fullmatch(pat, x)):
            lines = paragraphs(xml_of(zf, n))
            if lines:
                out += ["", "## " + label] + lines
    return out, []


def read_pptx(zf):
    out = []
    for i, n in enumerate(numbered(zf.namelist(), r"ppt/slides/slide(\d+)\.xml"), 1):
        out += ["", "## 投影片檔 {}".format(Path(n).stem)] + paragraphs(xml_of(zf, n))
    for n in numbered(zf.namelist(), r"ppt/notesSlides/notesSlide(\d+)\.xml"):
        lines = paragraphs(xml_of(zf, n))
        if lines:
            out += ["", "## 備忘稿 {}".format(Path(n).stem)] + lines
    return out, []


def read_xlsx(zf):
    names, notes, out = set(zf.namelist()), [], []
    shared = []
    if "xl/sharedStrings.xml" in names:
        for si in xml_of(zf, "xl/sharedStrings.xml"):
            shared.append("".join(t.text or "" for t in si.iter() if local(t.tag) == "t"))
    rels = {}
    if "xl/_rels/workbook.xml.rels" in names:
        for r in xml_of(zf, "xl/_rels/workbook.xml.rels"):
            target = r.get("Target", "")
            rels[r.get("Id")] = target.lstrip("/") if target.startswith("/") else "xl/" + target
    missing = 0
    for sheet in (s for s in xml_of(zf, "xl/workbook.xml").iter() if local(s.tag) == "sheet"):
        rid = next((v for k, v in sheet.attrib.items() if local(k) == "id"), None)
        path = rels.get(rid)
        hidden = sheet.get("state") in ("hidden", "veryHidden")
        out += ["", "## 工作表 {}{}".format(sheet.get("name"), "（隱藏）" if hidden else "")]
        if path not in names:
            notes.append("工作表 {} 沒讀到".format(sheet.get("name")))
            continue
        for row in (r for r in xml_of(zf, path).iter() if local(r.tag) == "row"):
            cells = []
            for c in (c for c in row if local(c.tag) == "c"):
                v = next((x.text for x in c if local(x.tag) == "v"), None)
                kind = c.get("t")
                if kind == "s" and v is not None:
                    v = shared[int(v)]
                elif kind == "inlineStr":
                    v = "".join(t.text or "" for t in c.iter() if local(t.tag) == "t")
                elif v is None and any(local(x.tag) == "f" for x in c):
                    missing += 1
                    v = "（公式沒有存結果）"
                if v:
                    cells.append("{}={}".format(c.get("r", "?"), v.replace("\n", " ")))
            if cells:
                out.append(" | ".join(cells))
    for n in sorted(x for x in names if re.fullmatch(r"xl/comments\d*\.xml", x)):
        lines = ["".join(t.text or "" for t in c.iter() if local(t.tag) == "t")
                 for c in xml_of(zf, n).iter() if local(c.tag) == "comment"]
        out += ["", "## 儲存格註解"] + lines
    notes.append("日期可能顯示成數字（Excel 內部存法）")
    if missing:
        notes.append("{} 格公式沒有存結果".format(missing))
    return out, notes


def read_office(path, media_dir):
    raw = path.read_bytes()
    if raw.startswith(b"\xd0\xcf\x11\xe0"):
        raise Unreadable("有密碼，或其實是舊版格式；請解除密碼或另存新檔")
    try:
        with zipfile.ZipFile(path) as zf:
            reader = {".docx": read_docx, ".xlsx": read_xlsx, ".pptx": read_pptx}[path.suffix.lower()]
            lines, notes = reader(zf)
            images = [n for n in zf.namelist() if "/media/" in n and not n.endswith("/")]
            saved = 0
            for i, n in enumerate(images, 1):
                ext = Path(n).suffix.lower()
                if ext in IMAGE_EXT and zf.getinfo(n).file_size <= MAX_BYTES:
                    media_dir.mkdir(parents=True, exist_ok=True)
                    # 檔名自己編，不用壓縮檔裡的路徑（避免寫到目錄外）
                    (media_dir / "{:03d}{}".format(i, ext)).write_bytes(zf.read(n))
                    saved += 1
            if saved:
                notes.append("內嵌圖片 {} 張在 {}/，可能含出價".format(saved, media_dir.name))
            if len(images) > saved:
                notes.append("{} 個內嵌媒體沒抽出來".format(len(images) - saved))
            return "\n".join(lines).strip() + "\n", notes
    except (zipfile.BadZipFile, KeyError, IndexError, ValueError, ET.ParseError, RuntimeError,
            NotImplementedError) as e:
        raise Unreadable("檔案壞掉或不是真的 {}（{}）".format(path.suffix, type(e).__name__))


class HtmlText(HTMLParser):
    def __init__(self):
        super().__init__()
        self.out, self.skip = [], 0

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style"):
            self.skip += 1
        elif tag in ("p", "br", "tr", "li", "div", "h1", "h2", "h3", "h4"):
            self.out.append("\n")
        elif tag in ("td", "th"):
            self.out.append(" | ")

    def handle_endtag(self, tag):
        if tag in ("script", "style") and self.skip:
            self.skip -= 1

    def handle_data(self, data):
        if not self.skip:
            self.out.append(data)


def html_text(source):
    p = HtmlText()
    p.feed(source)
    lines = (re.sub(r"[ \t\r\n]+", " ", x).strip() for x in "".join(p.out).split("\n"))
    return "\n".join(x for x in lines if x) + "\n"


def read_eml(path):
    msg = email.message_from_bytes(path.read_bytes(), policy=email.policy.default)
    out = ["{}: {}".format(h, msg[h]) for h in ("From", "To", "Date", "Subject") if msg[h]]
    try:
        body = msg.get_body(preferencelist=("plain", "html"))
        if body is not None:
            content = body.get_content()
            out += ["", html_text(content) if body.get_content_subtype() == "html" else content]
    except (LookupError, UnicodeDecodeError) as e:
        raise Unreadable("信件內文解不開（{}）".format(type(e).__name__))
    names = [a.get_filename() or "（沒有檔名）" for a in msg.iter_attachments()]
    return "\n".join(out) + "\n", ["附件沒讀，請另存出來：" + "、".join(names)] if names else []


def walk(root, out):
    """回傳（要處理的檔, 略過的項目與理由）。不跟 symlink。"""
    files, skipped = [], []

    def visit(folder):
        for p in sorted(folder.iterdir()):
            rel = p.relative_to(root)
            if p.is_symlink():
                skipped.append((rel, "捷徑（symlink），不跟過去"))
            elif p.is_dir():
                if p.resolve() == out or p.name in SKIP_DIRS or p.name.startswith("."):
                    skipped.append((rel, "略過的目錄"))
                else:
                    visit(p)
            elif p.name in (".DS_Store", "Thumbs.db") or p.name.startswith("~$"):
                continue
            else:
                files.append(p)

    visit(root)
    return files, skipped


def handle(path, rel, idx, out, after):
    """回傳（狀態, 要讀哪個檔, 備註清單）。"""
    ext, notes = path.suffix.lower(), []
    if not after and HELD_NAME.search(path.name):
        return "先不讀", "—", ["檔名像出價或實際工時，工作項目估完再讀"]
    size = path.stat().st_size
    if size == 0:
        return "空檔", "—", []
    if size > MAX_BYTES:
        return "沒讀到", "—", ["超過 50 MB"]
    if ext == ".pdf":
        if b"/Encrypt" in path.read_bytes():
            notes.append("可能有密碼或限制，讀不到就請使用者解除")
        return ("用 Read 讀" if after else "先問再讀"), str(path), notes + (
            [] if after else ["掃不到有沒有出價"])
    if ext in IMAGE_EXT:
        return ("用 Read 讀" if after else "先問再讀"), str(path), [] if after else ["掃不到有沒有出價"]

    stem = "{:03d}-{}".format(idx, re.sub(r"[^\w.-]+", "_", path.name))
    converted = True
    if ext in OFFICE_EXT:
        text, notes = read_office(path, out / (stem + "-media"))
    elif ext == ".eml":
        text, notes = read_eml(path)
    elif ext in (".html", ".htm"):
        text = html_text(decode(path.read_bytes())[0])
    elif ext in TEXT_EXT:
        text, converted = decode(path.read_bytes())
    else:
        hint = {".doc": "請另存成 docx", ".xls": "請另存成 xlsx", ".ppt": "請另存成 pptx",
                ".zip": "請先解壓縮", ".heic": "請轉成 jpg"}.get(ext, "不支援的格式")
        raise Unreadable(hint)

    if not text.strip():
        return "沒讀到", "—", notes + ["抽不出文字，可能整份是圖片"]
    hits = []
    if not after:
        text, hits = mask(text)
    if hits:
        shown = "、".join(map(str, hits[:10])) + ("…" if len(hits) > 10 else "")
        notes.append("可能含出價，金額已遮（第 {} 行）".format(shown))
    if converted or hits:
        target = out / (stem + ".txt")
        target.write_text(text, encoding="utf-8")
        return ("讀遮罩版" if hits else "讀轉檔版"), str(target), notes
    return "直接讀", str(path), notes


def main():
    ap = argparse.ArgumentParser(description="盤點業者資料夾並轉成文字")
    ap.add_argument("folder")
    ap.add_argument("--out", required=True)
    ap.add_argument("--after-estimate", action="store_true", help="工作項目估完之後才用：不遮金額、不擋檔名")
    args = ap.parse_args()
    root, out = Path(args.folder).expanduser().resolve(), Path(args.out).expanduser().resolve()
    if not root.is_dir():
        sys.exit("❌ 找不到資料夾：{}".format(root))
    if root == out:
        sys.exit("❌ 輸出目錄不可以是來源資料夾本身")
    files, skipped = walk(root, out)
    out.mkdir(parents=True, exist_ok=True)
    rows, bad = [], 0
    for i, p in enumerate(files, 1):
        rel = p.relative_to(root)
        try:
            status, target, notes = handle(p, rel, i, out, args.after_estimate)
        except (Unreadable, OSError) as e:
            status, target, notes = "沒讀到", "—", [str(e)]
        bad += status in ("沒讀到", "空檔")
        rows.append((str(rel), status, target, "；".join(notes)))
    rows += [(str(r), "略過", "—", why) for r, why in skipped]
    lines = ["# 來源檔清單", "",
             "模式：" + ("估完之後（原文）" if args.after_estimate else "估工時之前（金額已遮）"), "",
             "| 檔案 | 狀態 | 要讀的檔 | 備註 |", "|---|---|---|---|"]
    lines += ["| " + " | ".join(c.replace("|", "\\|").replace("\n", " ") for c in r) + " |" for r in rows]
    name = "inventory-after.md" if args.after_estimate else "inventory.md"
    (out / name).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    print("\n共 {} 個檔，沒讀到 {} 個，略過 {} 個。清單：{}".format(len(files), bad, len(skipped), out / name))
    if not files:
        sys.exit("❌ 資料夾裡沒有檔案")


if __name__ == "__main__":
    main()
