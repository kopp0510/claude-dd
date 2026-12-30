#!/usr/bin/env python3
"""client-quote 兩支腳本的測試。用 subprocess 跑真的指令，不 import（免得留下 __pycache__）。

所有案例都把 CLIENT_QUOTE_HOME 指到暫存目錄，不碰使用者的 ~/.config/client-quote。
"""
import copy
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent

PROFILE = {
    "currency": "TWD", "hours_per_day": 8, "target_margin": 0.3, "min_margin": 0.2, "tax_rate": 0.05,
    "ai_hourly_cost": 125, "round_to": 1,
    "roles": {"eng": {"label": "工程師", "daily_cost": 6000, "people": 1}},
}


def item(iid, human, assisted=None, agent=0, **kw):
    """human / assisted / agent 給單一時數時，三點都用同一個值。"""
    def three(v):
        return v if isinstance(v, list) else [v, v, v]
    out = {"id": iid, "name": "項目" + iid, "requirements": ["R1"], "type": "crud", "role": "eng",
           "human": three(human), "assisted": three(human if assisted is None else assisted),
           "agent": three(agent), "depends_on": [], "deferrable": False, "wait_days": 0}
    out.update(kw)
    return out


# 100 人天 × 6,000 = 60 萬；搭配 AI 是 70 人天 = 42 萬，加 AI 80 小時 × 125 = 1 萬，共 43 萬
QUOTE = {
    "project": {"name": "訂單系統", "client": "範例公司", "date": "2030-01-02"},
    "stage": "firm", "billing": "fixed", "delivery": "human",
    "requirements": [{"id": "R1", "text": "可以下訂單", "source": "需求.md", "certainty": "stated"}],
    "items": [item("W1", 800, 560, 80)],
    "third_party": [], "risks": [], "open_questions": [],
    "maintenance": {"months": 12, "items": [{"name": "修 bug", "role": "eng", "human": [16, 16, 16],
                                             "assisted": [16, 16, 16], "agent": [0, 0, 0]}],
                    "included": ["修 bug"], "excluded": ["新功能"], "overage": "另外報價"},
    "client": {"scope": ["下訂單"], "exclusions": ["手機 App"], "assumptions": ["客戶提供商品資料"],
               "acceptance": ["可以完成一筆訂單"], "warranty": "驗收後 3 個月", "valid_until": "2030-02-01",
               "payments": [{"label": "簽約", "percent": 33}, {"label": "測試版", "percent": 33},
                            {"label": "驗收", "percent": 34}]},
}
OFFER = {"dev": {"amount": 700000, "tax_included": False},
         "maintenance": {"amount": 100000, "tax_included": False, "period": "year"},
         "source": "client", "seen_before_estimate": False}


