import numpy as np
import pytest
from conftest import candles

from bot.backtest import build_panel, run, stats, trade_stats
from bot.strategies import STRATEGIES

NAMES = list(STRATEGIES)


@pytest.fixture
def market():
    return {f"{n}USDT": candles(i) for i, n in enumerate(["BTC", "AAA", "BBB", "CCC", "DDD"])}


def test_money_is_conserved(market, config):
    result = run(build_panel(market, config), config, "2020-06-01", "2021-04-01", NAMES)
    assert len(result.trades) > 10
    assert result.equity.iloc[-1] == pytest.approx(1000 + sum(t.profit for t in result.trades))


def test_changing_the_future_does_not_change_the_past(market, config):
    before = run(build_panel(market, config), config, "2020-06-01", "2021-01-01", NAMES)
    crash = {s: df.copy() for s, df in market.items()}
    for df in crash.values():
        df.loc["2021-01-01":, ["open", "high", "low", "close"]] *= 0.1
    after = run(build_panel(crash, config), config, "2020-06-01", "2021-01-01", NAMES)
    np.testing.assert_array_equal(before.equity, after.equity)


def test_gap_through_the_stop_fills_at_the_open(market, config):
    panel = build_panel(market, config)
    result = run(panel, config, "2020-06-01", "2021-04-01", NAMES)
    entry = next(t for t in result.trades if t.reason == "stop")
    row, column = panel.times.get_loc(entry.exit_time) - 1, panel.symbols.index(entry.symbol)
    panel.open[row, column] = panel.low[row, column] = entry.exit_price / 2
    gapped = run(panel, config, "2020-06-01", "2021-04-01", NAMES)
    same = next(t for t in gapped.trades if (t.symbol, t.entry_time) == (entry.symbol, entry.entry_time))
    assert same.exit_price == pytest.approx(entry.exit_price / 2 * 0.999)


def test_delisted_coin_is_closed(market, config):
    full = run(build_panel(market, config), config, "2020-06-01", "2021-04-01", NAMES)
    trade = next(t for t in full.trades if t.symbol != "BTCUSDT" and (t.exit_time - t.entry_time).days >= 2)
    market[trade.symbol] = market[trade.symbol].loc[: trade.entry_time + (trade.exit_time - trade.entry_time) / 2]
    cut = run(build_panel(market, config), config, "2020-06-01", "2021-04-01", NAMES)
    assert any(t.symbol == trade.symbol and t.reason == "delisted" for t in cut.trades)


def test_costs_eat_profit(market, config):
    panel = build_panel(market, config)
    costly = run(panel, config, "2020-06-01", "2021-04-01", ["breakout"]).equity.iloc[-1]
    config["account"].update(fee=0.0, slippage=0.0)
    assert run(panel, config, "2020-06-01", "2021-04-01", ["breakout"]).equity.iloc[-1] > costly


def test_stats_of_known_curve():
    import pandas as pd

    curve = pd.Series([100.0] * 6 + [200.0] * 6 + [100.0] * 6)
    assert stats(curve)["drawdown"] == -0.5
    assert stats(curve)["return"] == 0
    assert trade_stats([])["trades"] == 0
