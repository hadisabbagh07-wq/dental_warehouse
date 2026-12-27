"""Money, positions and risk limits. The backtest and the live bot share this class."""
from __future__ import annotations

from dataclasses import asdict, dataclass

import pandas as pd

from .strategies import BARS_PER_DAY

BAR = pd.Timedelta(days=1) / BARS_PER_DAY


@dataclass
class Position:
    symbol: str
    strategy: str
    quantity: float
    entry_price: float
    entry_time: pd.Timestamp
    cost: float        # USDT paid, fee included
    stop: float        # 0 when the strategy has no stop
    best_close: float
    atr: float         # at entry
    last_price: float


@dataclass
class Trade:
    symbol: str
    strategy: str
    entry_time: pd.Timestamp
    exit_time: pd.Timestamp
    entry_price: float
    exit_price: float
    profit: float      # USDT, after fees and slippage
    percent: float     # profit / cost
    reason: str


class Portfolio:
    def __init__(self, config: dict):
        self.config = config
        self.cash: float = config["account"]["start_cash"]
        self.positions: dict[str, Position] = {}
        self.trades: list[Trade] = []
        self.peak = self.cash
        self.day: pd.Timestamp | None = None
        self.day_equity = self.cash
        self.paused_until: pd.Timestamp | None = None

    def equity(self, prices: dict[str, float]) -> float:
        return self.cash + sum(p.quantity * prices[s] for s, p in self.positions.items())

    def mark(self, time: pd.Timestamp, equity: float) -> None:
        """Update the daily-loss and drawdown brakes."""
        risk = self.config["risk"]
        if self.day != time.normalize():
            self.day, self.day_equity = time.normalize(), equity
        if self.paused_until is not None and time >= self.paused_until:
            self.paused_until, self.peak = None, equity
        self.peak = max(self.peak, equity)
        if self.paused_until is None and equity < self.peak * (1 - risk["max_drawdown"]):
            self.paused_until = time + pd.Timedelta(days=risk["pause_days"])

    def may_buy(self, equity: float) -> bool:
        risk = self.config["risk"]
        return (
            self.paused_until is None
            and equity > self.day_equity * (1 - risk["max_daily_loss"])
            and len(self.positions) < risk["max_positions"]
        )

    def buy(
        self, symbol: str, strategy: str, price: float, atr: float, time: pd.Timestamp, equity: float
    ) -> Position | None:
        """Size the trade so the first stop costs risk_per_trade. None when there is no room."""
        account, risk = self.config["account"], self.config["risk"]
        params = self.config["strategies"][strategy]
        if symbol in self.positions:
            return None
        fill = price * (1 + account["slippage"])
        if "share" in params:  # core: a fixed share of the money, leaves by its own signal
            distance, value = fill, equity * params["share"]
        else:
            distance = params["stop_atr"] * atr
            if not self.may_buy(equity) or not 0 < distance < fill:
                return None
            value = min(equity * risk["risk_per_trade"] / distance * fill, equity * risk["max_position"])
        value = min(value, self.cash / (1 + account["fee"]))
        if value < 10:  # Binance's usual minimum order
            return None
        cost = value * (1 + account["fee"])
        self.cash -= cost
        position = Position(
            symbol, strategy, value / fill, fill, time, cost, fill - distance, fill, atr, price
        )
        self.positions[symbol] = position
        return position

    def sell(self, symbol: str, price: float, time: pd.Timestamp, reason: str) -> Trade:
        account = self.config["account"]
        position = self.positions.pop(symbol)
        fill = price * (1 - account["slippage"])
        proceeds = position.quantity * fill * (1 - account["fee"])
        self.cash += proceeds
        profit = proceeds - position.cost
        trade = Trade(
            symbol, position.strategy, position.entry_time, time, position.entry_price,
            fill, profit, profit / position.cost, reason,
        )
        self.trades.append(trade)
        return trade

    def after_close(self, symbol: str, close: float, sell: bool, time: pd.Timestamp) -> str | None:
        """Raise the trailing stop; return why to sell at the next open, if at all."""
        position = self.positions[symbol]
        params = self.config["strategies"][position.strategy]
        position.last_price = close
        position.best_close = max(position.best_close, close)
        if "trail_atr" in params:
            trail = position.best_close - params["trail_atr"] * position.atr
            position.stop = max(position.stop, trail)
        if sell:
            return "signal"
        if "max_hold_bars" in params and time - position.entry_time >= params["max_hold_bars"] * BAR:
            return "time"
        return None

    def to_dict(self) -> dict:
        def plain(item) -> dict:
            return {k: str(v) if isinstance(v, pd.Timestamp) else v for k, v in asdict(item).items()}

        return {
            "cash": self.cash,
            "peak": self.peak,
            "day": None if self.day is None else str(self.day),
            "day_equity": self.day_equity,
            "paused_until": None if self.paused_until is None else str(self.paused_until),
            "positions": [plain(p) for p in self.positions.values()],
            "trades": [plain(t) for t in self.trades],
        }

    @classmethod
    def from_dict(cls, config: dict, data: dict) -> Portfolio:
        def stamps(item: dict) -> dict:
            return {k: pd.Timestamp(v) if k.endswith("_time") else v for k, v in item.items()}

        self = cls(config)
        self.cash, self.peak, self.day_equity = data["cash"], data["peak"], data["day_equity"]
        self.day = data["day"] and pd.Timestamp(data["day"])
        self.paused_until = data["paused_until"] and pd.Timestamp(data["paused_until"])
        self.positions = {p["symbol"]: Position(**stamps(p)) for p in data["positions"]}
        self.trades = [Trade(**stamps(t)) for t in data["trades"]]
        return self
