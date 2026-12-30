#!/usr/bin/env python3
"""client-quote 的計算、產出與檢查。欄位說明見 references/quote-json.md。

  quote.py home                             印出設定目錄
  quote.py calc <版本目錄> [--hours-only]    算內部報價單 internal.md
  quote.py client <版本目錄> --basis human|assisted | --price <未稅價>
  quote.py check <版本目錄>                  掃 client.md 有沒有內部資訊
  quote.py next <quote 目錄>                 把最新一版複製成下一版
  quote.py diff <舊版本目錄> <新版本目錄>
  quote.py backtest <版本目錄> <actual.json>

版本目錄放 quote.json，有業者出價時再放 offer.json。
設定目錄預設 ~/.config/client-quote，用環境變數 CLIENT_QUOTE_HOME 換掉。
必填欄位缺了就停，不給預設值。只用標準庫，支援 Python 3.9 以上。
"""
import argparse
import datetime
import hashlib
import json
import math
import os
import re
import sys
from decimal import ROUND_CEILING, ROUND_HALF_UP, Decimal
from pathlib import Path

D = Decimal
MODES = ("human", "assisted")
MODE_LABEL = {"human": "純人工", "assisted": "搭配 AI"}
LEVELS = ("可以接", "可以接，但低於目標毛利", "低於底線", "接了會賠")


class Bad(Exception):
    """輸入有問題；訊息直接給使用者看。"""


# ---------- 讀檔與驗證 ----------

def home():
    return Path(os.environ.get("CLIENT_QUOTE_HOME") or "~/.config/client-quote").expanduser()


def reject_constant(name):
    raise Bad("數字不可以是 " + name)


def load(path):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"), parse_float=D, parse_int=D,
                          parse_constant=reject_constant)
    except FileNotFoundError:
        raise Bad("找不到 {}".format(path))
    except (json.JSONDecodeError, UnicodeDecodeError) as e:
        raise Bad("{} 不是合法的 JSON：{}".format(path, e))


class Checker:
    """收集所有錯誤再一次印出來。"""

    def __init__(self, name):
        self.name, self.errors = name, []

    def err(self, where, why):
        self.errors.append("{} 的 {}：{}".format(self.name, where, why))

    def get(self, obj, key, where=""):
        if not isinstance(obj, dict) or key not in obj:
            self.err(where + key, "缺少必填欄位")
            return None
        return obj[key]

    def num(self, obj, key, where="", low=D(0), high=None, above=False):
        v = self.get(obj, key, where)
        if v is None:
            if isinstance(obj, dict) and key in obj:
                self.err(where + key, "要填數字，不可以是 null")
            return None
        if not isinstance(v, D):
            self.err(where + key, "要填數字")
        elif v < low or (above and v == low) or (high is not None and v >= high):
            self.err(where + key, "數值超出範圍（{}）".format(v))
        else:
            return v
        return None

    def one_of(self, obj, key, choices, where=""):
        v = self.get(obj, key, where)
        if isinstance(obj, dict) and key in obj and not (isinstance(v, str) and v in choices):
            self.err(where + key, "只能是 " + "、".join(choices))
        return v

    def flag(self, obj, key, where=""):
        v = self.get(obj, key, where)
        if isinstance(obj, dict) and key in obj and not isinstance(v, bool):
            self.err(where + key, "要填 true 或 false")
        return v

    def text(self, obj, key, where=""):
        v = self.get(obj, key, where)
        if isinstance(obj, dict) and key in obj and not (isinstance(v, str) and v.strip()):
            self.err(where + key, "要填文字")
        return v

    def items(self, obj, key, where="", kind=None):
        v = self.get(obj, key, where)
        if isinstance(obj, dict) and key in obj and not isinstance(v, list):
            self.err(where + key, "要填陣列（可以是空的）")
        if not isinstance(v, list):
            return []
        if kind and any(not isinstance(x, kind) for x in v):
            self.err(where + key, "陣列裡的型別不對")
            return []
        return v

    def three(self, obj, key, where=""):
        v = self.get(obj, key, where)
        if not isinstance(obj, dict) or key not in obj:
            return
        if (not isinstance(v, list) or len(v) != 3 or any(not isinstance(x, D) for x in v)
                or not 0 <= v[0] <= v[1] <= v[2]):
            self.err(where + key, "要填 [樂觀, 可能, 悲觀] 三個由小到大的時數")

    def done(self):
        if self.errors:
            raise Bad("\n  ".join(["資料有缺，沒有計算："] + self.errors))


def load_profile(hours_only):
    path = home() / "profile.json"
    p, c = load(path), Checker("profile.json")
    c.num(p, "hours_per_day", above=True, high=D("24.01"))
    roles = c.get(p, "roles")
    if not isinstance(roles, dict) or not roles:
        c.err("roles", "至少要有一個角色")
        roles = {}
    for name, r in roles.items():
        where = "roles.{}.".format(name)
        c.text(r, "label", where)
        c.num(r, "people", where, above=True)
        if not hours_only:
            c.num(r, "daily_cost", where, above=True)
    if not hours_only:
        c.text(p, "currency")
        target = c.num(p, "target_margin", high=D(1))
        floor = c.num(p, "min_margin", high=D(1))
        if target is not None and floor is not None and floor > target:
            c.err("min_margin", "不可以高於 target_margin")
        c.num(p, "tax_rate", high=D(1))
        c.num(p, "ai_hourly_cost")
        c.num(p, "round_to", above=True)
    c.done()
    if os.name == "posix":
        path.chmod(0o600)
    return p


