import numpy as np
import pandas as pd
import pytest
from conftest import candles

from bot.strategies import STRATEGIES, atr, rsi, signals


def test_no_signal_ever_sees_the_future(config):
    df = candles(1)
    whole = signals(df, config)
    for cut in (1500, 2111, 2999):
        pd.testing.assert_frame_equal(whole.iloc[:cut], signals(df.iloc[:cut], config))


@pytest.mark.parametrize("name", [n for n in STRATEGIES if n != "core"])
def test_each_strategy_buys_and_sells_sometimes(name, config):
    frames = [signals(candles(seed), config) for seed in range(5)]
    buys = sum(f[f"buy_{name}"].sum() for f in frames)
    assert 0 < buys < 0.1 * sum(map(len, frames))
    assert sum(f[f"sell_{name}"].sum() for f in frames) > 0


def test_core_follows_finished_days_only(config):
    df = candles(1)
    out = signals(df, config)
    daily = df["close"].resample("1D").last()
    above = (daily > daily.rolling(100).mean()).shift()  # known from the next midnight
    at_midnight = out["buy_core"].shift()[df.index.hour == 0]
    assert (at_midnight.iloc[101:] == above.reindex(at_midnight.index).iloc[101:]).all()
    assert not (out["buy_core"] & out["sell_core"]).any()


def test_rsi_limits():
    rising = pd.Series(np.arange(1.0, 60))
    assert rsi(rising, 14).iloc[-1] == pytest.approx(100)
    assert rsi(rising[::-1].reset_index(drop=True), 14).iloc[-1] == pytest.approx(0)
    assert rsi(pd.Series([5.0] * 60), 14).iloc[-1] == 50


def test_atr_of_constant_range():
    flat = pd.DataFrame({"high": [11.0] * 50, "low": [9.0] * 50, "close": [10.0] * 50})
    assert atr(flat, 14).iloc[-1] == pytest.approx(2)
