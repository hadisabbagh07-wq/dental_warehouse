"""The always-on bot: paper trades on live prices and sends every trade as an alert.

It never sends an order to an exchange and needs no exchange key.
"""
from __future__ import annotations

import http.client
import json
import os
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Callable

import pandas as pd

from .history import COLUMNS, is_tradeable, segments
from .news import News, http_get, read_news
from .portfolio import BAR, Portfolio, Position, Trade
from .strategies import enabled, market_is_up, signals

API = "https://data-api.binance.vision/api/v3"  # Binance's public market data, no key
STRATEGY_NAMES = {
    "core": "الاتجاه الطويل",
    "breakout": "اختراق القمة", "momentum": "الزخم",
    "pullback": "الارتداد من هبوط", "squeeze": "انفجار بعد هدوء",
}
REASONS = {"stop": "وقف الخسارة", "signal": "إشارة خروج", "time": "انتهت مدة الصفقة", "delisted": "شطب العملة"}


class BinanceMarket:
    def _get(self, path: str, **query):
        return json.loads(http_get(f"{API}/{path}?{urllib.parse.urlencode(query)}"))

    def prices(self) -> dict[str, float]:
        return {row["symbol"]: float(row["price"]) for row in self._get("ticker/price")}

    def most_traded(self, count: int) -> list[str]:
        rows = [r for r in self._get("ticker/24hr", type="MINI") if is_tradeable(r["symbol"])]
        rows.sort(key=lambda r: float(r["quoteVolume"]), reverse=True)
        return [r["symbol"] for r in rows[:count]]

    def candles(self, symbol: str, bars: int, now: pd.Timestamp) -> pd.DataFrame:
        """The last closed candles, oldest first, since the coin's latest relaunch."""
        rows: list = []
        while len(rows) < bars:
            end = {"endTime": rows[0][0] - 1} if rows else {}
            page = self._get("klines", symbol=symbol, interval="4h", limit=min(1000, bars - len(rows)), **end)
            if not page:
                break
            rows = page + rows
        frame = pd.DataFrame([[r[i] for i in (1, 2, 3, 4, 5, 7)] for r in rows], columns=COLUMNS).astype(float)
        frame.index = pd.DatetimeIndex(pd.to_datetime([r[0] for r in rows], unit="ms", utc=True), name="time")
        return segments(frame[frame.index + BAR <= now])[-1]


def telegram(text: str) -> None:
    """Send when TELEGRAM_TOKEN and TELEGRAM_CHAT_ID are set; always print."""
    print(text, "\n", flush=True)
    token, chat = os.environ.get("TELEGRAM_TOKEN"), os.environ.get("TELEGRAM_CHAT_ID")
    if not token or not chat:
        return
    body = urllib.parse.urlencode({"chat_id": chat, "text": text}).encode()
    try:
        urllib.request.urlopen(f"https://api.telegram.org/bot{token}/sendMessage", body, timeout=20).close()
    except OSError as error:  # the token is in the URL: print the type only
        print(f"Telegram failed: {type(error).__name__}", flush=True)


def price_text(value: float) -> str:
    return f"{value:,.2f}" if value >= 100 else f"{value:.6g}"


def buy_text(p: Position, equity: float) -> str:
    stop = f"وقف الخسارة: {price_text(p.stop)} ({p.stop / p.entry_price - 1:.1%})"
    if p.stop <= 0:
        stop = "الخروج: عند إغلاق يومي تحت المتوسط الطويل (بلا وقف ثابت)"
    return (
        f"🟢 شراء {p.symbol}\n"
        f"الاستراتيجية: {STRATEGY_NAMES[p.strategy]}\n"
        f"السعر: {price_text(p.entry_price)}\n"
        f"{stop}\n"
        f"الحجم: {p.cost:,.2f} USDT ({p.cost / equity:.0%} من الرصيد)"
    )


def sell_text(t: Trade) -> str:
    return (
        f"{'✅' if t.profit > 0 else '🔴'} بيع {t.symbol}: {t.percent:+.2%} ({t.profit:+,.2f} USDT)\n"
        f"الدخول {price_text(t.entry_price)} ← الخروج {price_text(t.exit_price)}\n"
        f"السبب: {REASONS[t.reason]}"
    )