def load_quote(folder, roles):
    q, c = load(Path(folder) / "quote.json"), Checker("quote.json")
    project = c.get(q, "project")
    for k in ("name", "client", "date"):
        c.text(project, k, "project.")
    c.one_of(q, "stage", ("rough", "firm"))
    billing = c.one_of(q, "billing", ("fixed", "actual_days"))
    c.one_of(q, "delivery", MODES)
    reqs = set()
    for i, r in enumerate(c.items(q, "requirements", kind=dict)):
        where = "requirements[{}].".format(i)
        rid = c.text(r, "id", where)
        c.text(r, "text", where)
        c.text(r, "source", where)
        c.one_of(r, "certainty", ("stated", "inferred"), where)
        if rid in reqs:
            c.err(where + "id", "重複：{}".format(rid))
        reqs.add(rid)
    items = c.items(q, "items", kind=dict)
    if isinstance(q, dict) and "items" in q and not items:
        c.err("items", "至少要有一個工作項目")
    ids = [i.get("id") for i in items]
    for n, it in enumerate(items):
        where = "items[{}].".format(it.get("id") or n)
        iid = c.text(it, "id", where)
        if ids.count(iid) > 1:
            c.err(where + "id", "重複")
        c.text(it, "name", where)
        c.text(it, "type", where)
        role = c.text(it, "role", where)
        if isinstance(role, str) and role not in roles:
            c.err(where + "role", "profile.json 沒有這個角色：{}".format(role))
        for r in c.items(it, "requirements", where, str):
            if r not in reqs:
                c.err(where + "requirements", "沒有這條需求：{}".format(r))
        for k in ("human", "assisted", "agent"):
            c.three(it, k, where)
        for d in c.items(it, "depends_on", where, str):
            if d not in ids or d == iid:
                c.err(where + "depends_on", "指到不存在的項目或自己：{}".format(d))
        c.flag(it, "deferrable", where)
        c.num(it, "wait_days", where)
    covered = {r for it in items if isinstance(it.get("requirements"), list)
               for r in it["requirements"] if isinstance(r, str)}
    for r in sorted(x for x in reqs - covered if isinstance(x, str)):
        c.err("requirements", "{} 沒有任何工作項目對應".format(r))
    recurring = False
    for i, t in enumerate(c.items(q, "third_party", kind=dict)):
        where = "third_party[{}].".format(i)
        c.text(t, "name", where)
        c.num(t, "amount", where)
        period = c.one_of(t, "period", ("once", "monthly", "yearly"), where)
        payer = c.one_of(t, "payer", ("client", "us"), where)
        recurring |= payer == "us" and period != "once"
    m = c.get(q, "maintenance")
    if m is not None:
        c.num(m, "months", "maintenance.", above=True)
        for i, it in enumerate(c.items(m, "items", "maintenance.", dict)):
            where = "maintenance.items[{}].".format(i)
            c.text(it, "name", where)
            role = c.text(it, "role", where)
            if isinstance(role, str) and role not in roles:
                c.err(where + "role", "profile.json 沒有這個角色：{}".format(role))
            for k in ("human", "assisted", "agent"):
                c.three(it, k, where)
        c.items(m, "included", "maintenance.", str)
        c.items(m, "excluded", "maintenance.", str)
        c.text(m, "overage", "maintenance.")
    elif recurring:
        c.err("third_party", "有我方每月或每年付的費用，但 maintenance 是 null，這筆錢沒有地方收")
    c.items(q, "risks", kind=str)
    c.items(q, "open_questions", kind=str)
    c.done()
    order_items(items)
    if billing == "actual_days" and m is not None and not m["items"]:
        raise Bad("按實際人天請款時，維護也要列工作項目")
    return q


def load_offer(folder):
    path = Path(folder) / "offer.json"
    if not path.exists():
        return None
    o, c = load(path), Checker("offer.json")
    for key in ("dev", "maintenance"):
        part = c.get(o, key)
        if part is None:
            continue
        where = key + "."
        c.num(part, "amount", where, above=True)
        if c.get(part, "tax_included", where) not in (True, False, None):
            c.err(where + "tax_included", "只能是 true、false 或 null（不知道）")
        if key == "maintenance":
            c.one_of(part, "period", ("month", "year"), where)
    c.one_of(o, "source", ("client", "sales_guess"))
    c.flag(o, "seen_before_estimate")
    c.done()
    return o


# ---------- 計算 ----------

def expected(t):
    return (t[0] + 4 * t[1] + t[2]) / 6


CASES = {"low": lambda t: t[0], "expected": expected, "high": lambda t: t[2]}


def hours(items, key, case):
    return sum((CASES[case](i[key]) for i in items), D(0))


def item_cost(it, mode, case, p):
    cost = CASES[case](it[mode]) / p["hours_per_day"] * p["roles"][it["role"]]["daily_cost"]
    if mode == "assisted":
        cost += CASES[case](it["agent"]) * p["ai_hourly_cost"]
    return cost


def third_party(q, period):
    return sum((t["amount"] for t in q["third_party"] if t["payer"] == "us" and t["period"] == period), D(0))


def dev_cost(q, mode, case, p, skip=()):
    # human = 人力 + 我方付的第三方；assisted = 人力 + AI 執行 + 我方付的第三方
    return sum((item_cost(i, mode, case, p) for i in q["items"] if i["id"] not in skip), D(0)) \
        + third_party(q, "once")


def maintenance_cost(q, mode, case, p):
    """一年的維護成本。"""
    if q["maintenance"] is None:
        return None
    monthly = sum((item_cost(i, mode, case, p) for i in q["maintenance"]["items"]), D(0))
    return (monthly + third_party(q, "monthly")) * 12 + third_party(q, "yearly")


def price(cost, margin):
    return cost / (1 - margin)


def round_price(value, p):
    unit = p["round_to"]
    # 先去掉除法留下的極小尾數，免得剛好整除的價錢被多進一個單位
    steps = (value / unit).quantize(D("1e-12")).to_integral_value(ROUND_CEILING)
    return steps * unit


def with_tax(net, p):
    tax = (net * p["tax_rate"]).quantize(D(1), ROUND_HALF_UP)
    return {"net": net, "tax": tax, "gross": net + tax}


def level(net, cost, p):
    # 用乘法比，不先除：除不盡時邊界值會差一點點
    if net * (1 - p["target_margin"]) >= cost:
        return 0
    if net * (1 - p["min_margin"]) >= cost:
        return 1
    return 2 if net >= cost else 3


def margin(net, cost):
    return (net - cost) / net


def offer_net(part, p):
    """換成未稅；沒說含不含稅就當含稅（對我方保守）。"""
    amount = part["amount"]
    return amount if part["tax_included"] is False else amount / (1 + p["tax_rate"])


def order_items(items):
    """照依賴排序；有循環就停。"""
    done, out, left = set(), [], list(items)
    while left:
        ready = [i for i in left if set(i["depends_on"]) <= done]
        if not ready:
            raise Bad("工作項目的依賴繞成圈：" + "、".join(i["id"] for i in left))
        out += ready
        done |= {i["id"] for i in ready}
        left = [i for i in left if i["id"] not in done]
    return out


