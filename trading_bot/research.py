"""Decides which strategies deserve to run. Usage: python research.py train | holdout [strategy ...]

Rules, fixed before any result was seen:
  * TRAIN 2019-2022 is for decisions. HOLDOUT 2023 onwards is looked at once, after them.
  * Parameters are textbook values and are not tuned. The variants below only ask
    whether a result depends on one lucky number.
  * A strategy stays enabled when, alone on TRAIN, its default has a profit factor
    above 1.1 and at least 70% of its variants make money.
  * CONTROL: the same coins, market filter, sizing, stops and exits, with buys at
    random moments. A strategy whose buys do no better than that has no edge.

What happened:
  1. TRAIN kept breakout, momentum and squeeze. Together they LOST money on HOLDOUT.
  2. core was then added: a decades-old rule, with the 100 days that were already in
     the config, chosen on TRAIN. Its HOLDOUT is therefore a second look, worth
     less than a first one. HOLDOUT is now used up: do not tune anything on it.
"""
from __future__ import annotations

import copy
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from bot.__main__ import DATA
from bot.backtest import build_panel, ever_liquid, run, stats, trade_stats
from bot.config import load_config
from bot.history import load_all
from bot.strategies import BARS_PER_DAY, STRATEGIES, enabled

TRAIN = ("2019-01-01", "2023-01-01")
HOLDOUT = ("2023-01-01", "2026-12-01")
RANDOM_RUNS = 40
VARIANTS = {
    "core": [{"average_days": d} for d in (50, 75, 100, 150, 200)],
    "breakout": [{"entry_bars": e, "exit_bars": e // 2, "trail_atr": t} for e in (60, 120, 240) for t in (3.0, 5.0, 8.0)],
    "momentum": [{"fast_bars": f, "slow_bars": f * r} for f in (30, 60, 120) for r in (3, 4, 6)],
    "pullback": [{"buy_below": b, "sell_above": s} for b in (25.0, 30.0, 35.0) for s in (50.0, 60.0, 70.0)],
    "squeeze": [{"band_bars": b, "quiet_quantile": q} for b in (40, 60, 120) for q in (0.1, 0.2, 0.3)],
}


def only(config: dict, name: str, changes: dict) -> dict:
    out = copy.deepcopy(config)
    for other in STRATEGIES:
        out["strategies"][other]["enabled"] = other == name
    out["strategies"][name].update(changes)
    return out


def line(label: str, result) -> str:
    s, t = stats(result.equity), trade_stats(result.trades)
    return (f"{label:34} yearly {s['yearly']:+7.1%}  sharpe {s['sharpe']:5.2f}  drop {s['drawdown']:6.1%}  "
            f"trades {t['trades']:5}  won {t['win_rate']:5.1%}  pf {t['profit_factor']:.2f}  avg {t['average']:+.2%}")


def study(name: str) -> str:
    config, candles = load_config(), CANDLES
    base = only(config, name, {})
    panel = build_panel(candles, base)
    default = run(panel, base, *TRAIN, [name])
    out = [f"== {name}", line("default", default)]
    made_money = []
    for changes in VARIANTS[name]:
        variant = only(config, name, changes)
        result = run(build_panel(candles, variant), variant, *TRAIN, [name])
        made_money.append(result.equity.iloc[-1] > result.equity.iloc[0])
        out.append(line(" ".join(f"{k.split('_')[0]}={v}" for k, v in changes.items()), result))
    if name != "core":  # always in or out of two coins: random moments mean nothing
        out.append(random_control(panel, base, TRAIN, [name], default))
    keep = trade_stats(default.trades)["profit_factor"] > 1.1 and np.mean(made_money) >= 0.7
    out.append(f"variants in profit {np.mean(made_money):.0%} -> {'KEEP' if keep else 'DROP'}")
    return "\n".join(out)


def random_control(panel, config: dict, period, names: list[str], actual) -> str:
    """Move each strategy's buys to random (candle, coin) pairs that were also eligible."""
    eligible = panel.liquid & panel.market_up[:, None] & ~np.isnan(panel.atr + panel.strength)
    real_buys = panel.buy
    sharpes = []
    for seed in range(RANDOM_RUNS):
        rng = np.random.default_rng(seed)
        panel.buy = {}
        for name in names:
            rate = (real_buys[name] & eligible).sum() / eligible.sum()
            panel.buy[name] = eligible & (rng.random(eligible.shape) < rate)
        sharpes.append(stats(run(panel, config, *period, names).equity)["sharpe"])
    panel.buy = real_buys
    mine = stats(actual.equity)["sharpe"]
    low, middle, high = np.percentile(sharpes, [5, 50, 95])
    return (f"random buys: sharpe median {middle:.2f}, 5-95% [{low:.2f}, {high:.2f}]; "
            f"the real buys ({mine:.2f}) beat {np.mean(np.array(sharpes) < mine):.0%} of them")


def sharpe_interval(equity, block_days: int = 20, runs: int = 5000) -> tuple[float, float]:
    """95% interval from a block bootstrap, which keeps streaks of days together."""
    daily = equity.iloc[BARS_PER_DAY - 1 :: BARS_PER_DAY].pct_change().dropna().to_numpy()
    rng = np.random.default_rng(0)
    starts = rng.integers(0, len(daily) - block_days, (runs, len(daily) // block_days))
    sample = daily[(starts[:, :, None] + np.arange(block_days)).reshape(runs, -1)]
    low, high = np.percentile(sample.mean(1) / sample.std(1) * 365**0.5, [2.5, 97.5])
    return low, high


def report(period, names: list[str]) -> None:
    config = load_config()
    for name in STRATEGIES:
        config["strategies"][name]["enabled"] = name in names
    panel = build_panel(CANDLES, config)
    result = run(panel, config, *period, names)
    print(f"== together: {', '.join(names)}  {period[0]} to {period[1]}")
    print(line("bot", result))
    low, high = sharpe_interval(result.equity)
    print(f"sharpe 95% interval [{low:.2f}, {high:.2f}]")
    b = stats(result.benchmark)
    print(f"{'buy & hold BTC':34} yearly {b['yearly']:+7.1%}  sharpe {b['sharpe']:5.2f}  drop {b['drawdown']:6.1%}")
    for name in names:
        print(line(f"  {name} alone", run(panel, config, *period, [name])))
    for year, curve in result.equity.groupby(result.equity.index.year):
        coin = result.benchmark[curve.index]
        print(f"  {year}: bot {curve.iloc[-1] / curve.iloc[0] - 1:+7.1%}   BTC {coin.iloc[-1] / coin.iloc[0] - 1:+7.1%}")
    if "core" not in names:
        print(random_control(panel, config, period, names, result))


if __name__ == "__main__":
    chosen = sys.argv[2:] or enabled(load_config())
    if set(chosen) - set(STRATEGIES):
        sys.exit(f"strategies: {', '.join(STRATEGIES)}")
    everything = load_all(DATA)
    _, used = ever_liquid(everything, load_config())
    print(f"{len(everything)} coins, {len(used)} of them were among the most traded at some point", flush=True)
    # Dropping coins that never made the cut changes no rank inside it.
    CANDLES = {s: everything[s] for s in used}
    if sys.argv[1] == "train":
        with ProcessPoolExecutor(4) as pool:  # forked, so CANDLES is shared
            for text in pool.map(study, STRATEGIES):
                print(text, "\n", flush=True)
        report(TRAIN, chosen)
    elif sys.argv[1] == "holdout":
        report(HOLDOUT, chosen)
    else:
        sys.exit(__doc__)
