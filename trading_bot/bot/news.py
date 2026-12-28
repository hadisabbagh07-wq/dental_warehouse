"""Reads crypto news feeds and scores the headlines.

News can only block a purchase, never cause one: there is no free archive of
timestamped news to test on, so its effect on profit is unproven.
"""
from __future__ import annotations

import html
import http.client
import re
import urllib.request
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from datetime import datetime, timedelta
from email.utils import parsedate_to_datetime

WORDS = {
    -3: "hack hacks hacked hacker hackers exploit exploits exploited stolen bankruptcy bankrupt insolvent insolvency "
        "depeg depegs delist delists delisted delisting fraud ponzi rug",
    -2: "lawsuit sues sued charged ban bans banned crash crashes plunge plunges plummets halts "
        "halted investigation indicted arrested breach attack liquidated",
    -1: "falls drops slips loses losses dips sinks slump slumps selloff outflows fear bearish warning warns decline declines "
        "tumbles slides delay delayed downgrade",
    1: "rises gains climbs inflows bullish partnership launches adoption upgrade integrates "
       "recovers accumulates",
    2: "surges soars rally rallies approval approved approves record wins listing",
}
SCORES = {word: score for score, words in WORDS.items() for word in words.split()}
MARKET = re.compile(r"\b(bitcoin|btc|crypto market|cryptocurrenc(y|ies)|binance|tether|usdt|fed|stablecoins?)\b", re.I)
# Coins whose articles use the name. Others are matched as $TICKER, (TICKER) or TICKER/USDT.
NAMES = {
    "BTC": "bitcoin", "ETH": "ethereum|ether", "SOL": "solana", "XRP": "xrp|ripple",
    "ADA": "cardano", "DOGE": "dogecoin", "TRX": "tron", "AVAX": "avalanche", "LINK": "chainlink",
    "DOT": "polkadot", "LTC": "litecoin", "BCH": "bitcoin cash", "UNI": "uniswap", "SHIB": "shiba inu",
    "BNB": "bnb", "NEAR": "near protocol", "APT": "aptos", "ARB": "arbitrum", "ATOM": "cosmos",
    "FIL": "filecoin", "XLM": "stellar", "HBAR": "hedera", "AAVE": "aave", "PEPE": "pepe",
    "TON": "toncoin", "ZEC": "zcash", "ENA": "ethena", "TAO": "bittensor", "SUI": "sui",
}


@dataclass(frozen=True)
class Article:
    title: str
    text: str
    time: datetime
    link: str

    @property
    def score(self) -> int:
        """-3..3 from the headline's words. Any bad word cancels the good ones: "hacks hit
        record high" is bad news."""
        found = [SCORES[w] for w in set(re.findall(r"[a-z]+", self.title.lower())) if w in SCORES]
        bad = [score for score in found if score < 0]
        return max(-3, min(3, sum(bad or found)))

    def mentions(self, symbol: str) -> bool:
        coin = re.escape(symbol.removesuffix("USDT"))
        if re.search(rf"\$({coin})\b|\({coin}\)|\b{coin}/USDT?\b", f"{self.title} {self.text}"):
            return True
        name = NAMES.get(symbol.removesuffix("USDT"))
        return name is not None and re.search(rf"\b({name})\b", self.title, re.I) is not None


def parse_feed(body: bytes) -> list[Article]:
    articles = []
    for item in ET.fromstring(body).iter("item"):
        published = item.findtext("pubDate")
        if not published:
            continue
        summary = re.sub(r"<[^>]+>", " ", html.unescape(item.findtext("description") or ""))
        time = parsedate_to_datetime(published.strip())
        if time.tzinfo is None:
            raise ValueError(f"news time without a zone: {published}")
        articles.append(
            Article(html.unescape(item.findtext("title") or "").strip(), summary.strip(), time,
                    (item.findtext("link") or "").strip())
        )
    return articles


def http_get(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (trading-bot)"})
    with urllib.request.urlopen(request, timeout=20) as response:
        return response.read()


@dataclass
class News:
    articles: list[Article]
    errors: list[str]
    block_coin: int
    block_market: int

    @property
    def market_score(self) -> int:
        return sum(a.score for a in self.articles if MARKET.search(a.title))

    def why_not(self, symbol: str) -> str | None:
        """The reason not to buy this coin now, or None."""
        if self.market_score <= self.block_market:
            return f"أخبار السوق سلبية جدًا ({self.market_score})"
        about = [a for a in self.articles if a.mentions(symbol)]
        if about and sum(a.score for a in about) <= self.block_coin:
            return f"خبر سلبي: {min(about, key=lambda a: a.score).title}"
        return None


def read_news(config: dict, now: datetime, get=http_get) -> News:
    settings = config["news"]
    articles: dict[str, Article] = {}
    errors = []
    for url in settings["feeds"]:
        try:
            found = parse_feed(get(url))
        except (OSError, http.client.HTTPException, ET.ParseError, ValueError) as error:
            errors.append(f"{url}: {error}")  # shown to the user with every decision
            continue
        oldest = now - timedelta(hours=settings["max_age_hours"])
        articles.update({a.title.lower(): a for a in found if oldest <= a.time <= now})
    ordered = sorted(articles.values(), key=lambda a: a.time, reverse=True)
    return News(ordered, errors, settings["block_coin"], settings["block_market"])
