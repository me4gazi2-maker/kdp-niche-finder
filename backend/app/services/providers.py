from __future__ import annotations

import asyncio
import json
import string
import urllib.error
import urllib.parse
import urllib.request
from typing import Any, Dict, List, Optional

from ..config import (
    AUTOCOMPLETE_DELAY_MS,
    DEFAULT_GOOGLE_BOOKS_KEY,
    DEFAULT_KEEPA_KEY,
    DEFAULT_RAPIDAPI_HOST,
    DEFAULT_RAPIDAPI_KEY,
)
from .kdp_math import get_marketplace

USER_AGENT = (
    "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36"
)


def _http_get_json(url: str, headers: Optional[Dict[str, str]] = None, timeout: int = 8) -> Any:
    req_headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    if headers:
        req_headers.update(headers)
    req = urllib.request.Request(url, headers=req_headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read().decode("utf-8", errors="replace")
        return json.loads(raw)


async def fetch_amazon_autocomplete_single(
    prefix: str,
    marketplace: str = "us",
    department: str = "digital-text",
) -> List[str]:
    mp = get_marketplace(marketplace)
    params = urllib.parse.urlencode(
        {
            "mid": mp.mid,
            "alias": department,
            "prefix": prefix,
            "limit": "10",
            "plain-mid": "1",
            "suggestion-type": "KEYWORD",
        }
    )
    url = f"https://completion.amazon.com/api/2017/suggestions?{params}"
    try:
        data = await asyncio.to_thread(_http_get_json, url, None, 7)
        items = data.get("suggestions", []) if isinstance(data, dict) else []
        return [item["value"] for item in items if isinstance(item, dict) and item.get("value")]
    except Exception:
        return []


async def fetch_amazon_autocomplete_expanded(
    seed: str,
    marketplace: str = "us",
    department: str = "digital-text",
    expand_az: bool = True,
    max_az_letters: int = 6,
) -> Dict[str, Any]:
    seed_clean = seed.strip()
    seen = set()
    ordered: List[str] = []

    base_results = await fetch_amazon_autocomplete_single(seed_clean, marketplace, department)
    for kw in base_results:
        k = kw.lower().strip()
        if k not in seen:
            seen.add(k)
            ordered.append(kw.strip())

    queries_run = 1
    if expand_az and max_az_letters > 0:
        letters = string.ascii_lowercase[:max_az_letters]
        for letter in letters:
            await asyncio.sleep(max(0.05, AUTOCOMPLETE_DELAY_MS / 1000.0))
            more = await fetch_amazon_autocomplete_single(f"{seed_clean} {letter}", marketplace, department)
            queries_run += 1
            for kw in more:
                k = kw.lower().strip()
                if k not in seen:
                    seen.add(k)
                    ordered.append(kw.strip())

    return {
        "source": "amazon_autocomplete",
        "status": "ok" if ordered else "empty_or_blocked",
        "queries_run": queries_run,
        "suggestions": ordered,
    }


async def fetch_open_library_books(query: str, limit: int = 12) -> Dict[str, Any]:
    params = urllib.parse.urlencode(
        {
            "q": query,
            "limit": str(limit),
            "fields": "key,title,author_name,first_publish_year,number_of_pages_median,isbn,cover_i,subject,ratings_average,ratings_count",
        }
    )
    url = f"https://openlibrary.org/search.json?{params}"
    try:
        data = await asyncio.to_thread(_http_get_json, url, None, 10)
        docs = data.get("docs", [])
        books = []
        for doc in docs:
            cover_id = doc.get("cover_i")
            isbns = doc.get("isbn") or []
            books.append(
                {
                    "source": "open_library",
                    "title": doc.get("title", "Untitled"),
                    "authors": doc.get("author_name", [])[:3],
                    "publish_year": doc.get("first_publish_year"),
                    "pages": doc.get("number_of_pages_median"),
                    "isbn": isbns[0] if isbns else None,
                    "rating": round(doc["ratings_average"], 2) if doc.get("ratings_average") else None,
                    "review_count": doc.get("ratings_count"),
                    "cover_url": f"https://covers.openlibrary.org/b/id/{cover_id}-M.jpg" if cover_id else None,
                    "subjects": (doc.get("subject") or [])[:5],
                    "url": f"https://openlibrary.org{doc.get('key', '')}",
                }
            )
        return {
            "source": "open_library",
            "status": "ok",
            "total_found": data.get("numFound", len(books)),
            "books": books,
        }
    except Exception as exc:
        return {"source": "open_library", "status": "error", "error": str(exc), "books": []}


async def fetch_google_books(
    query: str,
    limit: int = 10,
    api_key: Optional[str] = None,
) -> Dict[str, Any]:
    key = api_key or DEFAULT_GOOGLE_BOOKS_KEY
    params_dict = {"q": query, "maxResults": str(min(limit, 20)), "printType": "books"}
    if key:
        params_dict["key"] = key
    url = f"https://www.googleapis.com/books/v1/volumes?{urllib.parse.urlencode(params_dict)}"
    try:
        data = await asyncio.to_thread(_http_get_json, url, None, 10)
        items = data.get("items", []) or []
        books = []
        for item in items:
            info = item.get("volumeInfo", {})
            sale = item.get("saleInfo", {})
            pub_date = str(info.get("publishedDate") or "")
            year = int(pub_date[:4]) if len(pub_date) >= 4 and pub_date[:4].isdigit() else None
            list_price = sale.get("listPrice", {}) if isinstance(sale, dict) else {}
            images = info.get("imageLinks", {}) if isinstance(info.get("imageLinks"), dict) else {}
            books.append(
                {
                    "source": "google_books",
                    "title": info.get("title", "Untitled"),
                    "authors": info.get("authors", [])[:3],
                    "publish_year": year,
                    "pages": info.get("pageCount"),
                    "price": list_price.get("amount"),
                    "currency": list_price.get("currencyCode"),
                    "rating": info.get("averageRating"),
                    "review_count": info.get("ratingsCount"),
                    "cover_url": images.get("thumbnail"),
                    "subjects": info.get("categories", [])[:4],
                    "url": info.get("infoLink"),
                }
            )
        return {
            "source": "google_books",
            "status": "ok",
            "total_found": data.get("totalItems", len(books)),
            "books": books,
        }
    except Exception as exc:
        return {"source": "google_books", "status": "error", "error": str(exc), "books": []}


async def fetch_gutendex_books(query: str, limit: int = 8) -> Dict[str, Any]:
    url = f"https://gutendex.com/books/?{urllib.parse.urlencode({'search': query})}"
    try:
        data = await asyncio.to_thread(_http_get_json, url, None, 10)
        results = (data.get("results") or [])[:limit]
        books = []
        for b in results:
            authors = [a.get("name", "") for a in (b.get("authors") or []) if a.get("name")]
            formats = b.get("formats") or {}
            books.append(
                {
                    "source": "gutendex",
                    "title": b.get("title", "Untitled"),
                    "authors": authors[:3],
                    "download_count": b.get("download_count", 0),
                    "languages": b.get("languages", []),
                    "subjects": (b.get("subjects") or [])[:4],
                    "cover_url": formats.get("image/jpeg"),
                    "public_domain": True,
                    "url": f"https://www.gutenberg.org/ebooks/{b.get('id')}",
                }
            )
        return {
            "source": "gutendex",
            "status": "ok",
            "total_found": data.get("count", len(books)),
            "books": books,
        }
    except Exception as exc:
        return {"source": "gutendex", "status": "error", "error": str(exc), "books": []}


async def fetch_rapidapi_amazon_search(
    query: str,
    marketplace: str = "us",
    rapidapi_key: Optional[str] = None,
    rapidapi_host: Optional[str] = None,
) -> Dict[str, Any]:
    key = (rapidapi_key or DEFAULT_RAPIDAPI_KEY).strip()
    if not key:
        return {"source": "rapidapi_amazon", "status": "skipped_no_key", "books": []}

    host = (rapidapi_host or DEFAULT_RAPIDAPI_HOST).strip()
    country_map = {"us": "US", "uk": "GB", "de": "DE", "fr": "FR", "ca": "CA", "es": "ES", "it": "IT", "au": "AU"}
    params = urllib.parse.urlencode(
        {
            "query": query,
            "page": "1",
            "country": country_map.get(marketplace.lower(), "US"),
            "category_id": "stripbooks",
        }
    )
    url = f"https://{host}/search?{params}"
    headers = {"X-RapidAPI-Key": key, "X-RapidAPI-Host": host}
    try:
        data = await asyncio.to_thread(_http_get_json, url, headers, 12)
        products = ((data.get("data") or {}).get("products") or [])[:12]
        books = []
        for p in products:
            raw_price = str(p.get("product_price") or "").replace("$", "").replace("€", "").replace("£", "").replace(",", "").strip()
            try:
                price_val = float(raw_price) if raw_price else None
            except ValueError:
                price_val = None
            rating_raw = p.get("product_star_rating")
            try:
                rating_val = float(rating_raw) if rating_raw is not None else None
            except ValueError:
                rating_val = None
            books.append(
                {
                    "source": "amazon_live_byok",
                    "asin": p.get("asin"),
                    "title": p.get("product_title", "Untitled"),
                    "price": price_val,
                    "rating": rating_val,
                    "review_count": p.get("product_num_ratings"),
                    "is_best_seller": bool(p.get("is_best_seller")),
                    "cover_url": p.get("product_photo"),
                    "url": p.get("product_url"),
                }
            )
        return {"source": "rapidapi_amazon", "status": "ok", "books": books}
    except Exception as exc:
        return {"source": "rapidapi_amazon", "status": "error", "error": str(exc), "books": []}


async def fetch_keepa_product(
    asin: str,
    marketplace: str = "us",
    keepa_key: Optional[str] = None,
) -> Dict[str, Any]:
    key = (keepa_key or DEFAULT_KEEPA_KEY).strip()
    if not key:
        return {"source": "keepa", "status": "skipped_no_key"}

    mp = get_marketplace(marketplace)
    params = urllib.parse.urlencode({"key": key, "domain": str(mp.keepa_domain), "asin": asin.strip(), "stats": "180"})
    url = f"https://api.keepa.com/product?{params}"
    try:
        data = await asyncio.to_thread(_http_get_json, url, None, 12)
        products = data.get("products") or []
        if not products:
            return {"source": "keepa", "status": "not_found"}
        prod = products[0]
        stats = prod.get("stats") or {}
        current = stats.get("current") or []
        bsr_current = current[3] if len(current) > 3 and current[3] and current[3] > 0 else None
        price_cents = current[0] if len(current) > 0 and current[0] and current[0] > 0 else None
        return {
            "source": "keepa",
            "status": "ok",
            "asin": prod.get("asin"),
            "title": prod.get("title"),
            "current_bsr": bsr_current,
            "current_price": round(price_cents / 100.0, 2) if price_cents else None,
            "tokens_left": data.get("tokensLeft"),
        }
    except Exception as exc:
        return {"source": "keepa", "status": "error", "error": str(exc)}
