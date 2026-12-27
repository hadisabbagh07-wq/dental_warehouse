"""python -m bot download | backtest | run | status | news"""
from __future__ import annotations

import argparse
import json
import sys

import pandas as pd

from .config import ROOT, load_config

DATA = ROOT / "data" / "4h"
STATE = ROOT / "state" / "paper.json"


def backtest(config: dict, start: str, end: str) -> None:
    from .backtest import build_panel, run, stats, trade_stats
    from .history import load_all
    from .strategies import enabled

    panel = build_panel(load_all(DATA), config)
    names = enabled(config)
    result = run(panel, config, start, end, names)
    for label, curve in (("bot", result.equity), ("buy & hold BTC", result.benchmark)):
        s = stats(curve)
        print(f"{label:15} return {s['return']:+8.1%}  yearly {s['yearly']:+7.1%}  "
              f"sharpe {s['sharpe']:5.2f}  worst drop {s['drawdown']:6.1%}")
    for name in names + ["all"]:
        t = trade_stats([x for x in result.trades if name in (x.strategy, "all")])
        print(f"{name:15} trades {t['trades']:5}  won {t['win_rate']:5.1%}  "
              f"profit factor {t['profit_factor']:.2f}  average {t['average']:+.2%}")


def status(config: dict) -> None:
    if not STATE.exists():
        print("البوت لم يعمل بعد. شغّله بالأمر: python -m bot run")
        return
    book = json.loads(STATE.read_text(encoding="utf-8"))["book"]
    trades = book["trades"]
    print(f"نقد: {book['cash']:,.2f} USDT | مفتوحة: {len(book['positions'])} | مغلقة: {len(trades)}")
    if trades:
        won = sum(t["profit"] > 0 for t in trades)
        print(f"رابحة: {won}/{len(trades)} | صافي المغلقة: {sum(t['profit'] for t in trades):+,.2f} USDT")
    for p in book["positions"]:
        print(f"  {p['symbol']:12} {p['strategy']:9} دخول {p['entry_price']:.6g} وقف {p['stop']:.6g}")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")  # Arabic on a Windows console
    parser = argparse.ArgumentParser(prog="python -m bot")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("download", help="historical candles, about 300 MB")
    test = commands.add_parser("backtest", help="replay history")
    test.add_argument("--start", default="2019-01-01")
    test.add_argument("--end", default=str(pd.Timestamp.now(tz="UTC").date()))
    live = commands.add_parser("run", help="paper trade on live prices")
    live.add_argument("--once", action="store_true", help="one round, then stop")
    commands.add_parser("status", help="balance and open trades")
    commands.add_parser("news", help="score the latest headlines")
    args = parser.parse_args()
    config = load_config()

    if args.command == "download":
        from .history import download_all
        download_all(DATA)
    elif args.command == "backtest":
        backtest(config, args.start, args.end)
    elif args.command == "run":
        from .live import run_forever
        run_forever(config, STATE, args.once)
    elif args.command == "status":
        status(config)
    else:
        from .news import read_news
        news = read_news(config, pd.Timestamp.now(tz="UTC").to_pydatetime())
        for article in news.articles:
            print(f"{article.score:+d}  {article.title}")
        print(f"السوق: {news.market_score:+d}", *news.errors, sep="\n")


if __name__ == "__main__":
    main()
