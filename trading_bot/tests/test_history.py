import pandas as pd
import pytest
from conftest import candles

from bot.history import is_tradeable, segments


def test_relaunched_coin_is_split_but_a_short_outage_is_not():
    df = candles(1, 300)
    relaunched = pd.concat([df.iloc[:100], df.iloc[120:] * 1000])
    assert [len(p) for p in segments(relaunched)] == [100, 180]
    assert len(segments(pd.concat([df.iloc[:100], df.iloc[102:]]))) == 1


@pytest.mark.parametrize("symbol,expected", [
    ("BTCUSDT", True), ("JUPUSDT", True), ("BTCUPUSDT", False), ("ETHBEARUSDT", False),
    ("USDCUSDT", False), ("BTCEUR", False), ("USDT", False),
    ("BNBUSDT", True), ("NVDABUSDT", False), ("SOXLBUSDT", False),
])
def test_only_real_coins_are_traded(symbol, expected):
    assert is_tradeable(symbol) is expected
