from __future__ import annotations

import asyncio
import os
import tempfile
import unittest

from app import db
from app.main import analyze_niche, create_saved, get_marketplaces, get_saved, remove_saved, tool_backend_keywords, tool_bsr_estimate, tool_royalty
from app.schemas import BackendKeywordsRequest, BsrEstimateRequest, RoyaltyRequest, SaveNicheRequest
from app.services.kdp_math import (
    calculate_kindle_royalty,
    calculate_paperback_royalty,
    estimate_sales_from_bsr,
    pack_backend_keywords,
    score_niche,
)


class KdpBackendTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmpdir = tempfile.TemporaryDirectory()
        os.environ["KDP_DB_PATH"] = os.path.join(self.tmpdir.name, "test.db")
        db.init_db()

    def tearDown(self) -> None:
        self.tmpdir.cleanup()

    def test_kindle_royalty_70_and_fallback(self) -> None:
        r70 = calculate_kindle_royalty(4.99, file_size_mb=2.0, rate=70, marketplace="us")
        self.assertEqual(r70["royalty_rate"], 70)
        self.assertEqual(r70["printing_or_delivery_cost"], 0.30)
        self.assertAlmostEqual(r70["royalty_per_sale"], 3.19, places=2)

        r35 = calculate_kindle_royalty(1.99, file_size_mb=2.0, rate=70, marketplace="us")
        self.assertEqual(r35["royalty_rate"], 35)
        self.assertFalse(r35["eligible_for_70_percent"])

    def test_paperback_royalty(self) -> None:
        pb = calculate_paperback_royalty(12.99, pages=120, ink_type="bw", large_trim=False, marketplace="us")
        self.assertGreater(pb["printing_or_delivery_cost"], 2.0)
        self.assertGreater(pb["royalty_per_sale"], 4.0)
        self.assertGreater(pb["min_list_price"], 3.5)

    def test_bsr_estimation_monotonic(self) -> None:
        fast = estimate_sales_from_bsr(1000, book_type="paperback", price=9.99)
        slow = estimate_sales_from_bsr(100000, book_type="paperback", price=9.99)
        self.assertGreater(fast["estimated_monthly_sales"], slow["estimated_monthly_sales"])

    def test_backend_keywords_utf8_bytes(self) -> None:
        phrases = [
            "mindful coloring book for adults stress relief",
            "easy mandala floral botanical relaxation therapy",
            "تلوين للكبار استرخاء رسومات سهلة",
        ]
        packed = pack_backend_keywords(phrases, title_words="coloring book adults", slots=7, max_bytes_per_slot=50)
        self.assertEqual(len(packed["slots"]), 7)
        for slot in packed["slots"]:
            self.assertLessEqual(len(slot["text"].encode("utf-8")), 50)
        joined = " ".join(s["text"] for s in packed["slots"])
        self.assertNotIn("adults", joined.split())

    def test_niche_scoring_range(self) -> None:
        scored = score_niche(
            keyword="bold easy cozy coloring book seniors",
            suggestions=[f"cozy coloring {i}" for i in range(25)],
            competitors=[{"title": "A", "review_count": 30, "publish_year": 2024}],
            public_domain_count=2,
            estimated_price=7.99,
        )
        self.assertGreaterEqual(scored["overall_score"], 75)
        self.assertLessEqual(scored["overall_score"], 100)

    def test_sqlite_saved_crud_and_endpoints(self) -> None:
        markets = asyncio.run(get_marketplaces())
        self.assertGreaterEqual(len(markets["marketplaces"]), 8)

        created = asyncio.run(
            create_saved(
                SaveNicheRequest(
                    keyword="cozy mystery cats",
                    marketplace="us",
                    score=84.5,
                    grade="ممتاز",
                    notes="low competition",
                )
            )
        )
        saved = asyncio.run(get_saved())
        self.assertEqual(saved["count"], 1)
        self.assertEqual(saved["items"][0]["keyword"], "cozy mystery cats")

        royalty = asyncio.run(tool_royalty(RoyaltyRequest(book_type="paperback", list_price=14.99, pages=140)))
        self.assertGreater(royalty["estimated_monthly_royalty"], 0)

        bsr = asyncio.run(tool_bsr_estimate(BsrEstimateRequest(bsr=5000, book_type="kindle", price=4.99)))
        self.assertGreater(bsr["estimated_monthly_sales"], 0)

        bk = asyncio.run(tool_backend_keywords(BackendKeywordsRequest(phrases=["dogs journal gift", "puppy logbook"])))
        self.assertEqual(len(bk["slots"]), 7)

        deleted = asyncio.run(remove_saved(created["id"]))
        self.assertTrue(deleted["deleted"])


if __name__ == "__main__":
    unittest.main()