def schedule(items, mode, case, p):
    """照依賴與各角色人數排程，回傳工作天數。等回覆期間不佔人。"""
    slots, speed = {}, {}
    for name, r in p["roles"].items():
        n = max(1, math.ceil(r["people"]))
        slots[name], speed[name] = [D(0)] * n, r["people"] / n
    end, left = {}, order_items(items)
    while left:
        best = None
        for it in left:
            if any(d not in end for d in it["depends_on"]):
                continue
            ready = max([end[d] for d in it["depends_on"]], default=D(0)) + it["wait_days"]
            slot = min(range(len(slots[it["role"]])), key=lambda i: slots[it["role"]][i])
            start = max(ready, slots[it["role"]][slot])
            if best is None or start < best[0]:
                best = (start, it, slot)
        start, it, slot = best
        work = CASES[case](it[mode]) / p["hours_per_day"] / speed[it["role"]]
        if mode == "assisted":
            work = max(work, CASES[case](it["agent"]) / p["hours_per_day"])
        end[it["id"]] = slots[it["role"]][slot] = start + work
        left.remove(it)
    return math.ceil(max(end.values()))


def daily_offer(q, p):
    """按實際人天請款時的（每日單價, 估計天數, 第三方費用）。單價不含第三方，免得天數變動時跟著放大。"""
    mode = q["delivery"]
    days = (hours(q["items"], mode, "expected") / p["hours_per_day"]).quantize(D("0.1"), ROUND_CEILING)
    if not days:
        raise Bad("工時是 0，沒辦法算每日單價")
    once = third_party(q, "once")
    labor = price(dev_cost(q, mode, "expected", p) - once, p["target_margin"])
    unit = dict(p, round_to=min(p["round_to"], D(100)))
    return round_price(labor / days, unit), days, round_price(price(once, p["target_margin"]), p)


def suggested_dev(q, p, mode):
    """會拿去報的開發建議價（未稅、已進位）。內部報價單、版本差異與業者版都用這一支，數字才會一樣。"""
    if q["billing"] == "actual_days" and mode == q["delivery"]:
        rate, days, once = daily_offer(q, p)
        return round_price(rate * days, dict(p, round_to=D(1))) + once
    return round_price(price(dev_cost(q, mode, "expected", p), p["target_margin"]), p)


def weeks(days):
    return max(1, math.ceil(D(days) / 5))


def cut_scope(q, net, p):
    """要砍多少成本才回到目標毛利；只砍可緩、且沒有被留下的項目依賴的。"""
    mode = q["delivery"]
    excess = dev_cost(q, mode, "expected", p) - net * (1 - p["target_margin"])
    if excess <= 0:
        return None
    cut, saved = [], D(0)
    while saved < excess:
        kept = [i for i in q["items"] if i["id"] not in cut]
        needed = {d for i in kept for d in i["depends_on"]}
        options = [i for i in kept if i["deferrable"] and i["id"] not in needed]
        if not options:
            break
        pick = max(options, key=lambda i: item_cost(i, mode, "expected", p))
        cut.append(pick["id"])
        saved += item_cost(pick, mode, "expected", p)
    days = hours(q["items"], mode, "expected") / p["hours_per_day"]
    labor = sum((item_cost(i, mode, "expected", p) for i in q["items"]), D(0))
    return {"excess": excess, "days": excess / (labor / days) if labor and days else None,
            "items": cut, "saved": saved, "enough": saved >= excess}


def accuracy(mode):
    path = home() / "history.jsonl"
    rows = []
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.strip():
                rows.append(json.loads(line, parse_float=D, parse_int=D))
    ratios = [r["ratio"] for r in rows if r["mode"] == mode]
    if not ratios:
        return "準確度未驗證：還沒有結案紀錄（{}）".format(MODE_LABEL[mode])
    return "過往 {} 案（{}），實際 ÷ 估計 = {:.2f} 到 {:.2f}".format(
        len(ratios), MODE_LABEL[mode], min(ratios), max(ratios))


# ---------- 內部報價單 ----------

def pct(v):
    return "{:.1f}%".format(v * 100)


def num1(v):
    return "{:,.1f}".format(v)


def money(v, p):
    return "{} {:,}".format(p["currency"], v.quantize(D(1), ROUND_HALF_UP))


def table(head, rows):
    def cell(x):
        return str(x).replace("|", "\\|").replace("\n", " ")
    return ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + [
        "| " + " | ".join(cell(c) for c in r) + " |" for r in rows] + [""]


def hours_section(q, p):
    out = ["## 工時", ""]
    rows = []
    for i in q["items"]:
        rows.append([i["id"], i["name"], p["roles"][i["role"]]["label"]] + [
            "{}（{}–{}）".format(num1(expected(i[k])), num1(i[k][0]), num1(i[k][2]))
            for k in ("human", "assisted", "agent")] + ["可緩" if i["deferrable"] else "", i.get("note", "")])
    rows.append(["**合計**", "", ""] + ["{}（{}–{}）".format(*(num1(hours(q["items"], k, c)) for c in (
        "expected", "low", "high"))) for k in ("human", "assisted", "agent")] + ["", ""])
    out += table(["編號", "項目", "角色", "純人工（小時）", "人搭配 AI（小時）", "AI 執行（小時）", "可緩", "備註"], rows)
    out += ["期望值 =（樂觀 + 4 × 可能 + 悲觀）÷ 6；括號內是樂觀到悲觀。", ""]
    if q["maintenance"] is not None:
        out += ["### 維護（每個月，不含在上表）", ""]
        out += table(["項目", "角色", "純人工（小時）", "人搭配 AI（小時）", "AI 執行（小時）"], [
            [i["name"], p["roles"][i["role"]]["label"]] + [
                "{}（{}–{}）".format(num1(expected(i[k])), num1(i[k][0]), num1(i[k][2]))
                for k in ("human", "assisted", "agent")] for i in q["maintenance"]["items"]])
    out += ["## 時程", ""]
    out += table(["做法", "期望", "悲觀"], [
        [MODE_LABEL[m]] + ["{} 工作天（約 {} 週）".format(d, weeks(d)) for d in (
            schedule(q["items"], m, "expected", p), schedule(q["items"], m, "high", p))] for m in MODES])
    out += ["已算前後依賴、各角色人數與等業者回覆的天數；沒扣國定假日與請假。", ""]
    return out


