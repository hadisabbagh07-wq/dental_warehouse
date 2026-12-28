from datetime import datetime, timezone

import pytest

from bot.news import read_news

NOW = datetime(2026, 1, 2, 12, tzinfo=timezone.utc)


def feed(*titles, when="Fri, 02 Jan 2026 10:00:00 +0000"):
    items = "".join(f"<item><title>{t}</title><pubDate>{when}</pubDate></item>" for t in titles)
    return f"<rss><channel>{items}</channel></rss>".encode()


@pytest.fixture
def read(config):
    config["news"]["feeds"] = ["one"]
    return lambda body: read_news(config, NOW, lambda url: body)


def test_bad_news_blocks_only_that_coin(read):
    news = read(feed("Solana bridge hacked, millions stolen"))
    assert news.why_not("SOLUSDT") and news.why_not("ETHUSDT") is None


def test_good_or_no_news_blocks_nothing(read):
    news = read(feed("Ethereum surges as ETF approved"))
    assert news.why_not("ETHUSDT") is None and news.why_not("ADAUSDT") is None


def test_a_wave_of_bad_market_news_blocks_everything(read):
    news = read(feed("Bitcoin crashes in brutal selloff", "Binance hacked, funds stolen", "Tether fraud investigation"))
    assert news.why_not("ADAUSDT")


def test_common_words_are_not_tickers(read):
    news = read(feed("One hacker stole gas from near a station"))
    assert all(news.why_not(s) is None for s in ("ONEUSDT", "GASUSDT", "NEARUSDT"))


def test_old_news_is_dropped(read):
    assert read(feed("Solana hacked", when="Mon, 29 Dec 2025 10:00:00 +0000")).articles == []


def test_a_dead_feed_is_reported(config):
    def broken(url):
        raise OSError("no route")

    news = read_news(config, NOW, broken)
    assert len(news.errors) == len(config["news"]["feeds"])


@pytest.mark.parametrize("title,score", [  # real headlines, December 2026
    ("No ‘Merry Christmas’ for crypto as holiday hacks hit record high", -3),
    ("Bitcoin slips to $48.5K as Christmas rally loses steam again", -2),
])
def test_a_good_word_does_not_hide_bad_news(read, title, score):
    assert read(feed(title)).articles[0].score == score
