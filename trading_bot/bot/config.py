"""Settings from config.toml (or config.default.toml), secrets from the environment."""
from __future__ import annotations

import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_config(path: Path | None = None) -> dict:
    if path is None:
        own = ROOT / "config.toml"
        path = own if own.exists() else ROOT / "config.default.toml"
    config = tomllib.loads(path.read_text(encoding="utf-8"))
    for section in ("account", "market", "risk", "strategies", "news", "live"):
        if section not in config:
            raise ValueError(f"{path.name}: section [{section}] is missing")
    risk = config["risk"]
    if not 0 < risk["risk_per_trade"] <= 0.05:
        raise ValueError("risk_per_trade must be above 0 and at most 0.05")
    if not 0 < risk["max_position"] <= 1:
        raise ValueError("max_position must be above 0 and at most 1 (no leverage)")
    if config["market"]["interval"] != "4h":
        raise ValueError("only the 4h interval is supported")
    return config