def tail_section(q):
    out = ["## 風險", ""] + ["- " + r for r in q["risks"] or ["（沒有列）"]]
    out += ["", "## 還沒問清楚的事", ""] + ["- " + r for r in q["open_questions"] or ["（沒有）"]]
    guess = [r for r in q["requirements"] if r["certainty"] == "inferred"]
    out += ["", "## 我推測、業者沒明講的需求", ""]
    out += ["- {} {}（{}）".format(r["id"], r["text"], r["source"]) for r in guess] or ["- （沒有）"]
    wide = sorted(q["items"], key=lambda i: i[q["delivery"]][2] - i[q["delivery"]][0], reverse=True)[:5]
    out += ["", "## 最不可靠的數字", ""]
    out += ["- {} {}：{} 到 {} 小時".format(i["id"], i["name"], num1(i[q["delivery"]][0]), num1(i[q["delivery"]][2]))
            for i in wide]
    return out + [""]


def offer_section(q, o, p):
    """回傳（重點行, 內文）。"""
    mode, head, out = q["delivery"], [], ["## 業者出價", ""]
    parts, total_net, total_cost = [], D(0), D(0)
    costs = {"dev": dev_cost(q, mode, "expected", p), "maintenance": maintenance_cost(q, mode, "expected", p)}
    highs = {"dev": dev_cost(q, mode, "high", p), "maintenance": maintenance_cost(q, mode, "high", p)}
    want = {"dev": suggested_dev(q, p, mode)}
    if q["maintenance"] is not None:
        want["maintenance"] = round_price(price(costs["maintenance"], p["target_margin"]), p)
    span = {"dev": D(1), "maintenance": q["maintenance"]["months"] / 12 if q["maintenance"] else D(0)}
    complete = True
    for key, label in (("dev", "開發"), ("maintenance", "維護（每年）")):
        if costs[key] is None:
            if o[key] is not None:
                head.append("⚠️ 業者有出維護價，但這份估算沒有維護項目，沒有比")
                complete = False
            continue
        if o[key] is None:
            head.append("⚠️ 沒有業者的{}出價，沒有比".format(label))
            complete = False
            continue
        net = offer_net(o[key], p)
        if key == "maintenance" and o[key]["period"] == "month":
            net *= 12
        if o[key]["tax_included"] is None:
            head.append("⚠️ {}出價沒說含不含稅，先當含稅算".format(label))
        lv = level(net, costs[key], p)
        parts.append([label, money(net, p), money(want[key], p),
                      money(price(costs[key], p["min_margin"]), p), money(costs[key], p),
                      money(net - costs[key], p), pct(margin(net, costs[key])),
                      pct(margin(net, highs[key])), LEVELS[lv]])
        total_net += net * span[key]
        total_cost += costs[key] * span[key]
        gap = net - want[key]
        head.append("{}：{}，毛利率 {}，{} {}；比建議價{} {}".format(
            label, LEVELS[lv], pct(margin(net, costs[key])), "賺" if net >= costs[key] else "賠",
            money(abs(net - costs[key]), p), "多" if gap >= 0 else "少", money(abs(gap), p)))
    if len(parts) == 2:
        lv = level(total_net, total_cost, p)
        text = "合計（開發 + 維護 {} 個月）：{}，毛利率 {}".format(
            q["maintenance"]["months"], LEVELS[lv], pct(margin(total_net, total_cost)))
        head.insert(0, text)
    if not parts:
        return head, []
    out += table(["項目", "業者出價（未稅）", "建議價", "底價", "成本", "賺或賠", "毛利率", "悲觀時毛利率", "結論"], parts)
    out += ["來源：" + ("業者親口說的" if o["source"] == "client" else "業務推測，還沒跟業者確認"), ""]
    if not complete:
        out += ["⚠️ 出價不完整，沒有算合計。", ""]
    if o["dev"] is not None:
        cut = cut_scope(q, offer_net(o["dev"], p), p)
        if cut:
            names = {i["id"]: i["name"] for i in q["items"]}
            out += ["### 想照這個價錢做，要減多少", ""]
            out += ["- 要減 {} 的成本{}".format(money(cut["excess"], p),
                                            "，約 {} 人天".format(num1(cut["days"])) if cut["days"] else "")]
            if cut["items"]:
                out += ["- 先砍：" + "、".join("{} {}".format(i, names[i]) for i in cut["items"])
                        + "（省 {}）".format(money(cut["saved"], p))]
            if not cut["enough"]:
                out += ["- ⚠️ 可緩的項目全砍也不夠，要談價或不接"]
            out += [""]
    return head, out


def render_internal(q, o, p, hours_only):
    title = ["# 內部報價單：{}".format(q["project"]["name"]), "",
             "**只給我方看，不可以寄給業者。**", ""]
    mode = q["delivery"]
    basis = "判斷用的做法：{}".format(MODE_LABEL[mode])
    warn = []
    if o and o["seen_before_estimate"]:
        warn.append("⚠️ 估算前已看到出價，工時可能被帶偏")
    if q["stage"] == "rough":
        warn.append("⚠️ 需求還太模糊，這是粗估，不能產生業者版")
    if hours_only:
        head = ["只估工時，沒有金額（沒給費率）", basis,
                "{} 小時，約 {} 週".format(num1(hours(q["items"], mode, "expected")),
                                      weeks(schedule(q["items"], mode, "expected", p)))]
        if q["maintenance"] is not None:
            head.append("維護另計，每月 {} 小時".format(num1(hours(q["maintenance"]["items"], mode, "expected"))))
        head += warn + [accuracy(mode)]
        return "\n".join(title + ["## 重點", ""] + ["- " + h for h in head] + [""]
                         + hours_section(q, p) + tail_section(q))
    head, offer = offer_section(q, o, p) if o else (["還沒有業者出價可以比"], [])
    head += warn + [basis, accuracy(mode)]
    out = ["## 重點", ""] + ["- " + h for h in head] + [""] + offer
    out += ["## 成本與報價（未稅）", ""]
    rows = []
    for m in MODES:
        cost = dev_cost(q, m, "expected", p)
        days = hours(q["items"], m, "expected") / p["hours_per_day"]
        sug = suggested_dev(q, p, m)
        blocked = q["billing"] == "actual_days" and m != mode
        rows.append([MODE_LABEL[m], num1(days), money(cost, p),
                     "{} 到 {}".format(money(dev_cost(q, m, "low", p), p), money(dev_cost(q, m, "high", p), p)),
                     money(price(cost, p["min_margin"]), p),
                     "不可用（按實際人天請款）" if blocked else money(sug, p),
                     "—" if blocked or not days else money(sug / days, p),
                     "—" if blocked or not sug else pct(margin(sug, dev_cost(q, mode, "expected", p)))])
    out += table(["開發，報價基準", "人天", "成本", "成本範圍", "底價", "建議報價", "換算每人天", "以本案做法計的毛利率"], rows)
    if q["billing"] == "actual_days":
        rate, days, once = daily_offer(q, p)
        out += ["業者版會寫：每日單價 {} × 估計 {} 天{}。".format(
            money(rate, p), num1(days), "，加第三方費用 {}".format(money(once, p)) if once else ""), ""]
    if q["maintenance"] is not None:
        rows = [[MODE_LABEL[m], money(maintenance_cost(q, m, "expected", p), p),
                 money(price(maintenance_cost(q, m, "expected", p), p["min_margin"]), p),
                 money(round_price(price(maintenance_cost(q, m, "expected", p), p["target_margin"]), p), p)]
                for m in MODES]
        out += table(["維護（每年）", "成本", "底價", "建議報價"], rows)
    if q["third_party"]:
        period = {"once": "一次", "monthly": "每月", "yearly": "每年"}
        out += ["## 第三方費用", ""] + table(["項目", "金額", "週期", "誰付"], [
            [t["name"], money(t["amount"], p), period[t["period"]], "業者" if t["payer"] == "client" else "我方"]
            for t in q["third_party"]])
    return "\n".join(title + out + hours_section(q, p) + tail_section(q))


