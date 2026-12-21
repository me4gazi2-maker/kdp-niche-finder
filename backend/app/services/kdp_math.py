from __future__ import annotations

import math
import re
from typing import Any, Dict, List, Set

from ..config import MARKETPLACES


STOP_WORDS: Set[str] = {
    "a", "an", "and", "are", "as", "at", "be", "by", "for", "from", "in", "is",
    "it", "of", "on", "or", "that", "the", "to", "with", "book", "books", "ebook",
    "kindle", "paperback", "edition", "new", "best", "free", "buy",
}


def get_marketplace(code: str):
    return MARKETPLACES.get(code.lower(), MARKETPLACES["us"])


def calculate_kindle_royalty(
    list_price: float,
    file_size_mb: float = 2.0,
    rate: int = 70,
    marketplace: str = "us",
) -> Dict[str, Any]:
    mp = get_marketplace(marketplace)
    eligible_70 = 2.99 <= list_price <= 9.99
    effective_rate = 70 if (rate == 70 and eligible_70) else 35
    delivery_fee = round(file_size_mb * mp.delivery_rate_per_mb, 2) if effective_rate == 70 else 0.0
    royalty = max(0.0, round((list_price * (effective_rate / 100.0)) - delivery_fee, 2))
    margin_pct = round((royalty / list_price) * 100.0, 1) if list_price > 0 else 0.0

    note = ""
    if rate == 70 and not eligible_70:
        note = "نسبة 70% متاحة فقط بين 2.99 و 9.99؛ تم تطبيق نسبة 35% تلقائياً."

    return {
        "book_type": "kindle",
        "marketplace": mp.code,
        "currency": mp.currency,
        "symbol": mp.symbol,
        "list_price": round(list_price, 2),
        "royalty_rate": effective_rate,
        "printing_or_delivery_cost": delivery_fee,
        "royalty_per_sale": royalty,
        "margin_percent": margin_pct,
        "min_list_price": 0.99 if effective_rate == 35 else 2.99,
        "eligible_for_70_percent": eligible_70,
        "note": note,
    }


def calculate_paperback_royalty(
    list_price: float,
    pages: int = 120,
    ink_type: str = "bw",
    large_trim: bool = False,
    marketplace: str = "us",
) -> Dict[str, Any]:
    mp = get_marketplace(marketplace)

    # KDP printing cost model (US baseline scaled gently to other marketplaces)
    if ink_type == "bw":
        if pages <= 108:
            base_cost = 2.84 if large_trim else 2.30
        else:
            fixed = mp.min_bw_fixed_cost
            per_page = mp.bw_per_page_cost * (1.42 if large_trim else 1.0)
            base_cost = fixed + (pages * per_page)
    elif ink_type == "standard_color":
        base_cost = 1.00 + (pages * (0.042 if large_trim else 0.0255))
    else:  # premium_color
        base_cost = 1.00 + (pages * (0.080 if large_trim else 0.065))

    printing_cost = round(base_cost, 2)
    min_list_price = round(printing_cost / 0.60, 2)
    royalty = max(0.0, round((list_price * 0.60) - printing_cost, 2))
    margin_pct = round((royalty / list_price) * 100.0, 1) if list_price > 0 else 0.0

    note = ""
    if list_price < min_list_price:
        note = f"السعر أقل من الحد الأدنى المطلوب للطباعة ({mp.symbol}{min_list_price:.2f})."

    return {
        "book_type": "paperback",
        "marketplace": mp.code,
        "currency": mp.currency,
        "symbol": mp.symbol,
        "list_price": round(list_price, 2),
        "pages": pages,
        "ink_type": ink_type,
        "large_trim": large_trim,
        "royalty_rate": 60,
        "printing_or_delivery_cost": printing_cost,
        "royalty_per_sale": royalty,
        "margin_percent": margin_pct,
        "min_list_price": min_list_price,
        "note": note,
    }


