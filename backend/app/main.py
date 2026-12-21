from __future__ import annotations

import asyncio
import csv
import io
import os
from typing import Optional

from fastapi import FastAPI, Header, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse

from .config import MARKETPLACES
from .db import (
    add_history,
    cache_get,
    cache_set,
    delete_saved_niche,
    init_db,
    list_history,
    list_saved_niches,
    save_niche,
)
from .schemas import (
    BackendKeywordsRequest,
    BsrEstimateRequest,
    NicheAnalyzeRequest,
    RoyaltyRequest,
    SaveNicheRequest,
)
from .services.kdp_math import (
    calculate_kindle_royalty,
    calculate_paperback_royalty,
    estimate_sales_from_bsr,
    pack_backend_keywords,
    score_niche,
)
from .services.providers import (
    fetch_amazon_autocomplete_expanded,
    fetch_google_books,
    fetch_gutendex_books,
    fetch_keepa_product,
    fetch_open_library_books,
    fetch_rapidapi_amazon_search,
)

init_db()

app = FastAPI(
    title="KDP Niche Finder API",
    description="Free-first Amazon KDP niche research API combining Amazon Autocomplete, Open Library, Google Books, Gutendex, and optional BYOK keys (RapidAPI / Keepa).",
    version="1.0.0",
)