# ---------- 業者版 ----------

def load_client_block(q):
    c = Checker("quote.json")
    b = c.get(q, "client")
    if not isinstance(b, dict):
        raise Bad("quote.json 的 client：還沒填，業者版要用它（欄位見 references/quote-json.md）")
    for k in ("scope", "exclusions", "assumptions", "acceptance"):
        c.items(b, k, "client.", str)
    if not b.get("scope"):
        c.err("client.scope", "至少要有一項")
    c.text(b, "warranty", "client.")
    c.text(b, "valid_until", "client.")
    pays = c.items(b, "payments", "client.", dict)
    for i, x in enumerate(pays):
        c.text(x, "label", "client.payments[{}].".format(i))
        c.num(x, "percent", "client.payments[{}].".format(i), above=True)
    c.done()
    if pays and sum((x["percent"] for x in pays), D(0)) != 100:
        raise Bad("quote.json 的 client.payments：各期 percent 加起來要剛好 100（不分期就填空陣列）")
    return b


def choose_price(q, p, basis, custom, custom_maint, below):
    if q["stage"] == "rough":
        raise Bad("這份是粗估（stage 是 rough），不產生業者版；需求問清楚、改成 firm 再跑")
    mode = q["delivery"]
    if q["billing"] == "actual_days":
        if basis != mode:
            raise Bad("本案按實際人天請款，只能用實際做法（--basis {}）報價".format(mode))
        if custom_maint is not None:
            raise Bad("本案按實際人天請款，不可以自訂維護價")
    if basis:
        dev = suggested_dev(q, p, basis)
    else:
        dev = custom
    maint = None
    if q["maintenance"] is not None:
        if custom_maint is not None:
            maint = custom_maint
        else:
            maint = round_price(price(maintenance_cost(q, basis or mode, "expected", p), p["target_margin"]), p)
    elif custom_maint is not None:
        raise Bad("這份估算沒有維護項目，不可以給維護價")
    for label, value, cost in (("開發", dev, dev_cost(q, mode, "expected", p)),
                               ("維護", maint, maintenance_cost(q, mode, "expected", p))):
        if value is None:
            continue
        if value <= 0 or value != value.to_integral_value():
            raise Bad("{}價要是大於 0 的整數".format(label))
        if level(value, cost, p) >= 2 and not below:
            raise Bad("{}價低於底價；確定要這樣報，加 --allow-below-floor".format(label))
    return dev, maint


def split_payments(total, pays):
    out, used = [], D(0)
    for i, x in enumerate(pays):
        amt = total - used if i == len(pays) - 1 else (total * x["percent"] / 100).quantize(D(1), ROUND_HALF_UP)
        used += amt
        out.append((x["label"], amt))
    if any(a <= 0 for _, a in out):
        raise Bad("分期後有一期是 0 或負數，請調整 client.payments")
    return out


def render_client(q, b, p, dev, maint):
    """只輸出這裡列出的欄位；quote.json 其他內容一律不帶。回傳（文字, 公開金額）。"""
    d, public = with_tax(dev, p), []

    def show(v):
        public.append(v)
        return money(v, p)

    def bullets(rows):
        return ["- " + r for r in rows] + [""]

    out = ["# 報價單：{}".format(q["project"]["name"]), "",
           "- 客戶：{}".format(q["project"]["client"]), "- 日期：{}".format(q["project"]["date"]),
           "- 有效期限：{}".format(b["valid_until"]), "", "## 功能範圍", ""] + bullets(b["scope"])
    if b["exclusions"]:
        out += ["## 不包含", ""] + bullets(b["exclusions"])
    if b["assumptions"]:
        out += ["## 前提", ""] + bullets(b["assumptions"])
    w = [weeks(schedule(q["items"], q["delivery"], c, p)) for c in ("expected", "high")]
    out += ["## 時程", "", "約 {} 週，自雙方確認範圍後起算；不含國定假日。".format(
        w[0] if w[0] == w[1] else "{} 到 {}".format(*w)), ""]
    out += ["## 開發費用", ""]
    if q["billing"] == "actual_days":
        rate_day, days, once = daily_offer(q, p)
        out += ["以下是估計總額，實際依投入天數請款。", ""]
        rows = [["每日單價（未稅）", show(rate_day)], ["估計投入天數", "{} 天".format(num1(days))]]
        if once:
            rows.append(["第三方費用（一次，未稅）", show(once)])
        out += table(["計價方式", ""], rows)
    rate = "{:f}".format((p["tax_rate"] * 100).normalize())
    out += table(["項目", "金額"], [["未稅小計", show(d["net"])], ["稅額（{}%）".format(rate), show(d["tax"])],
                                ["**含稅總額**", show(d["gross"])]])
    if b["payments"] and q["billing"] == "fixed":
        out += ["### 付款", ""] + table(["期別", "含稅金額"], [
            [label, show(a)] for label, a in split_payments(d["gross"], b["payments"])])
    if maint is not None:
        m, mt = q["maintenance"], with_tax(maint, p)
        out += ["## 維護方案", "", "期間：{} 個月；以下是每年的費用。".format(m["months"]), ""]
        out += table(["項目", "每年金額"], [["未稅小計", show(mt["net"])], ["稅額（{}%）".format(rate), show(mt["tax"])],
                                        ["**含稅總額**", show(mt["gross"])]])
        if m["included"]:
            out += ["包含：", ""] + bullets(m["included"])
        if m["excluded"]:
            out += ["不包含：", ""] + bullets(m["excluded"])
        out += ["超出範圍：" + m["overage"], ""]
    theirs = [t for t in q["third_party"] if t["payer"] == "client"]
    if theirs:
        period = {"once": "一次", "monthly": "每月", "yearly": "每年"}
        out += ["## 由客戶另外支付的第三方費用", ""] + table(["項目", "估計金額", "週期"], [
            [t["name"], show(t["amount"]), period[t["period"]]] for t in theirs])
    if b["acceptance"]:
        out += ["## 驗收條件", ""] + bullets(b["acceptance"])
    out += ["## 保固", "", b["warranty"], ""]
    return "\n".join(out), public