def estimate_sales_from_bsr(
    bsr: int,
    book_type: str = "paperback",
    price: float = 9.99,
    pages: int = 120,
    marketplace: str = "us",
) -> Dict[str, Any]:
    """Approximate monthly unit sales and royalty from Amazon BSR using power-law curve."""
    mp_multiplier = {
        "us": 1.0,
        "uk": 0.42,
        "de": 0.45,
        "fr": 0.25,
        "ca": 0.22,
        "es": 0.18,
        "it": 0.16,
        "au": 0.12,
    }.get(marketplace.lower(), 1.0)

    bsr_clamped = max(1, bsr)
    if book_type == "kindle":
        # Rough daily Kindle Store curve
        daily = 6000.0 * math.pow(bsr_clamped, -0.78) * mp_multiplier
        royalty_info = calculate_kindle_royalty(price, marketplace=marketplace)
    else:
        # Rough daily Books Paperback curve
        daily = 4200.0 * math.pow(bsr_clamped, -0.76) * mp_multiplier
        royalty_info = calculate_paperback_royalty(price, pages=pages, marketplace=marketplace)

    daily_sales = max(0.05, round(daily, 2))
    monthly_sales = max(1, int(round(daily_sales * 30)))
    monthly_revenue = round(monthly_sales * price, 2)
    monthly_royalty = round(monthly_sales * royalty_info["royalty_per_sale"], 2)

    return {
        "bsr": bsr_clamped,
        "book_type": book_type,
        "marketplace": marketplace.lower(),
        "currency": royalty_info["currency"],
        "symbol": royalty_info["symbol"],
        "estimated_daily_sales": daily_sales,
        "estimated_monthly_sales": monthly_sales,
        "royalty_per_sale": royalty_info["royalty_per_sale"],
        "estimated_monthly_revenue": monthly_revenue,
        "estimated_monthly_royalty": monthly_royalty,
        "confidence": "تقريبي (يعتمد على منحنى BSR قياسي؛ يُفضّل التحقق بمفتاح Keepa أو RapidAPI)",
    }


def _tokenize(text: str) -> List[str]:
    # Support Latin + Arabic tokens while stripping punctuation
    cleaned = re.sub(r"[^\w\u0600-\u06FF\s-]", " ", text.lower())
    return [t for t in cleaned.split() if len(t) >= 2]


def pack_backend_keywords(
    phrases: List[str],
    title_words: str = "",
    slots: int = 7,
    max_bytes_per_slot: int = 50,
) -> Dict[str, Any]:
    """Pack unique KDP keywords into 7 slots strictly limited by UTF-8 byte length."""
    excluded = set(_tokenize(title_words or "")) | STOP_WORDS
    seen: Set[str] = set()
    ordered_words: List[str] = []

    for phrase in phrases:
        for word in _tokenize(phrase):
            if word in excluded or word in seen:
                continue
            seen.add(word)
            ordered_words.append(word)

    packed: List[Dict[str, Any]] = []
    current_words: List[str] = []
    current_bytes = 0

    for word in ordered_words:
        word_bytes = len(word.encode("utf-8"))
        if word_bytes > max_bytes_per_slot:
            continue
        sep_bytes = 1 if current_words else 0
        if current_bytes + sep_bytes + word_bytes <= max_bytes_per_slot:
            current_words.append(word)
            current_bytes += sep_bytes + word_bytes
        else:
            if len(packed) < slots:
                text = " ".join(current_words)
                packed.append(
                    {
                        "slot": len(packed) + 1,
                        "text": text,
                        "bytes": len(text.encode("utf-8")),
                        "max_bytes": max_bytes_per_slot,
                    }
                )
            if len(packed) >= slots:
                current_words = []
                break
            current_words = [word]
            current_bytes = word_bytes

    if current_words and len(packed) < slots:
        text = " ".join(current_words)
        packed.append(
            {
                "slot": len(packed) + 1,
                "text": text,
                "bytes": len(text.encode("utf-8")),
                "max_bytes": max_bytes_per_slot,
            }
        )

    while len(packed) < slots:
        packed.append({"slot": len(packed) + 1, "text": "", "bytes": 0, "max_bytes": max_bytes_per_slot})

    return {
        "slots": packed,
        "unique_words_used": sum(len(s["text"].split()) for s in packed if s["text"]),
        "total_candidates": len(ordered_words),
        "max_bytes_per_slot": max_bytes_per_slot,
    }


