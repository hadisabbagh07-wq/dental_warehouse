"""Historical candles from Binance's public archive (a plain S3 bucket).

Every USDT pair ever listed is downloaded, dead ones included. Testing only on
today's surviving coins would make any strategy look better than it is.
"""
from __future__ import annotations

import io
import re
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import pandas as pd

BUCKET = "https://s3-ap-northeast-1.amazonaws.com/data.binance.vision"
NS = {"s": "http://s3.amazonaws.com/doc/2006-03-01/"}
COLUMNS = ["open", "high", "low", "close", "volume", "quote_volume"]

# Pegged or fiat assets: nothing to trade. UP/DOWN/BULL/BEAR are leveraged tokens.
NOT_TRADEABLE = {
    "USDC", "BUSD", "TUSD", "USDP", "PAX", "DAI", "FDUSD", "USDS", "USDSB", "SUSD",
    "UST", "USTC", "EUR", "GBP", "AUD", "AEUR", "EURI", "XUSD", "USD1", "USDE",
    "BFUSD", "RLUSD", "U", "PAXG", "XAUT", "WBTC", "WBETH", "BNSOL", "BTCST",
}
LEVERAGED = re.compile(r".+(UP|DOWN|BULL|BEAR)$")
REAL_COINS_THAT_LOOK_LEVERAGED = {"JUP", "SYRUP"}
# Since June 2026 Binance lists US stocks and leveraged funds as NVDAB, SOXLB...
# They do not follow Bitcoin's trend, so anything ending in B is out, except:
COINS_ENDING_IN_B = {
    "BNB", "SHIB", "ARB", "CKB", "TRB", "DGB", "AMB", "BB", "MOB", "PHB", "VIB", "YB", "B",
}


def is_tradeable(symbol: str) -> bool:
    if not symbol.endswith("USDT"):
        return False
    base = symbol[: -len("USDT")]
    if not base or not base.isascii() or base in NOT_TRADEABLE:
        return False
    if base.endswith("B") and base not in COINS_ENDING_IN_B:
        return False
    return base in REAL_COINS_THAT_LOOK_LEVERAGED or not LEVERAGED.match(base)


def _get(url: str, attempts: int = 5) -> bytes:
    for attempt in range(attempts):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                return response.read()
        except OSError:
            if attempt == attempts - 1:
                raise
            time.sleep(2**attempt)
    raise AssertionError("unreachable")


def _list(prefix: str, delimiter: str = "") -> list[str]:
    """Keys (or sub-folders when a delimiter is given) under a prefix."""
    found: list[str] = []
    marker = ""
    while True:
        query = urllib.parse.urlencode(
            {"prefix": prefix, "delimiter": delimiter, "marker": marker}
        )
        root = ET.fromstring(_get(f"{BUCKET}?{query}"))
        path = "s:CommonPrefixes/s:Prefix" if delimiter else "s:Contents/s:Key"
        page = [node.text or "" for node in root.findall(path, NS)]
        found += page
        if root.findtext("s:IsTruncated", "false", NS) != "true" or not page:
            return found
        marker = root.findtext("s:NextMarker", "", NS) or page[-1]


def _read_zip(key: str) -> pd.DataFrame:
    archive = zipfile.ZipFile(io.BytesIO(_get(f"{BUCKET}/{urllib.parse.quote(key)}")))
    raw = pd.read_csv(archive.open(archive.namelist()[0]), header=None)
    if isinstance(raw.iloc[0, 0], str):  # some files carry a header row
        raw = raw.iloc[1:]
    opened = pd.to_numeric(raw[0]).astype("int64")
    # The archive switched from milliseconds to microseconds in 2025.
    opened = opened.where(opened < 10**14, opened // 1000)
    frame = raw[[1, 2, 3, 4, 5, 7]].astype(float)
    frame.columns = COLUMNS
    frame.index = pd.DatetimeIndex(pd.to_datetime(opened, unit="ms", utc=True), name="time")
    return frame


def download_symbol(symbol: str, interval: str, folder: Path) -> int:
    target = folder / f"{symbol}.pkl"
    if target.exists():
        return 0
    prefix = f"data/spot/monthly/klines/{symbol}/{interval}/"
    keys = [key for key in _list(prefix) if key.endswith(".zip")]
    if not keys:
        return 0
    frame = pd.concat([_read_zip(key) for key in keys]).sort_index()
    frame = frame[~frame.index.duplicated()]
    frame.to_pickle(target)
    return len(frame)


def download_all(folder: Path, interval: str = "4h", workers: int = 24) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    prefixes = _list("data/spot/monthly/klines/", delimiter="/")
    symbols = [name for p in prefixes if is_tradeable(name := p.rstrip("/").split("/")[-1])]
    print(f"{len(symbols)} USDT pairs, dead ones included", flush=True)
    with ThreadPoolExecutor(workers) as pool:
        jobs = {s: pool.submit(download_symbol, s, interval, folder) for s in symbols}
        failed = []
        for done, (symbol, job) in enumerate(jobs.items(), 1):
            try:
                job.result()
            except Exception as error:  # report, keep going, fail loudly at the end
                failed.append(f"{symbol}: {error!r}")
            if done % 50 == 0:
                print(f"{done}/{len(symbols)}", flush=True)
    if failed:
        sys.exit("Failed, run again to retry:\n" + "\n".join(failed))


def segments(frame: pd.DataFrame) -> list[pd.DataFrame]:
    """Split where a coin was relaunched or redenominated under the same symbol.

    LUNA came back 20,000 times "higher" and COCOS 1,000 times: no holder earned that.
    """
    missing = frame.index.to_series().diff() > pd.Timedelta(hours=4)
    jump = frame["open"] / frame["close"].shift()
    part = (missing & ((jump > 1.5) | (jump < 1 / 1.5))).cumsum()
    return [piece for _, piece in frame.groupby(part)]


def load_all(folder: Path) -> dict[str, pd.DataFrame]:
    """Candles per coin. A relaunched coin becomes a coin of its own: LUNAUSDT#2."""
    files = sorted(folder.glob("*.pkl"))
    if not files:
        sys.exit(f"No candles in {folder}. Run: python -m bot download")
    coins = {}
    for file in files:
        if not is_tradeable(file.stem):
            continue
        for number, piece in enumerate(segments(pd.read_pickle(file)), 1):
            coins[file.stem if number == 1 else f"{file.stem}#{number}"] = piece
    return coins