class Base(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.v = self.tmp / "quote" / "v1"
        self.v.mkdir(parents=True)
        self.env = dict(os.environ, CLIENT_QUOTE_HOME=str(self.home), PYTHONIOENCODING="utf-8",
                        PYTHONDONTWRITEBYTECODE="1")

    def run_script(self, script, *args):
        r = subprocess.run([sys.executable, str(HERE / script)] + [str(a) for a in args], env=self.env,
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, encoding="utf-8", timeout=60)
        self.assertNotIn("Traceback", r.stderr)
        return r.returncode, r.stdout, r.stderr

    def write(self, quote=None, offer=None, profile=None, folder=None):
        folder = folder or self.v
        (self.home / "profile.json").write_text(json.dumps(PROFILE if profile is None else profile), "utf-8")
        (folder / "quote.json").write_text(json.dumps(QUOTE if quote is None else quote), "utf-8")
        if offer:
            (folder / "offer.json").write_text(json.dumps(offer), "utf-8")
        elif (folder / "offer.json").exists():
            (folder / "offer.json").unlink()

    def ok(self, *args):
        code, out, err = self.run_script("quote.py", *args)
        self.assertEqual(code, 0, err)
        return out

    def bad(self, needle, *args):
        code, out, err = self.run_script("quote.py", *args)
        self.assertEqual(code, 1, out)
        self.assertIn(needle, out + err)
        return out + err

    def internal(self):
        return (self.v / "internal.md").read_text("utf-8")

    def client(self):
        return (self.v / "client.md").read_text("utf-8")


def changed(base, **kw):
    out = copy.deepcopy(base)
    out.update(copy.deepcopy(kw))
    return out


class Calc(Base):
    def test_hand_computed_case(self):
        self.write(offer=OFFER)
        out = self.ok("calc", self.v)
        text = self.internal()
        self.assertIn("TWD 857,143", text)              # 60 萬 ÷ 0.7
        self.assertIn("TWD 614,286", text)              # 43 萬 ÷ 0.7
        self.assertIn("TWD 750,000", text)              # 底價 60 萬 ÷ 0.8
        self.assertIn("TWD 8,571", text)                # 每人天
        self.assertIn("開發：低於底線，毛利率 14.3%，賺 TWD 100,000；比建議價少 TWD 157,143", out)
        self.assertIn("維護（每年）：接了會賠，毛利率 -44.0%，賠 TWD 44,000", out)
        # 合計：80 萬對 74.4 萬 = 7%
        self.assertIn("合計（開發 + 維護 12 個月）：低於底線，毛利率 7.0%", out)
        # 70 萬 × 0.7 = 49 萬，要減 11 萬 = 18.3 人天
        self.assertIn("要減 TWD 110,000 的成本，約 18.3 人天", text)

    def test_pert_and_range(self):
        self.write(changed(QUOTE, items=[item("W1", [80, 160, 480])], maintenance=None))
        self.ok("calc", self.v)
        text = self.internal()
        self.assertIn("200.0（80.0–480.0）", text)       # (80 + 640 + 480) / 6
        self.assertIn("TWD 60,000 到 TWD 360,000", text)

    def test_levels_at_boundaries(self):
        for amount, want in ((857143, "可以接，"), (750000, "可以接，但低於目標毛利"), (749999, "低於底線"),
                             (600000, "低於底線"), (599999, "接了會賠")):
            with self.subTest(amount=amount):
                self.write(changed(QUOTE, maintenance=None),
                           changed(OFFER, dev={"amount": amount, "tax_included": False}, maintenance=None))
                self.assertIn("開發：" + want, self.ok("calc", self.v))
        # 剛好等於建議價：成本 70 萬、毛利率 30% → 100 萬
        self.write(changed(QUOTE, items=[item("W1", 5600)], maintenance=None),
                   changed(OFFER, dev={"amount": 6000000, "tax_included": False}, maintenance=None))
        self.assertIn("開發：可以接，毛利率 30.0%", self.ok("calc", self.v))

    def test_tax_included_offer(self):
        for tax, net in ((True, "666,667"), (None, "666,667"), (False, "700,000")):
            with self.subTest(tax=tax):
                self.write(changed(QUOTE, maintenance=None),
                           changed(OFFER, dev={"amount": 700000, "tax_included": tax}, maintenance=None))
                out = self.ok("calc", self.v)
                self.assertIn("| 開發 | TWD {} |".format(net), self.internal())
                self.assertEqual("沒說含不含稅" in out, tax is None)

    def test_monthly_maintenance_offer(self):
        self.write(offer=changed(OFFER, maintenance={"amount": 10000, "tax_included": False, "period": "month"}))
        self.assertIn("賠 TWD 24,000", self.ok("calc", self.v))

    def test_delivery_decides_the_verdict(self):
        offer = changed(OFFER, dev={"amount": 500000, "tax_included": False}, maintenance=None)
        got = {}
        for mode in ("human", "assisted"):
            self.write(changed(QUOTE, delivery=mode, maintenance=None), offer)
            got[mode] = self.ok("calc", self.v)
        self.assertIn("開發：接了會賠", got["human"])
        self.assertIn("判斷用的做法：純人工", got["human"])
        self.assertIn("開發：低於底線", got["assisted"])      # 50 萬對 43 萬 = 14%
        self.assertIn("判斷用的做法：搭配 AI", got["assisted"])

    def test_third_party_paid_by_us_counts_in_both_modes(self):
        tp = [{"name": "授權", "amount": 50000, "period": "once", "payer": "us"},
              {"name": "主機", "amount": 1000, "period": "monthly", "payer": "us"},
              {"name": "網域", "amount": 500, "period": "yearly", "payer": "us"},
              {"name": "簡訊", "amount": 9999, "period": "once", "payer": "client"}]
        self.write(changed(QUOTE, third_party=tp))
        self.ok("calc", self.v)
        text = self.internal()
        self.assertIn("| 純人工 | 100.0 | TWD 650,000 |", text)
        self.assertIn("| 搭配 AI | 70.0 | TWD 480,000 |", text)
        self.assertIn("| 純人工 | TWD 156,500 |", text)     # 144,000 + 12,000 + 500

    def test_cut_scope_respects_dependencies(self):
        items = [item("W1", 400), item("W2", 240, deferrable=True), item("W3", 160, deferrable=True,
                                                                        depends_on=["W2"])]
        self.write(changed(QUOTE, items=items, maintenance=None), changed(OFFER, maintenance=None))
        self.ok("calc", self.v)
        # 要省 11 萬：W2 比較大，但 W3 靠它，只能先砍 W3（12 萬）
        self.assertIn("先砍：W3 項目W3（省 TWD 120,000）", self.internal())
        items[1]["deferrable"] = items[2]["deferrable"] = False
        self.write(changed(QUOTE, items=items, maintenance=None), changed(OFFER, maintenance=None))
        self.ok("calc", self.v)
        self.assertIn("全砍也不夠", self.internal())

    def test_schedule(self):
        items = [item("W1", 40), item("W2", 40), item("W3", 40, depends_on=["W1"], wait_days=10)]
        for people, days in ((1, 20), (2, 20), (0.5, 30)):
            # 1 人：W1 到第 5 天，W2 到第 10 天，W3 等到第 15 天才能開始，第 20 天完成
            with self.subTest(people=people):
                p = copy.deepcopy(PROFILE)
                p["roles"]["eng"]["people"] = people
                self.write(changed(QUOTE, items=items), profile=p)
                self.ok("calc", self.v)
                self.assertIn("| 純人工 | {} 工作天".format(days), self.internal())
        p = copy.deepcopy(PROFILE)
        self.write(changed(QUOTE, items=[item("W1", 40), item("W2", 40)]), profile=p)
        self.ok("calc", self.v)
        self.assertIn("| 純人工 | 10 工作天", self.internal())
        p["roles"]["eng"]["people"] = 2
        self.write(changed(QUOTE, items=[item("W1", 40), item("W2", 40)]), profile=p)
        self.ok("calc", self.v)
        self.assertIn("| 純人工 | 5 工作天", self.internal())

    def test_hours_only_shows_no_money(self):
        p = {"hours_per_day": 8, "roles": {"eng": {"label": "工程師", "people": 1}}}
        self.write(offer=OFFER, profile=p)
        self.bad("daily_cost", "calc", self.v)
        self.ok("calc", self.v, "--hours-only")
        text = self.internal()
        self.assertIn("800.0（800.0–800.0）", text)
        self.assertIn("維護另計，每月 16.0 小時", text)
        self.assertNotIn("粗估", text)
        for word in ("TWD", "成本", "報價（", "毛利", "700,000"):
            self.assertNotIn(word, text)
        self.write(changed(QUOTE, stage="rough"), changed(OFFER, seen_before_estimate=True), p)
        out = self.ok("calc", self.v, "--hours-only")
        self.assertIn("這是粗估", out)
        self.assertIn("估算前已看到出價", out)
        self.assertNotIn("700,000", self.internal())

    def test_seen_before_estimate_is_reported(self):
        self.write(offer=changed(OFFER, seen_before_estimate=True))
        self.assertIn("估算前已看到出價", self.ok("calc", self.v))
        self.write(offer=OFFER)
        self.assertNotIn("估算前已看到出價", self.ok("calc", self.v))


class Validation(Base):
    def test_every_required_field(self):
        quote = changed(QUOTE, third_party=[{"name": "x", "amount": 1, "period": "once", "payer": "us"}])
        cases = []
        for base, name, nested in (
                (PROFILE, "profile", [("roles", "eng")]),
                (quote, "quote", [("project",), ("requirements", 0), ("items", 0), ("third_party", 0),
                                  ("maintenance",), ("maintenance", "items", 0)]),
                (OFFER, "offer", [("dev",), ("maintenance",)])):
            for path in [()] + nested:
                node = base
                for k in path:
                    node = node[k]
                cases += [(name, path, key) for key in node]
        self.assertGreater(len(cases), 50)
        for name, path, key in cases:
            if key == "client" and path == ():
                continue    # 只有業者版才需要
            with self.subTest(file=name, path=path, key=key):
                docs = {"profile": copy.deepcopy(PROFILE), "quote": copy.deepcopy(quote),
                        "offer": copy.deepcopy(OFFER)}
                node = docs[name]
                for k in path:
                    node = node[k]
                del node[key]
                self.write(docs["quote"], docs["offer"], docs["profile"])
                self.bad(key, "calc", self.v)

    def test_bad_values(self):
        def it(**kw):
            return changed(QUOTE, items=[item("W1", 8, **kw)])
        for needle, q in (
                ("由小到大", changed(QUOTE, items=[item("W1", [9, 8, 10])])),
                ("由小到大", changed(QUOTE, items=[item("W1", [8, 8])])),
                ("沒有這個角色", it(role="pm")),
                ("不存在的項目", it(depends_on=["W9"])),
                ("繞成圈", changed(QUOTE, items=[item("W1", 8, depends_on=["W2"]), item("W2", 8, depends_on=["W1"])])),
                ("重複", changed(QUOTE, items=[item("W1", 8), item("W1", 8)])),
                ("true 或 false", it(deferrable="no")),
                ("沒有這條需求", it(requirements=["R9"])),
                ("沒有任何工作項目對應", it(requirements=[])),
                ("沒有地方收", changed(QUOTE, maintenance=None, third_party=[
                    {"name": "主機", "amount": 1, "period": "monthly", "payer": "us"}]))):
            with self.subTest(needle=needle):
                self.write(q)
                self.bad(needle, "calc", self.v)
        for key, value in (("target_margin", 30), ("min_margin", 0.5), ("tax_rate", 5), ("round_to", 0),
                           ("hours_per_day", 0), ("ai_hourly_cost", None), ("target_margin", True)):
            with self.subTest(key=key, value=value):
                self.write(profile=changed(PROFILE, **{key: value}))
                self.bad(key, "calc", self.v)

    def test_nan_is_rejected(self):
        self.write()
        (self.home / "profile.json").write_text(json.dumps(PROFILE).replace("6000", "NaN"), "utf-8")
        self.bad("NaN", "calc", self.v)

    def test_missing_profile(self):
        self.write()
        (self.home / "profile.json").unlink()
        self.bad("找不到", "calc", self.v)


class Client(Base):
    def make(self, quote=None, offer=None, args=("--basis", "human"), profile=None):
        self.write(quote, offer, profile)
        for n in ("client.md", "client-price.json"):
            if (self.v / n).exists():
                (self.v / n).unlink()
        self.ok("client", self.v, *args)

    def test_totals_add_up(self):
        self.make()
        text = self.client()
        # 857,143 + 42,857（5% 四捨五入）= 900,000；33% 兩期各 297,000，最後一期 306,000
        for want in ("| 未稅小計 | TWD 857,143 |", "| 稅額（5%） | TWD 42,857 |", "| **含稅總額** | TWD 900,000 |",
                     "| 簽約 | TWD 297,000 |", "| 測試版 | TWD 297,000 |", "| 驗收 | TWD 306,000 |",
                     "| 未稅小計 | TWD 205,715 |", "| 稅額（5%） | TWD 10,286 |", "| **含稅總額** | TWD 216,001 |"):
            self.assertIn(want, text)
        self.ok("check", self.v)

    def test_last_payment_takes_the_remainder(self):
        self.make(args=("--price", "750001"))
        nums = [int(x.split("TWD ")[1].split(" ")[0].replace(",", "")) for x in self.client().splitlines()
                if x.startswith(("| 簽約", "| 測試版", "| 驗收"))]
        self.assertEqual(sum(nums), 787501)

    def test_internal_and_client_show_the_same_price(self):
        profile = changed(PROFILE, round_to=1000)
        for billing in ("fixed", "actual_days"):
            with self.subTest(billing=billing):
                q = changed(QUOTE, billing=billing)
                if (self.v / "client.md").exists():
                    (self.v / "client.md").unlink()
                self.write(q, OFFER, profile)
                self.ok("calc", self.v)
                self.ok("client", self.v, "--basis", q["delivery"])
                net = re.search(r"未稅小計 [|] (TWD [0-9,]+)", self.client()).group(1)
                row = next(x for x in self.internal().splitlines() if x.startswith("| 開發 |"))
                self.assertEqual(row.split(" | ")[2], net)

    def test_no_instalments(self):
        q = copy.deepcopy(QUOTE)
        q["client"]["payments"] = []
        self.make(q)
        self.assertNotIn("付款", self.client())

    def test_round_up_to_unit(self):
        self.make(profile=changed(PROFILE, round_to=1000))
        self.assertIn("| 未稅小計 | TWD 858,000 |", self.client())
        self.ok("check", self.v)

    def test_exact_price_is_not_rounded_up_again(self):
        self.make(changed(QUOTE, items=[item("W1", 5600)], maintenance=None), profile=changed(PROFILE, round_to=1000))
        self.assertIn("| 未稅小計 | TWD 6,000,000 |", self.client())

    def test_internal_text_never_reaches_client(self):
        q = copy.deepcopy(QUOTE)
        q["requirements"][0].update(text="SECRET1", source="SECRET2", extra="SECRET3")
        q["items"][0].update(name="SECRET4", type="SECRET5", note="SECRET6", unknown="SECRET7")
        q["maintenance"]["items"][0]["name"] = "SECRET8"
        q["third_party"] = [{"name": "SECRET9", "amount": 5000, "period": "once", "payer": "us"},
                            {"name": "簡訊費", "amount": 3000, "period": "yearly", "payer": "client", "note": "SECRET10"}]
        q.update(risks=["SECRET11"], open_questions=["SECRET12"], unknown="SECRET13")
        q["client"]["unknown"] = "SECRET14"
        q["project"]["unknown"] = "SECRET15"
        self.make(q)
        self.assertNotIn("SECRET", self.client())
        self.assertIn("| 簡訊費 | TWD 3,000 | 每年 |", self.client())

    def test_refusals(self):
        self.write(changed(QUOTE, stage="rough"))
        self.bad("粗估", "client", self.v, "--basis", "human")
        q = copy.deepcopy(QUOTE)
        del q["client"]
        self.write(q)
        self.bad("還沒填", "client", self.v, "--basis", "human")
        q = copy.deepcopy(QUOTE)
        q["client"]["payments"][0]["percent"] = 30
        self.write(q)
        self.bad("100", "client", self.v, "--basis", "human")
        self.write()
        self.bad("低於底價", "client", self.v, "--price", "749999")
        self.bad("低於底價", "client", self.v, "--price", "900000", "--maintenance-price", "100000")
        self.assertFalse((self.v / "client.md").exists())
        self.ok("client", self.v, "--price", "749999", "--allow-below-floor")

    def test_actual_days_cannot_bill_human_hours(self):
        q = changed(QUOTE, billing="actual_days", delivery="assisted")
        self.write(q)
        self.ok("calc", self.v)
        self.assertIn("不可用（按實際人天請款）", self.internal())
        self.bad("按實際人天請款", "client", self.v, "--basis", "human")
        self.bad("按實際人天請款", "client", self.v, "--price", "900000")
        self.ok("client", self.v, "--basis", "assisted")
        # 43 萬 ÷ 0.7 ÷ 70 天 = 8,775.5，單價進到百位要看 round_to；這裡 round_to 是 1
        for want in ("估計總額", "| 每日單價（未稅） | TWD 8,776 |", "| 估計投入天數 | 70.0 天 |",
                     "| 未稅小計 | TWD 614,320 |"):
            self.assertIn(want, self.client())
        self.assertNotIn("### 付款", self.client())
        self.ok("check", self.v)
        self.assertIn("每日單價 TWD 8,776 × 估計 70.0 天", self.internal())

    def test_actual_days_keeps_third_party_out_of_the_rate(self):
        q = changed(QUOTE, billing="actual_days", maintenance=None, third_party=[
            {"name": "授權", "amount": 70000, "period": "once", "payer": "us"}])
        self.make(q)
        # 60 萬 ÷ 0.7 ÷ 100 天 = 8,571.4 → 8,572；授權 7 萬 ÷ 0.7 = 10 萬
        for want in ("| 每日單價（未稅） | TWD 8,572 |", "| 第三方費用（一次，未稅） | TWD 100,000 |",
                     "| 未稅小計 | TWD 957,200 |"):
            self.assertIn(want, self.client())
        self.ok("check", self.v)

    def test_issued_version_is_never_overwritten(self):
        self.make()
        (self.v / "requirements.md").write_text("R1", "utf-8")
        self.bad("不覆蓋", "calc", self.v)
        self.bad("不覆蓋", "client", self.v, "--basis", "human")
        out = self.ok("next", self.v.parent)
        self.assertTrue(out.strip().endswith("v2"))
        self.assertEqual(sorted(x.name for x in (self.v.parent / "v2").iterdir()), ["quote.json", "requirements.md"])
        self.ok("calc", self.v.parent / "v2")


class Leak(Base):
    def setUp(self):
        super().setUp()
        self.write(offer=changed(OFFER, source="sales_guess"))
        self.ok("client", self.v, "--basis", "human")
        self.clean = self.client()

    def check_with(self, extra, *args):
        (self.v / "client.md").write_text(self.clean + "\n" + extra + "\n", "utf-8")
        return self.run_script("quote.py", "check", self.v, *args)

    def test_clean_document_passes(self):
        self.assertEqual(self.check_with("")[0], 0)
        for harmless in ("支援 10 萬筆資料", "約六千人使用", "每月 6,000 筆", "頁面 3 秒內開啟", "30 天內回覆", "共 12 個畫面"):
            with self.subTest(harmless=harmless):
                self.assertEqual(self.check_with(harmless)[0], 0)

    def test_every_way_to_write_an_internal_amount(self):
        for s in ("600000", "600,000", "600，000", "60萬", "60 萬", "60.0 萬", "0.6 百萬", "600k", "600 K", "六十萬",
                  "NT$600,000", "750,000", "75萬", "七十五萬", "6,000", "6000", "6千", "六千元",
                  "700,000", "70萬", "614,286", "61.4 萬", "六十一萬四", "六千"):
            with self.subTest(s=s):
                code, out, _ = self.check_with("備註 " + s)
                self.assertEqual(code, 1, "沒抓到：" + s)
                self.assertIn("備註", out)

    def test_ratios(self):
        for s in ("30%", "30 %", "30％", "30.0%", "20%", "三成", "兩成"):
            with self.subTest(s=s):
                self.assertEqual(self.check_with("比例 " + s)[0], 1, "沒抓到：" + s)
        self.assertEqual(self.check_with("系統可用率 99.9%")[0], 0)

    def test_keywords(self):
        for s in ("成本", "毛利", "底價", "人天", "工時", "日薪", "悲觀", "Margin", "our cost"):
            with self.subTest(s=s):
                self.assertEqual(self.check_with("這裡有 " + s)[0], 1)
        self.assertEqual(self.check_with("提供成本報表")[0], 1)
        code, out, _ = self.check_with("提供成本報表", "--allow", "成本報表")
        self.assertEqual(code, 0)
        self.assertIn("已放行的詞：成本報表", out)
        self.assertEqual(self.check_with("提供成本報表，成本很低", "--allow", "成本報表")[0], 1)

    def test_internal_equals_public_needs_a_human(self):
        # 我方付的第三方剛好等於含稅總額
        q = changed(QUOTE, maintenance=None, third_party=[
            {"name": "授權", "amount": 9500, "period": "once", "payer": "us"},
            {"name": "簡訊", "amount": 9500, "period": "once", "payer": "client"}])
        (self.v / "client.md").unlink()
        self.write(q)
        self.ok("client", self.v, "--basis", "human")
        self.bad("跟公開數字相同", "check", self.v)
        self.assertIn("已放行的數字", self.ok("check", self.v, "--accept-equal", "9500"))

    def test_quoting_the_clients_own_price_is_fine(self):
        for tax, args in ((True, "800000"), (False, "840000")):
            with self.subTest(tax=tax):
                (self.v / "client.md").unlink()
                self.write(changed(QUOTE, maintenance=None),
                           changed(OFFER, dev={"amount": 840000, "tax_included": tax}, maintenance=None))
                self.ok("client", self.v, "--price", args)
                self.ok("check", self.v)


class DiffAndHistory(Base):
    def test_diff(self):
        self.write()
        self.ok("next", self.v.parent)
        v2 = self.v.parent / "v2"
        q = changed(QUOTE, items=[item("W1", 880, 560, 80), item("W2", 80, 40)])
        self.write(q, folder=v2)
        out = self.ok("diff", self.v, v2)
        self.assertIn("新增：W2", out)
        self.assertIn("改了：W1 項目W1（human）", out)
        self.assertIn("工時 800.0 → 960.0 小時（+160.0），時程 100 → 120 工作天（+20）", out)
        self.assertIn("TWD 857,143 → TWD 1,028,572（+171,429）", out)

    def test_backtest(self):
        self.write()
        self.assertIn("準確度未驗證", self.ok("calc", self.v))
        f = self.tmp / "actual.json"
        f.write_text(json.dumps({"mode": "human", "items": {"W1": 1000}}), "utf-8")
        out = self.ok("backtest", self.v, f)
        self.assertIn("實際 ÷ 估計 = 1.25", out)
        self.assertIn("超出", out)
        self.ok("backtest", self.v, f)
        history = (self.home / "history.jsonl").read_text("utf-8")
        self.assertEqual(len(history.splitlines()), 1)
        self.assertNotIn("範例公司", history)
        self.assertIn("過往 1 案（純人工），實際 ÷ 估計 = 1.25 到 1.25", self.ok("calc", self.v))
        self.write(changed(QUOTE, delivery="assisted"))
        self.assertIn("準確度未驗證", self.ok("calc", self.v))
        f.write_text(json.dumps({"mode": "human", "items": {"W9": 1}}), "utf-8")
        self.bad("對不上", "backtest", self.v, f)
        f.write_text(json.dumps({"mode": "human", "total_hours": 800}), "utf-8")
        self.assertIn("落在", self.ok("backtest", self.v, f))

    def test_home_follows_environment(self):
        self.assertEqual(self.ok("home").strip(), str(self.home))


W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
S = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
R = 'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
A = 'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"'
P = 'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"'


def make_zip(path, parts):
    with zipfile.ZipFile(path, "w") as z:
        for name, body in parts.items():
            z.writestr(name, body)


class Sources(Base):
    def setUp(self):
        super().setUp()
        self.src = self.tmp / "case"
        self.src.mkdir()
        self.out = self.src / "quote" / "sources"

    def read(self, *args):
        code, out, err = self.run_script("read_sources.py", self.src, "--out", self.out, *args)
        self.assertEqual(code, 0, err)
        return out

    def row(self, out, name):
        rows = [x for x in out.splitlines() if x.startswith("| " + name + " |")]
        self.assertEqual(len(rows), 1, "清單裡沒有 " + name)
        return rows[0]

    def converted(self, name):
        return next(self.out.glob("*" + name + ".txt")).read_text("utf-8")

    def test_office(self):
        def p(t):
            return "<w:p><w:r><w:t>{}</w:t></w:r></w:p>".format(t)
        make_zip(self.src / "a.docx", {
            "word/document.xml": "<w:document {}><w:body>{}<w:tbl><w:tr><w:tc>{}</w:tc><w:tc>{}</w:tc></w:tr></w:tbl>"
                                 "</w:body></w:document>".format(W, p("會員登入"), p("欄位"), p("說明")),
            "word/comments.xml": "<w:comments {}><w:comment>{}</w:comment></w:comments>".format(W, p("要手機版")),
            "word/media/../../evil.png": b"x", "word/media/image1.png": b"png"})
        make_zip(self.src / "b.xlsx", {
            "xl/workbook.xml": '<workbook {} {}><sheets><sheet name="功能" r:id="rId1"/>'
                               '<sheet name="舊版" state="hidden" r:id="rId2"/></sheets></workbook>'.format(S, R),
            "xl/_rels/workbook.xml.rels": '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/>'
                                          '<Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/></Relationships>',
            "xl/sharedStrings.xml": "<sst {}><si><t>匯出報表</t></si></sst>".format(S),
            "xl/worksheets/sheet1.xml": '<worksheet {}><sheetData><row><c r="A1" t="s"><v>0</v></c><c r="B1"><v>12</v>'
                                        '</c><c r="C1"><f>A1</f></c></row></sheetData></worksheet>'.format(S),
            "xl/worksheets/sheet2.xml": '<worksheet {}><sheetData><row><c r="A1" t="inlineStr"><is><t>停用</t></is>'
                                        '</c></row></sheetData></worksheet>'.format(S)})
        slide = "<p:sld {} {}><a:p><a:r><a:t>{{}}</a:t></a:r></a:p></p:sld>".format(P, A)
        make_zip(self.src / "c.pptx", {"ppt/slides/slide{}.xml".format(n): slide.format("第{}頁".format(n))
                                       for n in (10, 2, 1)})
        out = self.read()
        a, b, c = (self.converted(n) for n in ("a.docx", "b.xlsx", "c.pptx"))
        for want in ("會員登入", "| 欄位 | 說明 |", "## 註解\n要手機版"):
            self.assertIn(want, a)
        for want in ("A1=匯出報表 | B1=12 | C1=（公式沒有存結果）", "工作表 舊版（隱藏）\nA1=停用"):
            self.assertIn(want, b)
        self.assertLess(c.index("第2頁"), c.index("第10頁"))
        self.assertIn("內嵌圖片 2 張", self.row(out, "a.docx"))
        self.assertEqual([str(x) for x in self.tmp.rglob("evil.png")], [])

    def test_unreadable_files_are_listed(self):
        (self.src / "壞掉.docx").write_bytes(b"not a zip")
        (self.src / "加密.xlsx").write_bytes(b"\xd0\xcf\x11\xe0" + b"0" * 100)
        (self.src / "錄音.m4a").write_bytes(b"x")
        (self.src / "舊.doc").write_bytes(b"x")
        (self.src / "空.txt").write_bytes(b"")
        make_zip(self.src / "炸彈.docx", {"word/document.xml": '<!DOCTYPE x [<!ENTITY a "b">]><x>&a;</x>'})
        os.symlink(str(self.home), str(self.src / "捷徑"))
        out = self.read()
        for name, why in (("壞掉.docx", "檔案壞掉"), ("加密.xlsx", "密碼"), ("錄音.m4a", "不支援"),
                          ("舊.doc", "docx"), ("炸彈.docx", "DOCTYPE")):
            self.assertIn("| 沒讀到 |", self.row(out, name))
            self.assertIn(why, self.row(out, name))
        self.assertIn("空檔", self.row(out, "空.txt"))
        self.assertIn("不跟過去", self.row(out, "捷徑"))
        self.assertIn("沒讀到 6 個", out)

    def test_prices_are_hidden_until_the_estimate_is_done(self):
        text = ("會員要能登入\n預算大概 70 萬，維護一年 100,000\n可以出七十萬\n支援 10 萬筆訂單\n"
                "NT$ 88,000 上限\n開發費 555000\n")
        (self.src / "會議記錄.md").write_text(text, "utf-8")
        (self.src / "ABC報價單.txt").write_text("總價 987654", "utf-8")
        (self.src / "a.pdf").write_bytes(b"%PDF-1.4")
        (self.src / "b.png").write_bytes(b"png")
        (self.src / "乾淨.md").write_text("只有需求", "utf-8")
        (self.src / "quote" / "v1").mkdir(parents=True)
        (self.src / "quote" / "v1" / "internal.md").write_text("舊的內部報價", "utf-8")
        out = self.read()
        masked = self.converted("會議記錄.md")
        written = "".join(x.read_text("utf-8") for x in self.out.glob("*"))
        for secret in ("70 萬", "100,000", "七十萬", "88,000", "555000", "987654"):
            self.assertNotIn(secret, out + written)
        self.assertIn("會員要能登入", masked)
        self.assertIn("支援 10 萬筆訂單", masked)
        self.assertIn("第 2、3、5、6 行", self.row(out, "會議記錄.md"))
        self.assertIn("先不讀", self.row(out, "ABC報價單.txt"))
        for f in ("a.pdf", "b.png"):
            self.assertIn("先問再讀", self.row(out, f))
        self.assertIn("直接讀", self.row(out, "乾淨.md"))
        self.assertNotIn("internal.md", out)
        after = self.read("--after-estimate")
        self.assertIn("直接讀", self.row(after, "會議記錄.md"))
        self.assertIn("直接讀", self.row(after, "ABC報價單.txt"))
        self.assertEqual((self.src / "會議記錄.md").read_text("utf-8"), text)

    def test_mail_and_encodings(self):
        (self.src / "信.eml").write_bytes(
            "From: a@example.com\nSubject: =?utf-8?b?6ZyA5rGC?=\nMIME-Version: 1.0\n"
            "Content-Type: multipart/mixed; boundary=X\n\n--X\nContent-Type: text/html; charset=utf-8\n\n"
            "<p>要能匯出</p><script>x()</script>\n--X\nContent-Disposition: attachment; filename=\"spec.pdf\"\n\nz\n--X--\n"
            .encode("utf-8"))
        (self.src / "big5.txt").write_bytes("訂單管理".encode("cp950"))
        out = self.read()
        mail = self.converted("信.eml")
        self.assertIn("Subject: 需求", mail)
        self.assertIn("要能匯出", mail)
        self.assertNotIn("x()", mail)
        self.assertIn("spec.pdf", self.row(out, "信.eml"))
        self.assertIn("訂單管理", self.converted("big5.txt"))

    def test_empty_folder(self):
        self.assertEqual(self.run_script("read_sources.py", self.src, "--out", self.out)[0], 1)


if __name__ == "__main__":
    unittest.main()
