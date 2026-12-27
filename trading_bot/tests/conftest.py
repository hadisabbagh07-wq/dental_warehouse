import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bot.config import load_config  # noqa: E402


@pytest.fixture
def config():
    """The shipped settings, with every strategy on so that all are tested."""
    loaded = load_config(ROOT / "config.default.toml")
    for strategy in loaded["strategies"].values():
        strategy["enabled"] = True
    return loaded


def candles(seed: int, bars: int = 3000, drift: float = 0.0002) -> pd.DataFrame:
    rng = np.random.default_rng(seed)
    close = 100 * np.exp(np.cumsum(rng.normal(drift, 0.015, bars)))
    opened = np.r_[100.0, close[:-1]]
    spread = 1 + np.abs(rng.normal(0, 0.006, bars))
    volume = rng.lognormal(10, 0.6, bars)
    return pd.DataFrame(
        {
            "open": opened, "high": np.maximum(opened, close) * spread,
            "low": np.minimum(opened, close) / spread, "close": close,
            "volume": volume, "quote_volume": volume * close,
        },
        index=pd.date_range("2020-01-01", periods=bars, freq="4h", tz="UTC", name="time"),
    )