# ---------- 洩漏檢查 ----------

KEYWORDS = ("成本", "毛利", "利潤", "底價", "人天", "人日", "工時", "日薪", "時薪", "AI 費用", "AI 用量",
            "搭配 AI", "純人工", "樂觀", "悲觀", "業務推測", "加成", "margin", "markup", "cost")
CN_DIGIT = {"零": 0, "〇": 0, "一": 1, "二": 2, "兩": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9}
CN_UNIT = {"十": 10, "百": 100, "千": 1000}
SCALE = {"億": D(10) ** 8, "百萬": D(10) ** 6, "萬": D(10) ** 4, "千": D(1000), "k": D(1000), "K": D(1000),
         "m": D(10) ** 6, "M": D(10) ** 6, "": D(1)}
TOKEN = re.compile(r"(\d[\d,，]*(?:\.\d+)?)\s*(億|百萬|萬|千|[kKmM](?![a-zA-Z]))?")
CN_PLAIN = re.compile(r"(?<![萬億])[一二兩三四五六七八九][零〇一二兩三四五六七八九十百千]*[百千][零〇一二兩三四五六七八九十百千]*(?![零〇一二兩三四五六七八九十百千]*\s*[萬億])")
CN_TOKEN = re.compile(r"([零〇一二兩三四五六七八九十百千]+)\s*(萬|億)([零〇一二兩三四五六七八九十百千]*)")
# 「10 萬筆資料」是數量，不是錢
COUNT_UNIT = re.compile(r"\s*(?:筆|人(?!民)|次|個|名|件|則|張|位|家|戶|檔|用戶|會員|使用者|字|種|台(?!幣)|支|條)")
PERCENT = re.compile(r"(\d+(?:\.\d+)?)\s*[%％]")
CHENG = re.compile(r"([一二兩三四五六七八九])成([一二三四五六七八九半])?")


def cn_number(s):
    total, cur = 0, 0
    for ch in s:
        if ch in CN_DIGIT:
            cur = CN_DIGIT[ch]
        else:
            total += (cur or 1) * CN_UNIT[ch]
            cur = 0
    return D(total + cur)


def amounts_in(line):
    """回傳 [(值, 最後一位的單位, 原文)]。"""
    out = []
    for m in CN_PLAIN.finditer(line):
        if not COUNT_UNIT.match(line, m.end()):
            out.append((cn_number(m.group(0)), D(1), m.group(0)))
    for m in TOKEN.finditer(line):
        if COUNT_UNIT.match(line, m.end()):
            continue
        digits = re.sub("[,，]", "", m.group(1))
        scale = SCALE[m.group(2) or ""]
        places = len(digits.split(".")[1]) if "." in digits else 0
        out.append((D(digits) * scale, scale / D(10) ** places, m.group(0).strip()))
    for m in CN_TOKEN.finditer(line):
        if COUNT_UNIT.match(line, m.end()):
            continue
        scale = SCALE[m.group(2)]
        value, unit = cn_number(m.group(1)) * scale, scale
        if m.group(3):
            rest = m.group(3)
            # 「八十五萬七」口語是 857,000
            extra = D(CN_DIGIT[rest]) * scale / 10 if len(rest) == 1 and rest in CN_DIGIT else cn_number(rest)
            value, unit = value + extra, scale / 10 if len(rest) == 1 else D(1)
        out.append((value, unit, m.group(0)))
    return out


def percents_in(line):
    out = [(D(m.group(1)) / 100, D(1) / (D(10) ** (2 + len(m.group(1).partition(".")[2]))), m.group(0))
           for m in PERCENT.finditer(line)]
    for m in CHENG.finditer(line):
        extra = D(5) if m.group(2) == "半" else D(CN_DIGIT[m.group(2)]) if m.group(2) else D(0)
        out.append((D(CN_DIGIT[m.group(1)]) / 10 + extra / 100, D("0.01"), m.group(0)))
    return out


