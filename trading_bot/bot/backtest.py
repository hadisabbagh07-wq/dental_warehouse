"""Replay history candle by candle.

Order of events in one candle: fill what the previous close decided at this
open, hit stops inside the candle, then decide on the close. A stop that the
market gaps through fills at the open, not at the stop.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
import pandas as pd

from .portfolio import BAR, Portfolio, Trade
from .strategies import BARS_PER_DAY, enabled, market_is_up, signals


@dataclass
class Panel:
    """Prices and signals of all coins on one clock: arrays are [candle, coin]."""

    times: pd.DatetimeIndex
    symbols: list[str]
    open: np.ndarray
    low: np.ndarray
    close: np.ndarray
    atr: np.ndarray
    strength: np.ndarray
    liquid: np.ndarray             # among the most traded coins at that moment
    market_up: np.ndarray          # [candle]
    buy: dict[str, np.ndarray]
    sell: dict[str, np.ndarray]


def ever_liquid(candles: dict[str, pd.DataFrame], config: dict) -> tuple[pd.DataFrame, list[str]]:
    """Rank of each coin by trading volume at each moment, and the coins that ever made the cut.

    Only information known at that moment is used, so coins that later died are in.
    """
    market = config["market"]
    volume = {}
    for symbol, frame in candles.items():
        mean = frame["quote_volume"].rolling(market["volume_days"] * BARS_PER_DAY).mean()
        volume[symbol] = mean.where(np.arange(len(frame)) >= market["min_age_days"] * BARS_PER_DAY)
    rank = pd.DataFrame(volume).rank(axis=1, ascending=False, method="first")
    chosen = rank.columns[(rank <= market["top_symbols"]).any()]
    return rank, sorted(set(chosen) | {"BTCUSDT"})


def build_panel(candles: dict[str, pd.DataFrame], config: dict) -> Panel:
    rank, symbols = ever_liquid(candles, config)
    times = pd.DatetimeIndex(rank.index)
    per_coin = {s: signals(candles[s], config) for s in symbols}

    def grid(source: dict[str, pd.DataFrame], column: str, empty) -> np.ndarray:
        out = np.full((len(times), len(symbols)), empty, dtype=type(empty))
        for i, symbol in enumerate(symbols):
            out[times.get_indexer(source[symbol].index), i] = source[symbol][column].to_numpy()
        return out

    btc_up = market_is_up(candles["BTCUSDT"]["close"], config)
    names = enabled(config)
    return Panel(
        times, symbols,
        *(grid(candles, column, np.nan) for column in ("open", "low", "close")),
        grid(per_coin, "atr", np.nan), grid(per_coin, "strength", np.nan),
        rank[symbols].to_numpy() <= config["market"]["top_symbols"],
        btc_up.reindex(times, fill_value=False).to_numpy(),
        {name: grid(per_coin, f"buy_{name}", False) for name in names},
        {name: grid(per_coin, f"sell_{name}", False) for name in names},
    )


@dataclass
class Result:
    equity: pd.Series
    trades: list[Trade]
    benchmark: pd.Series           # buy and hold BTC


def run(panel: Panel, config: dict, start: str, end: str, names: list[str]) -> Result:
    """Trade [start, end). Whatever is still open at the end is sold at the last close."""
    book = Portfolio(config)
    column = {s: i for i, s in enumerate(panel.symbols)}
    first, last = panel.times.searchsorted([pd.Timestamp(start, tz="UTC"), pd.Timestamp(end, tz="UTC")])
    if last - first < 2:
        raise ValueError(f"no candles between {start} and {end}")
    prices: dict[str, float] = {}
    to_buy: list[tuple[str, str, float]] = []
    to_sell: dict[str, str] = {}
    curve = np.empty(last - first)

    for t in range(first, last):
        now = panel.times[t]
        for symbol in list(book.positions):
            i = column[symbol]
            if np.isnan(panel.open[t, i]):
                if np.isnan(panel.close[t:, i]).all():
                    book.sell(symbol, prices[symbol], now, "delisted")
                continue
            if symbol in to_sell:
                book.sell(symbol, panel.open[t, i], now, to_sell[symbol])
        equity = book.equity(prices)
        for symbol, strategy, atr in to_buy:
            price = panel.open[t, column[symbol]]
            if not np.isnan(price) and book.buy(symbol, strategy, price, atr, now, equity):
                prices[symbol] = price
        to_buy, to_sell = [], {}

        for symbol in list(book.positions):
            i, stop = column[symbol], book.positions[symbol].stop
            if panel.low[t, i] <= stop:
                book.sell(symbol, min(stop, panel.open[t, i]), now + BAR, "stop")
            elif not np.isnan(panel.close[t, i]):
                prices[symbol] = panel.close[t, i]
                why = book.after_close(
                    symbol, prices[symbol], panel.sell[book.positions[symbol].strategy][t, i], now + BAR
                )
                if why:
                    to_sell[symbol] = why
        equity = book.equity(prices)
        curve[t - first] = equity
        book.mark(now + BAR, equity)

        for name in names:  # core: named coins only, and no market filter but its own
            for symbol in config["strategies"][name].get("symbols", []):
                if symbol in column and panel.buy[name][t, column[symbol]] and symbol not in book.positions:
                    to_buy.append((symbol, name, 0.0))
        if panel.market_up[t] and book.may_buy(equity):
            wanted = [
                (panel.strength[t, i], panel.symbols[i], name, panel.atr[t, i])
                for name in names
                if "symbols" not in config["strategies"][name]
                for i in np.flatnonzero(panel.buy[name][t] & panel.liquid[t])
                if panel.symbols[i] not in book.positions
                and not np.isnan(panel.atr[t, i] + panel.strength[t, i])
            ]
            wanted.sort(reverse=True)
            to_buy += [(symbol, name, atr) for _, symbol, name, atr in wanted]

    for symbol in list(book.positions):
        book.sell(symbol, prices[symbol], panel.times[last - 1] + BAR, "end of test")
    curve[-1] = book.cash
    times = panel.times[first:last]
    btc = pd.Series(panel.close[first:last, column["BTCUSDT"]], times).ffill().bfill()
    return Result(pd.Series(curve, times), book.trades, btc / btc.iloc[0] * config["account"]["start_cash"])


def stats(equity: pd.Series) -> dict[str, float]:
    daily = equity.iloc[BARS_PER_DAY - 1 :: BARS_PER_DAY].pct_change().dropna()
    years = len(equity) / BARS_PER_DAY / 365
    growth = equity.iloc[-1] / equity.iloc[0]
    return {
        "return": growth - 1,
        "yearly": growth ** (1 / years) - 1,
        "sharpe": daily.mean() / daily.std() * 365**0.5 if daily.std() > 0 else 0.0,
        "drawdown": (equity / equity.cummax() - 1).min(),
    }


def trade_stats(trades: list[Trade]) -> dict[str, float]:
    if not trades:
        return {"trades": 0, "win_rate": float("nan"), "profit_factor": float("nan"), "average": float("nan")}
    profit = np.array([t.profit for t in trades])
    lost = -profit[profit < 0].sum()
    return {
        "trades": len(trades),
        "win_rate": (profit > 0).mean(),
        "profit_factor": profit[profit > 0].sum() / lost if lost else float("inf"),
        "average": np.mean([t.percent for t in trades]),
    }