cors_origins = [o.strip() for o in os.getenv("KDP_CORS_ORIGINS", "*").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
async def health():
    return {"status": "ok", "service": "kdp-niche-finder-api", "version": "1.0.0"}


@app.get("/api/v1/marketplaces")
async def get_marketplaces():
    return {
        "marketplaces": [
            {
                "code": mp.code,
                "name": mp.name,
                "domain": mp.domain,
                "currency": mp.currency,
                "symbol": mp.symbol,
            }
            for mp in MARKETPLACES.values()
        ]
    }


@app.get("/api/v1/keywords/mine")
async def mine_keywords(
    seed: str = Query(..., min_length=2, max_length=120),
    marketplace: str = Query(default="us"),
    department: str = Query(default="digital-text"),
    expand_az: bool = Query(default=True),
    max_az_letters: int = Query(default=6, ge=0, le=26),
):
    cache_key = f"kw:{marketplace}:{department}:{expand_az}:{max_az_letters}:{seed.lower().strip()}"
    cached = cache_get(cache_key)
    if cached:
        return {**cached, "cached": True}

    result = await fetch_amazon_autocomplete_expanded(
        seed=seed,
        marketplace=marketplace,
        department=department,
        expand_az=expand_az,
        max_az_letters=max_az_letters,
    )
    payload = {
        "seed": seed.strip(),
        "marketplace": marketplace,
        "department": department,
        "count": len(result["suggestions"]),
        **result,
    }
    if result["suggestions"]:
        cache_set(cache_key, payload)
    return {**payload, "cached": False}


@app.get("/api/v1/books/competitors")
async def get_competitors(
    q: str = Query(..., min_length=2, max_length=120),
    source: str = Query(default="all"),
    marketplace: str = Query(default="us"),
    x_google_books_key: Optional[str] = Header(default=None),
    x_rapidapi_key: Optional[str] = Header(default=None),
    x_rapidapi_host: Optional[str] = Header(default=None),
):
    tasks = []
    if source in ("all", "open_library"):
        tasks.append(fetch_open_library_books(q))
    if source in ("all", "google_books"):
        tasks.append(fetch_google_books(q, api_key=x_google_books_key))
    if source in ("all", "rapidapi") and x_rapidapi_key:
        tasks.append(fetch_rapidapi_amazon_search(q, marketplace, x_rapidapi_key, x_rapidapi_host))

    results = await asyncio.gather(*tasks) if tasks else []
    combined = []
    provider_status = {}
    for res in results:
        provider_status[res["source"]] = res["status"]
        combined.extend(res.get("books", []))

    return {
        "query": q,
        "provider_status": provider_status,
        "count": len(combined),
        "books": combined,
    }


@app.get("/api/v1/books/public-domain")
async def get_public_domain_books(q: str = Query(..., min_length=2, max_length=120)):
    return await fetch_gutendex_books(q)


@app.get("/api/v1/keepa/asin/{asin}")
async def get_keepa_asin(
    asin: str,
    marketplace: str = Query(default="us"),
    x_keepa_key: Optional[str] = Header(default=None),
):
    return await fetch_keepa_product(asin=asin, marketplace=marketplace, keepa_key=x_keepa_key)


@app.post("/api/v1/niches/analyze")
async def analyze_niche(
    body: NicheAnalyzeRequest,
    x_google_books_key: Optional[str] = Header(default=None),
    x_rapidapi_key: Optional[str] = Header(default=None),
    x_rapidapi_host: Optional[str] = Header(default=None),
):
    cache_key = (
        f"niche:{body.marketplace}:{body.department}:{body.expand_az}:{body.max_az_letters}:"
        f"{body.include_public_domain}:{body.estimated_price}:{body.keyword.lower().strip()}"
    )
    if not x_rapidapi_key:
        cached = cache_get(cache_key)
        if cached:
            return {**cached, "cached": True}

    tasks = [
        fetch_amazon_autocomplete_expanded(
            seed=body.keyword,
            marketplace=body.marketplace,
            department=body.department,
            expand_az=body.expand_az,
            max_az_letters=body.max_az_letters,
        ),
        fetch_open_library_books(body.keyword, limit=10),
        fetch_google_books(body.keyword, limit=8, api_key=x_google_books_key),
    ]
    if body.include_public_domain:
        tasks.append(fetch_gutendex_books(body.keyword, limit=6))
    if x_rapidapi_key:
        tasks.append(fetch_rapidapi_amazon_search(body.keyword, body.marketplace, x_rapidapi_key, x_rapidapi_host))

    gathered = await asyncio.gather(*tasks)
    ac_res = gathered[0]
    ol_res = gathered[1]
    gb_res = gathered[2]
    idx = 3
    pd_res = gathered[idx] if body.include_public_domain else {"source": "gutendex", "status": "skipped", "books": []}
    if body.include_public_domain:
        idx += 1
    amz_res = gathered[idx] if x_rapidapi_key else {"source": "rapidapi_amazon", "status": "skipped_no_key", "books": []}

    competitors = []
    if amz_res.get("books"):
        competitors.extend(amz_res["books"])
    competitors.extend(ol_res.get("books", []))
    competitors.extend(gb_res.get("books", []))

    scoring = score_niche(
        keyword=body.keyword,
        suggestions=ac_res.get("suggestions", []),
        competitors=competitors,
        public_domain_count=len(pd_res.get("books", [])),
        estimated_price=body.estimated_price,
    )

    backend_kw = pack_backend_keywords(
        phrases=[body.keyword, *ac_res.get("suggestions", [])],
        title_words=body.keyword,
    )

    payload = {
        "keyword": body.keyword.strip(),
        "marketplace": body.marketplace,
        "department": body.department,
        "scoring": scoring,
        "suggestions": ac_res.get("suggestions", []),
        "competitors": competitors[:20],
        "public_domain_books": pd_res.get("books", []),
        "backend_keywords": backend_kw,
        "provider_status": {
            "amazon_autocomplete": ac_res.get("status"),
            "open_library": ol_res.get("status"),
            "google_books": gb_res.get("status"),
            "gutendex": pd_res.get("status"),
            "rapidapi_amazon": amz_res.get("status"),
        },
    }
    cache_set(cache_key, payload)
    add_history(
        keyword=body.keyword.strip(),
        marketplace=body.marketplace,
        score=scoring["overall_score"],
        suggestions_count=len(ac_res.get("suggestions", [])),
        competitors_count=len(competitors),
    )
    return {**payload, "cached": False}


@app.post("/api/v1/tools/royalty")
async def tool_royalty(body: RoyaltyRequest):
    if body.book_type == "kindle":
        res = calculate_kindle_royalty(
            list_price=body.list_price,
            file_size_mb=body.file_size_mb,
            rate=body.kindle_rate,
            marketplace=body.marketplace,
        )
    else:
        res = calculate_paperback_royalty(
            list_price=body.list_price,
            pages=body.pages,
            ink_type=body.ink_type,
            large_trim=body.large_trim,
            marketplace=body.marketplace,
        )
    res["estimated_monthly_sales"] = body.estimated_monthly_sales
    res["estimated_monthly_royalty"] = round(res["royalty_per_sale"] * body.estimated_monthly_sales, 2)
    return res


@app.post("/api/v1/tools/bsr-estimate")
async def tool_bsr_estimate(body: BsrEstimateRequest):
    return estimate_sales_from_bsr(
        bsr=body.bsr,
        book_type=body.book_type,
        price=body.price,
        pages=body.pages,
        marketplace=body.marketplace,
    )


@app.post("/api/v1/tools/backend-keywords")
async def tool_backend_keywords(body: BackendKeywordsRequest):
    return pack_backend_keywords(
        phrases=body.phrases,
        title_words=body.title_words or "",
        slots=body.slots,
        max_bytes_per_slot=body.max_bytes_per_slot,
    )


@app.get("/api/v1/saved")
async def get_saved():
    items = list_saved_niches()
    return {"count": len(items), "items": items}


@app.post("/api/v1/saved")
async def create_saved(body: SaveNicheRequest):
    return save_niche(
        keyword=body.keyword,
        marketplace=body.marketplace,
        department=body.department,
        score=body.score,
        grade=body.grade,
        notes=body.notes,
        snapshot=body.snapshot,
    )


@app.delete("/api/v1/saved/{niche_id}")
async def remove_saved(niche_id: int):
    deleted = delete_saved_niche(niche_id)
    if not deleted:
        raise HTTPException(status_code=404, detail="Saved niche not found")
    return {"deleted": True, "id": niche_id}


@app.get("/api/v1/history")
async def get_history(limit: int = Query(default=25, ge=1, le=100)):
    items = list_history(limit=limit)
    return {"count": len(items), "items": items}


@app.get("/api/v1/export/saved.csv")
async def export_saved_csv():
    items = list_saved_niches()
    buf = io.StringIO()
    writer = csv.writer(buf)
    writer.writerow(["id", "keyword", "marketplace", "department", "score", "grade", "notes", "created_at"])
    for item in items:
        writer.writerow([
            item["id"],
            item["keyword"],
            item["marketplace"],
            item["department"],
            item["score"],
            item["grade"],
            item["notes"],
            item["created_at"],
        ])
    buf.seek(0)
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": 'attachment; filename="kdp_saved_niches.csv"'},
    )