def internal_values(q, o, p, dev, maint):
    """不可以出現在業者版的金額與比率：[(名稱, 值)]。"""
    vals, rates = [], [("目標毛利率", p["target_margin"]), ("最低毛利率", p["min_margin"])]
    for r in p["roles"].values():
        vals.append((r["label"] + "日成本", r["daily_cost"]))
    vals.append(("AI 每小時費用", p["ai_hourly_cost"]))
    for t in q["third_party"]:
        if t["payer"] == "us":
            vals.append(("我方付的 " + t["name"], t["amount"]))
    delivery = q["delivery"]
    for label, fn, chosen in (("開發", dev_cost, dev), ("維護", maintenance_cost, maint)):
        if fn(q, delivery, "expected", p) is None:
            continue
        for m in MODES:
            tag = label + "（" + MODE_LABEL[m] + "）"
            for case, cname in (("low", "樂觀"), ("expected", "期望"), ("high", "悲觀")):
                vals.append((tag + cname + "成本", fn(q, m, case, p)))
            cost = fn(q, m, "expected", p)
            for name, rate in (("建議價", p["target_margin"]), ("底價", p["min_margin"])):
                raw = price(cost, rate)
                # 選定的報價（與它進位前的值）是公開數字，不比
                if name == "建議價" and round_price(raw, p) == chosen:
                    continue
                vals += [(tag + name, raw), (tag + name, round_price(raw, p))]
        cost = fn(q, delivery, "expected", p)
        if chosen:
            rates.append((label + "實際毛利率", margin(chosen, cost)))
            vals.append((label + "利潤", chosen - cost))
    days = {m: hours(q["items"], m, "expected") / p["hours_per_day"] for m in MODES}
    for m, d in days.items():
        if d and not (q["billing"] == "actual_days" and m == delivery):
            vals.append(("每人天單價（" + MODE_LABEL[m] + "）", dev / d))
    for key, label, chosen in (("dev", "業者開發出價", dev), ("maintenance", "業者維護出價", maint)):
        if o and o[key]:
            net = offer_net(o[key], p)
            # 就照業者的出價報時，那個數字本來就要寫在報價單上
            shown = (chosen, with_tax(chosen, p)["gross"]) if chosen else ()
            vals += [(label, v) for v in (o[key]["amount"], net) if all(abs(v - s) >= 1 for s in shown)]
    return vals, rates


def scan(text, vals, rates, public, allow, accept):
    """回傳 [(行號, 原因, 那一行)]。"""
    found, public = [], set(public)
    for n, line in enumerate(text.splitlines(), 1):
        bare = line
        for a in allow:
            bare = bare.replace(a, "")
        low = re.sub(r"\s+", " ", bare).lower()
        for k in KEYWORDS:
            pattern = r"\b" + k + r"\b" if k.isascii() else re.escape(k.lower())
            if re.search(pattern, low):
                found.append((n, "內部用語「{}」".format(k), line))
        for value, unit, raw in amounts_in(line):
            if value < 100 or value in accept:
                continue
            for name, v in vals:
                same = abs(v - value) < D("0.5") if value in public else abs(v - value) <= unit / 2
                if v >= 100 and same:
                    why = "跟公開數字相同，請人判斷" if value in public else "內部數字"
                    found.append((n, "{}：「{}」等於{}".format(why, raw, name), line))
        for value, unit, raw in percents_in(line):
            if value * 100 in accept or line.startswith("| 稅額（"):
                continue
            for name, v in rates:
                if v > 0 and abs(v - value) <= unit / 2:
                    found.append((n, "內部比率：「{}」等於{}".format(raw, name), line))
    return found


# ---------- 指令 ----------

def warn_git(folder):
    for d in [folder.resolve()] + list(folder.resolve().parents):
        if (d / ".git").exists():
            print("⚠️ 這個目錄在 git repo 裡（{}），內部報價單別 commit 進去".format(d))
            return


def cmd_home(_):
    print(home())


def cmd_calc(a):
    folder = Path(a.version)
    if (folder / "client.md").exists():
        raise Bad("這一版已經產生業者版，不覆蓋；先跑 quote.py next 開新版")
    p = load_profile(a.hours_only)
    q = load_quote(folder, p["roles"])
    o = load_offer(folder)
    text = render_internal(q, o, p, a.hours_only)
    (folder / "internal.md").write_text(text, encoding="utf-8")
    print(text.split("## 重點", 1)[1].split("\n## ", 1)[0].strip())
    print("\n✅ 內部報價單：{}".format(folder / "internal.md"))
    if a.hours_only and (folder / "offer.json").exists():
        print("⚠️ 只估工時，沒有拿業者出價來比")
    warn_git(folder)


def as_decimal(s):
    try:
        v = D(s.replace(",", ""))
    except ArithmeticError:
        raise argparse.ArgumentTypeError("要填數字：" + s)
    if not v.is_finite():
        raise argparse.ArgumentTypeError("要填數字：" + s)
    return v