def score_niche(
    keyword: str,
    suggestions: List[str],
    competitors: List[Dict[str, Any]],
    public_domain_count: int = 0,
    estimated_price: float = 4.99,
) -> Dict[str, Any]:
    """Composite 0-100 KDP niche score inspired by kdp-scout and amazon-niche-finder."""
    words = _tokenize(keyword)
    word_count = len(words)

    # 1. Demand signal (0-100): autocomplete breadth + recent publications
    sugg_count = len(suggestions)
    demand_score = min(100.0, round(25.0 + sugg_count * 2.2, 1))
    if sugg_count == 0:
        demand_score = 30.0

    # 2. Competition signal (0-100): fewer exact heavy-reviewed competitors = better
    comp_count = len(competitors)
    avg_reviews = 0.0
    reviewed = [c["review_count"] for c in competitors if isinstance(c.get("review_count"), (int, float))]
    if reviewed:
        avg_reviews = sum(reviewed) / len(reviewed)

    if comp_count == 0:
        competition_score = 70.0
    elif comp_count <= 8:
        competition_score = 86.0
    elif comp_count <= 15:
        competition_score = 72.0
    else:
        competition_score = 54.0

    if reviewed:
        if avg_reviews < 50:
            competition_score = min(100.0, competition_score + 12)
        elif avg_reviews < 250:
            competition_score = min(100.0, competition_score + 4)
        elif avg_reviews > 1000:
            competition_score = max(15.0, competition_score - 22)

    # 3. Specificity / Long-tail score (0-100)
    if word_count >= 5:
        specificity_score = 94.0
    elif word_count == 4:
        specificity_score = 86.0
    elif word_count == 3:
        specificity_score = 74.0
    elif word_count == 2:
        specificity_score = 52.0
    else:
        specificity_score = 28.0

    # 4. Royalty / Pricing potential (0-100)
    if 2.99 <= estimated_price <= 9.99:
        pricing_score = 85.0
    elif 9.99 < estimated_price <= 19.99:
        pricing_score = 92.0
    elif estimated_price > 19.99:
        pricing_score = 78.0
    else:
        pricing_score = 45.0

    # 5. Opportunity / Gap score (0-100): edition age & public-domain options
    recent_years = [
        c["publish_year"]
        for c in competitors
        if isinstance(c.get("publish_year"), int) and c["publish_year"] >= 1900
    ]
    avg_year = sum(recent_years) / len(recent_years) if recent_years else 2020
    opportunity_score = 62.0
    if avg_year <= 2018:
        opportunity_score += 18.0  # Older catalog = room for refreshed modern book
    elif avg_year >= 2024:
        opportunity_score += 10.0  # Fresh trending niche
    if public_domain_count > 0:
        opportunity_score = min(100.0, opportunity_score + 10.0)

    overall = round(
        demand_score * 0.25
        + competition_score * 0.25
        + specificity_score * 0.20
        + pricing_score * 0.15
        + opportunity_score * 0.15,
        1,
    )

    if overall >= 80:
        grade = "ممتاز"
        recommendation = "نيتش واعد جداً — الطلب واضح والتخصص قوي. ابدأ بتحليل العناوين والمراجعات وتصميم غلاف مميز."
    elif overall >= 65:
        grade = "جيد جداً"
        recommendation = "فرصة جيدة للدخول؛ جرّب التعمق بكلمات فرعية من الاقتراحات لزيادة التخصص وتقليل المنافسة."
    elif overall >= 50:
        grade = "متوسط"
        recommendation = "منافسة مرتفعة أو الكلمة عامة. أضف جمهوراً مستهدفاً (مثل: kids, seniors, beginners) لرفع الدرجة."
    else:
        grade = "ضعيف"
        recommendation = "كلمة واسعة جداً أو إشارات الطلب ضعيفة. اختر نيتشاً أطول وأكثر تحديداً قبل الاستثمار فيه."

    return {
        "overall_score": overall,
        "grade": grade,
        "recommendation": recommendation,
        "breakdown": {
            "demand": round(demand_score, 1),
            "competition": round(competition_score, 1),
            "specificity": round(specificity_score, 1),
            "pricing": round(pricing_score, 1),
            "opportunity": round(opportunity_score, 1),
        },
        "metrics": {
            "suggestions_count": sugg_count,
            "competitors_analyzed": comp_count,
            "avg_review_count": round(avg_reviews, 1) if reviewed else None,
            "avg_publish_year": round(avg_year, 1) if recent_years else None,
            "public_domain_matches": public_domain_count,
            "word_count": word_count,
        },
    }
