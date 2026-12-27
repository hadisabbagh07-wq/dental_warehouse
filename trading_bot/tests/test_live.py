import pandas as pd
import pytest
from conftest import candles

from bot.backtest import build_panel, run
from bot.live import Bot
from bot.news import News
from bot.portfolio import BAR
from bot.strategies import STRATEGIES

QUIET = News([], [], -2, -8)


class FakeMarket:
    """Replays candles; the price is the open of the running candle."""

    def __init__(self, frames):
        self.frames, self.now, self.override = frames, None, {}

    def prices(self):
        opened = self.now.floor("4h")
        return {s: f.at[opened, "open"] for s, f in self.frames.items()} | self.override

    def most_traded(self, count):
        return list(self.frames)[:count]

    def candles(self, symbol, bars, now):
        frame = self.frames[symbol]
        return frame[frame.index + BAR <= now]


@pytest.fixture
def frames():
    return {f"{n}USDT": candles(i) for i, n in enumerate(["BTC", "AAA", "BBB", "ETH"])}


def replay(bot, market, start, end):
    for opened in pd.date_range(start, end, freq="4h", tz="UTC", inclusive="left"):
        market.now = opened + pd.Timedelta(seconds=30)
        bot.step(market.now)


def test_live_bot_makes_the_same_trades_as_the_backtest(frames, config, tmp_path):
    config["strategies"]["core"].update(average_days=20, share=0.3)
    for name in set(STRATEGIES) - {"core"}:  # stops out of reach: they fill inside a candle, which a replay cannot
        config["strategies"][name]["stop_atr"] = 15.0
        config["strategies"][name].pop("trail_atr", None)
    config["risk"].update(max_drawdown=0.9, max_daily_loss=0.9)
    market = FakeMarket(frames)
    bot = Bot(config, tmp_path / "s.json", market, lambda now: QUIET, lambda text: None)
    replay(bot, market, "2020-08-05", "2020-09-08")
    tested = run(build_panel(frames, config), config, "2020-08-04 20:00", "2020-09-08", list(STRATEGIES))

    def key(trades):
        return [(t.symbol, t.strategy, t.entry_time, round(t.profit, 6)) for t in trades if t.reason != "end of test"]

    assert not any(t.reason == "stop" for t in tested.trades)
    assert {"core", "breakout"} <= {t.strategy for t in bot.book.trades}
    assert key(bot.book.trades) == key(tested.trades)


def first_buy(frames, config, path, news=QUIET):
    config["strategies"]["core"]["enabled"] = False
    market, sent = FakeMarket(frames), []
    bot = Bot(config, path, market, lambda now: news, sent.append)
    for opened in pd.date_range("2020-08-05", "2020-09-08", freq="4h", tz="UTC"):
        market.now = opened + pd.Timedelta(seconds=30)
        bot.step(market.now)
        if bot.book.positions:
            break
    return bot, market, sent


def test_stop_fires_between_candles_and_is_announced(frames, config, tmp_path):
    bot, market, sent = first_buy(frames, config, tmp_path / "s.json")
    symbol, position = next(iter(bot.book.positions.items()))
    market.override = {symbol: position.stop * 0.99}
    bot.step(market.now + pd.Timedelta(minutes=5))
    assert symbol not in bot.book.positions
    assert "وقف الخسارة" in sent[-1]


def test_restart_continues_where_it_stopped(frames, config, tmp_path):
    bot, market, _ = first_buy(frames, config, tmp_path / "s.json")
    again = Bot(config, tmp_path / "s.json", market, lambda now: QUIET, lambda text: None)
    assert again.book.to_dict() == bot.book.to_dict() and again.decided == bot.decided


def test_blocking_news_prevents_every_buy(frames, config, tmp_path):
    bot, _, _ = first_buy(frames, config, tmp_path / "s.json", News([], [], -2, 0))
    assert not bot.book.positions and not bot.book.trades
