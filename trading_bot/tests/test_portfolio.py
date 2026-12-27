import json

import pandas as pd
import pytest

from bot.portfolio import Portfolio

T0 = pd.Timestamp("2024-01-01", tz="UTC")


def test_first_stop_costs_the_chosen_risk(config):
    config["account"].update(fee=0.0, slippage=0.0)
    book = Portfolio(config)
    position = book.buy("AUSDT", "breakout", 100.0, 5.0, T0, 1000.0)  # stop 15 below
    assert position.stop == 85
    assert book.sell("AUSDT", 85.0, T0, "stop").profit == pytest.approx(-10)  # 1% of 1000


def test_round_trip_at_the_same_price_loses_exactly_the_costs(config):
    book = Portfolio(config)
    book.buy("AUSDT", "breakout", 100.0, 5.0, T0, 1000.0)
    trade = book.sell("AUSDT", 100.0, T0, "signal")
    assert trade.percent == pytest.approx(0.999 * 0.999 / (1.001 * 1.001) - 1)
    assert book.cash == pytest.approx(1000 + trade.profit)


def test_never_spends_more_than_the_cash_or_the_position_limit(config):
    config["risk"]["max_positions"] = 100
    book = Portfolio(config)
    for i in range(20):
        book.buy(f"C{i}USDT", "breakout", 100.0, 0.1, T0, 1000.0)
    assert book.cash >= -1e-9
    assert all(p.cost <= 200 * 1.001 + 1e-9 for p in book.positions.values())


def test_core_takes_its_share_and_has_no_stop(config):
    book = Portfolio(config)
    assert book.buy("BTCUSDT", "core", 100.0, 0.0, T0, 1000.0).stop == 0
    book.buy("ETHUSDT", "core", 100.0, 0.0, T0, 1000.0)
    assert -1e-9 <= book.cash < 1
    assert Portfolio(config).buy("BTCUSDT", "core", 100.0, 0.0, T0, 1000.0).cost == pytest.approx(500.5)


def test_daily_loss_stops_buying_until_the_next_day(config):
    book = Portfolio(config)
    book.mark(T0, 1000)
    book.mark(T0 + pd.Timedelta(hours=4), 955)
    assert not book.may_buy(955)
    book.mark(T0 + pd.Timedelta(days=1), 955)
    assert book.may_buy(955)


def test_drawdown_pauses_buying_then_resumes(config):
    book = Portfolio(config)
    book.mark(T0, 1000)
    book.mark(T0 + pd.Timedelta(days=1), 790)
    book.mark(T0 + pd.Timedelta(days=2), 790)
    assert not book.may_buy(790)
    book.mark(T0 + pd.Timedelta(days=15), 790)
    assert book.may_buy(790)


def test_trailing_stop_only_rises(config):
    book = Portfolio(config)
    book.buy("AUSDT", "breakout", 100.0, 5.0, T0, 1000.0)
    book.after_close("AUSDT", 150.0, False, T0)
    assert book.positions["AUSDT"].stop == 125
    book.after_close("AUSDT", 130.0, False, T0)
    assert book.positions["AUSDT"].stop == 125


def test_state_survives_a_restart(config):
    book = Portfolio(config)
    book.mark(T0, 1000)
    book.buy("AUSDT", "breakout", 100.0, 5.0, T0, 1000.0)
    book.buy("BUSDT", "pullback", 10.0, 0.5, T0, 1000.0)
    book.sell("AUSDT", 120.0, T0, "signal")
    saved = json.loads(json.dumps(book.to_dict()))
    assert Portfolio.from_dict(config, saved).to_dict() == book.to_dict()