class Bot:
    def __init__(
        self, config: dict, state_file: Path, market,
        news: Callable[[pd.Timestamp], News], notify: Callable[[str], None],
    ):
        self.config, self.state_file, self.market = config, state_file, market
        self.news, self.notify = news, notify
        self.book = Portfolio(config)
        self.decided: pd.Timestamp | None = None  # close time of the last candle handled
        if state_file.exists():
            saved = json.loads(state_file.read_text(encoding="utf-8"))
            self.book = Portfolio.from_dict(config, saved["book"])
            self.decided = saved["decided"] and pd.Timestamp(saved["decided"])

    def save(self) -> None:
        self.state_file.parent.mkdir(parents=True, exist_ok=True)
        data = {"decided": self.decided and str(self.decided), "book": self.book.to_dict()}
        temporary = self.state_file.with_suffix(".tmp")
        temporary.write_text(json.dumps(data, indent=1), encoding="utf-8")
        temporary.replace(self.state_file)  # a crash never leaves half a file

    def _sell(self, symbol: str, price: float, now: pd.Timestamp, reason: str) -> None:
        self.notify(sell_text(self.book.sell(symbol, price, now, reason)))
        self.save()

    def step(self, now: pd.Timestamp) -> None:
        """One round: stops first, then a full decision when a new candle has closed."""
        prices = self.market.prices()
        for symbol, position in list(self.book.positions.items()):
            if symbol not in prices:
                self._sell(symbol, position.last_price, now, "delisted")
            elif prices[symbol] <= position.stop:
                self._sell(symbol, prices[symbol], now, "stop")
        closed = now.floor("4h")
        if self.decided is None or closed > self.decided:
            self._decide(now, closed, prices)
            self.decided = closed
        self.save()

    def _decide(self, now: pd.Timestamp, closed: pd.Timestamp, prices: dict[str, float]) -> None:
        settings, live = self.config["market"], self.config["live"]
        params = self.config["strategies"]
        core = [(s, n) for n in enabled(self.config) for s in params[n].get("symbols", []) if s in prices]
        others = [n for n in enabled(self.config) if "symbols" not in params[n]]
        wanted = {"BTCUSDT"} | {s for s, _ in core}
        if others:
            wanted |= set(self.market.most_traded(live["candidates"]))
        frames = {
            s: self.market.candles(s, live["history_bars"], now)
            for s in sorted(wanted | set(self.book.positions))
        }
        if frames["BTCUSDT"].index[-1] + BAR != closed:
            raise ConnectionError("the newest candle has not arrived yet")  # retried next round
        ready = {s: signals(f, self.config) for s, f in frames.items() if len(f)}

        for symbol, position in list(self.book.positions.items()):
            since = position.entry_time if self.decided is None else max(position.entry_time, self.decided)
            reason = None
            for opened, row in ready[symbol].loc[since:].iterrows():
                close = frames[symbol].at[opened, "close"]
                reason = self.book.after_close(
                    symbol, close, bool(row[f"sell_{position.strategy}"]), opened + BAR
                ) or reason
            if reason:
                self._sell(symbol, prices[symbol], now, reason)

        equity = self.book.equity(prices)
        self.book.mark(closed, equity)
        last = {s: r.iloc[-1] for s, r in ready.items() if r.index[-1] + BAR == closed}
        liquid = sorted(
            (s for s in wanted & set(last) if last[s]["old_enough"] and s in prices),
            key=lambda s: last[s]["liquidity"], reverse=True,
        )[: settings["top_symbols"]]
        market_up = bool(market_is_up(frames["BTCUSDT"]["close"], self.config).iloc[-1])
        news = self.news(now)

        for symbol, strategy in core:
            if symbol in last and last[symbol][f"buy_{strategy}"]:
                if bought := self.book.buy(symbol, strategy, prices[symbol], 0.0, closed, equity):
                    self.save()
                    self.notify(buy_text(bought, equity))
        found = sorted(
            ((last[s]["strength"], s, n) for s in liquid for n in others if last[s][f"buy_{n}"]),
            reverse=True,
        )
        notes = [f"⚠️ مصدر أخبار لا يعمل: {e}" for e in news.errors]
        notes += [
            f"📰 {a.title}" for a in news.articles
            if a.score <= -2 and any(a.mentions(s) for s in self.book.positions)
        ][:3]
        late = now - closed > pd.Timedelta(minutes=live["late_minutes"])
        for _, symbol, strategy in found:
            if symbol in self.book.positions:
                continue
            if not market_up:
                notes.append(f"تجاهل {symbol}: السوق العام هابط")
            elif late:
                notes.append(f"تجاهل {symbol}: الإشارة قديمة")
            elif why := news.why_not(symbol):
                notes.append(f"تجاهل {symbol}: {why}")
            elif not self.book.may_buy(equity):
                notes.append(f"تجاهل {symbol}: وصلنا لحد المخاطرة أو عدد الصفقات")
            elif bought := self.book.buy(symbol, strategy, prices[symbol], last[symbol]["atr"], closed, equity):
                self.save()
                self.notify(buy_text(bought, equity))
        self.notify("\n".join([
            f"📊 {closed:%Y-%m-%d %H:%M} UTC | الرصيد {equity:,.2f} USDT | صفقات مفتوحة {len(self.book.positions)}",
            f"السوق: {'صاعد' if market_up else 'هابط'} | الأخبار: {news.market_score:+d} من {len(news.articles)} خبر",
            *notes,
        ]))


def run_forever(config: dict, state_file: Path, once: bool = False) -> None:
    bot = Bot(config, state_file, BinanceMarket(), lambda now: read_news(config, now.to_pydatetime()), telegram)
    offline = False
    while True:
        try:
            bot.step(pd.Timestamp.now(tz="UTC"))
            if offline:
                telegram("✅ عاد الاتصال")
            offline = False
        except (OSError, http.client.HTTPException, json.JSONDecodeError) as error:
            # Network trouble or a cut-off answer: wait and retry, tell the user once.
            if once:
                raise
            if not offline:
                telegram(f"⚠️ لا يوجد اتصال، البوت لا يراقب الصفقات حتى يعود: {error}")
            offline = True
        if once:
            return
        time.sleep(config["live"]["poll_seconds"])