def cmd_client(a):
    folder = Path(a.version)
    if (folder / "client.md").exists():
        raise Bad("這一版已經有業者版，不覆蓋；先跑 quote.py next 開新版")
    p = load_profile(False)
    q = load_quote(folder, p["roles"])
    b = load_client_block(q)
    dev, maint = choose_price(q, p, a.basis, a.price, a.maintenance_price, a.allow_below_floor)
    text, public = render_client(q, b, p, dev, maint)
    (folder / "client.md").write_text(text, encoding="utf-8")
    (folder / "client-price.json").write_text(json.dumps({
        "dev": str(dev), "maintenance": None if maint is None else str(maint),
        "public": [str(v) for v in public]}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("業者版：{}（還沒檢查，先跑 quote.py check）".format(folder / "client.md"))


def cmd_check(a):
    folder = Path(a.version)
    p = load_profile(False)
    q, o = load_quote(folder, p["roles"]), load_offer(folder)
    meta = load(folder / "client-price.json")
    dev = D(meta["dev"])
    maint = None if meta["maintenance"] is None else D(meta["maintenance"])
    try:
        text = (folder / "client.md").read_text(encoding="utf-8")
    except FileNotFoundError:
        raise Bad("還沒有 client.md")
    vals, rates = internal_values(q, o, p, dev, maint)
    found = scan(text, vals, rates, [D(v) for v in meta["public"]], a.allow, set(a.accept_equal))
    for w in a.allow:
        print("已放行的詞：" + w)
    for v in a.accept_equal:
        print("已放行的數字：{}".format(v))
    if found:
        for n, why, line in found:
            print("第 {} 行：{}\n    {}".format(n, why, line.strip()))
        raise Bad("業者版可能帶到內部資訊，共 {} 處，先不要寄".format(len(found)))
    print("✅ 沒掃到內部用語與內部數字（比對了 {} 個值；小於 100 的數字不比）".format(len(vals) + len(rates)))


def versions(root):
    found = [(int(d.name[1:]), d) for d in Path(root).glob("v*") if re.fullmatch(r"v\d+", d.name) and d.is_dir()]
    return [d for _, d in sorted(found)]


def cmd_next(a):
    have = versions(a.root)
    if not have:
        raise Bad("{} 底下沒有 v1 這種版本目錄".format(a.root))
    new = Path(a.root) / "v{}".format(int(have[-1].name[1:]) + 1)
    new.mkdir()
    for name in ("requirements.md", "quote.json", "offer.json"):
        if (have[-1] / name).exists():
            (new / name).write_bytes((have[-1] / name).read_bytes())
    print(new)


def cmd_diff(a):
    p = load_profile(a.hours_only)
    old, new = (load_quote(x, p["roles"]) for x in (a.old, a.new))
    A, B = ({i["id"]: i for i in q["items"]} for q in (old, new))
    print("兩版都用現在的 profile.json 算。")
    for label, ids in (("新增", [i for i in B if i not in A]), ("拿掉", [i for i in A if i not in B])):
        for i in ids:
            print("- {}：{} {}".format(label, i, (B if label == "新增" else A)[i]["name"]))
    for i in B:
        if i in A and A[i] != B[i]:
            print("- 改了：{} {}（{}）".format(i, B[i]["name"], "、".join(
                sorted(k for k in set(A[i]) | set(B[i]) if A[i].get(k) != B[i].get(k)))))
    for k in ("delivery", "billing", "third_party", "maintenance"):
        if old[k] != new[k]:
            print("- 改了：" + k)
    for m in MODES:
        h = [hours(q["items"], m, "expected") for q in (old, new)]
        d = [schedule(q["items"], m, "expected", p) for q in (old, new)]
        line = "{}：工時 {} → {} 小時（{:+,.1f}），時程 {} → {} 工作天（{:+d}）".format(
            MODE_LABEL[m], num1(h[0]), num1(h[1]), h[1] - h[0], d[0], d[1], d[1] - d[0])
        if not a.hours_only:
            s = [suggested_dev(q, p, m) for q in (old, new)]
            line += "，開發建議價 {} → {}（{:+,}）".format(money(s[0], p), money(s[1], p), s[1] - s[0])
            y = [maintenance_cost(q, m, "expected", p) for q in (old, new)]
            if y != [None, None]:
                t = [D(0) if v is None else round_price(price(v, p["target_margin"]), p) for v in y]
                line += "，維護每年 {} → {}（{:+,}）".format(money(t[0], p), money(t[1], p), t[1] - t[0])
        print(line)


def cmd_backtest(a):
    p = load_profile(True)
    q = load_quote(a.version, p["roles"])
    actual, c = load(a.actual), Checker("actual.json")
    mode = c.one_of(actual, "mode", MODES)
    by_item = actual.get("items") if isinstance(actual, dict) else None
    if by_item is None:
        c.num(actual, "total_hours", above=True)
    elif not isinstance(by_item, dict) or any(not isinstance(v, D) or v < 0 for v in by_item.values()):
        c.err("items", "要填 {項目編號: 實際小時}")
    c.done()
    ids = {i["id"]: i for i in q["items"]}
    by_type = {}
    if by_item is not None:
        wrong = [k for k in by_item if k not in ids] + [k for k in ids if k not in by_item]
        if wrong:
            raise Bad("actual.json 的 items 跟估算對不上：" + "、".join(wrong))
        total = sum(by_item.values(), D(0))
        for k, v in by_item.items():
            t = by_type.setdefault(ids[k]["type"], [D(0), D(0)])
            t[0] += expected(ids[k][mode])
            t[1] += v
    else:
        total = actual["total_hours"]
    est, low, high = (hours(q["items"], mode, x) for x in ("expected", "low", "high"))
    if not est or not total:
        raise Bad("估計或實際工時是 0，沒辦法比")
    ratio = total / est
    print("{}：估 {} 小時，實際 {} 小時，實際 ÷ 估計 = {:.2f}".format(MODE_LABEL[mode], num1(est), num1(total), ratio))
    print("實際{}樂觀到悲觀的範圍（{}–{}）".format("落在" if low <= total <= high else "超出", num1(low), num1(high)))
    for t, (e, r) in sorted(by_type.items()):
        print("- {}：估 {}，實際 {}{}".format(t, num1(e), num1(r), "，比值 {:.2f}".format(r / e) if e else ""))
    key = hashlib.sha256((str(Path(a.version).resolve()) + mode).encode()).hexdigest()[:16]
    path = home() / "history.jsonl"
    rows = path.read_text(encoding="utf-8").splitlines() if path.exists() else []
    kept = [r for r in rows if r.strip() and json.loads(r).get("id") != key]
    kept.append(json.dumps({"id": key, "date": datetime.date.today().isoformat(), "mode": mode,
                            "estimated": float(est), "actual": float(total), "ratio": float(ratio)}))
    path.write_text("\n".join(kept) + "\n", encoding="utf-8")
    print("✅ 已記進 {}（同一版重跑會取代，不會重複算）".format(path))


def main():
    ap = argparse.ArgumentParser(description="client-quote 的計算、產出與檢查")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("home").set_defaults(fn=cmd_home)
    s = sub.add_parser("calc")
    s.add_argument("version")
    s.add_argument("--hours-only", action="store_true", help="使用者不給費率時用：只出工時與時程")
    s.set_defaults(fn=cmd_calc)
    s = sub.add_parser("client")
    s.add_argument("version")
    g = s.add_mutually_exclusive_group(required=True)
    g.add_argument("--basis", choices=MODES)
    g.add_argument("--price", type=as_decimal, help="談定的未稅開發價")
    s.add_argument("--maintenance-price", type=as_decimal, help="談定的未稅維護價（每年）")
    s.add_argument("--allow-below-floor", action="store_true")
    s.set_defaults(fn=cmd_client)
    s = sub.add_parser("check")
    s.add_argument("version")
    s.add_argument("--allow", action="append", default=[], help="放行一個詞，例如業者要的「成本報表」功能")
    s.add_argument("--accept-equal", action="append", default=[], type=as_decimal, help="放行一個人看過的數字")
    s.set_defaults(fn=cmd_check)
    s = sub.add_parser("next")
    s.add_argument("root")
    s.set_defaults(fn=cmd_next)
    s = sub.add_parser("diff")
    s.add_argument("old")
    s.add_argument("new")
    s.add_argument("--hours-only", action="store_true")
    s.set_defaults(fn=cmd_diff)
    s = sub.add_parser("backtest")
    s.add_argument("version")
    s.add_argument("actual")
    s.set_defaults(fn=cmd_backtest)
    args = ap.parse_args()
    try:
        args.fn(args)
    except Bad as e:
        print("❌ {}".format(e), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
