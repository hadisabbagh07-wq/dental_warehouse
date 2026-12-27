"""Indicators and the strategies.

Every value at row t uses candles up to and including t only. Orders are filled
after t closes, so a signal never sees its own future (tests/test_strategies.py
proves this by cutting the data off and comparing).
"""
from __future__ import annotations

import numpy as np
import pandas as pd

BARS_PER_DAY = 6  # 4h candles


def atr(df: pd.DataFrame, bars: int) -> pd.Series:
    previous = df["close"].shift()
    true_range = pd.concat(
        [df["high"] - df["low"], (df["high"] - previous).abs(), (df["low"] - previous).abs()],
        axis=1,
    ).max(axis=1)
    return true_range.ewm(alpha=1 / bars, min_periods=bars, adjust=False).mean()


def rsi(close: pd.Series, bars: int) -> pd.Series:
    change = close.diff()
    gain = change.clip(lower=0).ewm(alpha=1 / bars, min_periods=bars, adjust=False).mean()
    loss = (-change.clip(upper=0)).ewm(alpha=1 / bars, min_periods=bars, adjust=False).mean()
    total = gain + loss
    return (100 * gain / total.where(total > 0)).fillna(50.0).where(gain.notna())


def average(close: pd.Series, bars: int) -> pd.Series:
    return close.ewm(span=bars, min_periods=bars, adjust=False).mean()


def core(df: pd.DataFrame, p: dict) -> tuple[pd.Series, pd.Series]:
    """Own the coin while its last finished UTC day closed above its long average."""
    daily = df["close"][df.index.hour == 20]  # the candle that ends at midnight
    gap = (daily - daily.rolling(p["average_days"]).mean()).reindex(df.index).ffill()
    return gap > 0, gap <= 0


def breakout(df: pd.DataFrame, p: dict) -> tuple[pd.Series, pd.Series]:
    close = df["close"]
    top = df["high"].rolling(p["entry_bars"]).max().shift()
    bottom = df["low"].rolling(p["exit_bars"]).min().shift()
    return (close > top) & (close > average(close, p["trend_bars"])), close < bottom


def momentum(df: pd.DataFrame, p: dict) -> tuple[pd.Series, pd.Series]:
    fast, slow = average(df["close"], p["fast_bars"]), average(df["close"], p["slow_bars"])
    above = fast > slow
    crossed = above & (fast.shift() <= slow.shift())
    return crossed, fast < slow


def pullback(df: pd.DataFrame, p: dict) -> tuple[pd.Series, pd.Series]:
    close = df["close"]
    strength = rsi(close, p["rsi_bars"])
    turned_up = (strength > p["buy_below"]) & (strength.shift() <= p["buy_below"])
    return turned_up & (close > average(close, p["trend_bars"])), strength > p["sell_above"]


def squeeze(df: pd.DataFrame, p: dict) -> tuple[pd.Series, pd.Series]:
    close = df["close"]
    middle = close.rolling(p["band_bars"]).mean()
    spread = close.rolling(p["band_bars"]).std() * p["band_width"]
    width = spread / middle
    quiet = width.shift() <= width.rolling(p["lookback_bars"]).quantile(p["quiet_quantile"]).shift()
    busy = df["quote_volume"] > p["volume_ratio"] * df["quote_volume"].rolling(p["band_bars"]).mean()
    return quiet & busy & (close > middle + spread), close < middle


STRATEGIES = {
    "core": core,
    "breakout": breakout,
    "momentum": momentum,
    "pullback": pullback,
    "squeeze": squeeze,
}


def enabled(config: dict) -> list[str]:
    unknown = set(config["strategies"]) - set(STRATEGIES)
    if unknown:
        raise ValueError(f"unknown strategies in the config: {sorted(unknown)}")
    return [name for name in STRATEGIES if config["strategies"].get(name, {}).get("enabled")]


def signals(df: pd.DataFrame, config: dict) -> pd.DataFrame:
    """All a decision needs for one coin: buy_/sell_ per strategy, atr, liquidity, rank."""
    market = config["market"]
    out = pd.DataFrame(index=df.index)
    for name in enabled(config):
        buy, sell = STRATEGIES[name](df, config["strategies"][name])
        out[f"buy_{name}"] = buy.astype(bool)
        out[f"sell_{name}"] = sell.astype(bool)
    out["atr"] = atr(df, config["risk"]["atr_bars"])
    out["strength"] = df["close"].pct_change(market["rank_days"] * BARS_PER_DAY)
    out["liquidity"] = df["quote_volume"].rolling(market["volume_days"] * BARS_PER_DAY).mean()
    out["old_enough"] = np.arange(len(df)) >= market["min_age_days"] * BARS_PER_DAY
    return out


def market_is_up(btc_close: pd.Series, config: dict) -> pd.Series:
    bars = config["market"]["btc_trend_days"] * BARS_PER_DAY
    return btc_close > btc_close.rolling(bars).mean()
