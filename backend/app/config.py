from __future__ import annotations

import os
from dataclasses import dataclass
from typing import Dict


@dataclass(frozen=True)
class MarketplaceConfig:
    code: str
    name: str
    domain: str
    mid: str
    currency: str
    symbol: str
    keepa_domain: int
    delivery_rate_per_mb: float
    min_bw_fixed_cost: float
    bw_per_page_cost: float


MARKETPLACES: Dict[str, MarketplaceConfig] = {
    "us": MarketplaceConfig(
        code="us",
        name="Amazon.com (US)",
        domain="www.amazon.com",
        mid="ATVPDKIKX0DER",
        currency="USD",
        symbol="$",
        keepa_domain=1,
        delivery_rate_per_mb=0.15,
        min_bw_fixed_cost=1.00,
        bw_per_page_cost=0.012,
    ),
    "uk": MarketplaceConfig(
        code="uk",
        name="Amazon.co.uk (UK)",
        domain="www.amazon.co.uk",
        mid="A1F83G8C2ARO7P",
        currency="GBP",
        symbol="£",
        keepa_domain=2,
        delivery_rate_per_mb=0.10,
        min_bw_fixed_cost=0.85,
        bw_per_page_cost=0.010,
    ),
    "de": MarketplaceConfig(
        code="de",
        name="Amazon.de (DE)",
        domain="www.amazon.de",
        mid="A1PA6795UKMFR9",
        currency="EUR",
        symbol="€",
        keepa_domain=3,
        delivery_rate_per_mb=0.12,
        min_bw_fixed_cost=1.00,
        bw_per_page_cost=0.012,
    ),
    "fr": MarketplaceConfig(
        code="fr",
        name="Amazon.fr (FR)",
        domain="www.amazon.fr",
        mid="A13V1IB3VIYZZH",
        currency="EUR",
        symbol="€",
        keepa_domain=4,
        delivery_rate_per_mb=0.12,
        min_bw_fixed_cost=1.00,
        bw_per_page_cost=0.012,
    ),
    "ca": MarketplaceConfig(
        code="ca",
        name="Amazon.ca (CA)",
        domain="www.amazon.ca",
        mid="A2EUQ1WTGCTBG2",
        currency="CAD",
        symbol="C$",
        keepa_domain=6,
        delivery_rate_per_mb=0.15,
        min_bw_fixed_cost=1.26,
        bw_per_page_cost=0.016,
    ),
    "es": MarketplaceConfig(
        code="es",
        name="Amazon.es (ES)",
        domain="www.amazon.es",
        mid="A1RKKUPIHCS9HS",
        currency="EUR",
        symbol="€",
        keepa_domain=9,
        delivery_rate_per_mb=0.12,
        min_bw_fixed_cost=1.00,
        bw_per_page_cost=0.012,
    ),
    "it": MarketplaceConfig(
        code="it",
        name="Amazon.it (IT)",
        domain="www.amazon.it",
        mid="APJ6JRA9NG5V4",
        currency="EUR",
        symbol="€",
        keepa_domain=8,
        delivery_rate_per_mb=0.12,
        min_bw_fixed_cost=1.00,
        bw_per_page_cost=0.012,
    ),
    "au": MarketplaceConfig(
        code="au",
        name="Amazon.com.au (AU)",
        domain="www.amazon.com.au",
        mid="A39IBJ37TRP1C6",
        currency="AUD",
        symbol="A$",
        keepa_domain=10,
        delivery_rate_per_mb=0.15,
        min_bw_fixed_cost=1.35,
        bw_per_page_cost=0.017,
    ),
}

DEFAULT_DB_PATH = os.getenv("KDP_DB_PATH", "./data/kdp_niche_finder.db")
CACHE_TTL_SECONDS = int(os.getenv("KDP_CACHE_TTL_SECONDS", "21600"))
AUTOCOMPLETE_DELAY_MS = int(os.getenv("KDP_AUTOCOMPLETE_DELAY_MS", "180"))
DEFAULT_GOOGLE_BOOKS_KEY = os.getenv("GOOGLE_BOOKS_API_KEY", "")
DEFAULT_RAPIDAPI_KEY = os.getenv("RAPIDAPI_KEY", "")
DEFAULT_RAPIDAPI_HOST = os.getenv("RAPIDAPI_AMAZON_HOST", "real-time-amazon-data.p.rapidapi.com")
DEFAULT_KEEPA_KEY = os.getenv("KEEPA_API_KEY", "")
