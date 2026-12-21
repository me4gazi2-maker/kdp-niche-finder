from __future__ import annotations

from typing import Any, Dict, List, Literal, Optional
from pydantic import BaseModel, Field


class NicheAnalyzeRequest(BaseModel):
    keyword: str = Field(..., min_length=2, max_length=120)
    marketplace: str = Field(default="us")
    department: Literal["digital-text", "stripbooks", "aps"] = "digital-text"
    expand_az: bool = True
    max_az_letters: int = Field(default=6, ge=0, le=26)
    include_public_domain: bool = True
    estimated_price: float = Field(default=4.99, ge=0.99, le=250.0)


class RoyaltyRequest(BaseModel):
    book_type: Literal["kindle", "paperback"] = "paperback"
    marketplace: str = "us"
    list_price: float = Field(..., gt=0, le=500)
    pages: int = Field(default=120, ge=24, le=828)
    ink_type: Literal["bw", "standard_color", "premium_color"] = "bw"
    large_trim: bool = False
    file_size_mb: float = Field(default=2.0, ge=0.1, le=650.0)
    kindle_rate: Literal[35, 70] = 70
    estimated_monthly_sales: int = Field(default=100, ge=0, le=500000)


class BsrEstimateRequest(BaseModel):
    bsr: int = Field(..., ge=1, le=20_000_000)
    book_type: Literal["kindle", "paperback"] = "paperback"
    price: float = Field(default=9.99, gt=0, le=500)
    pages: int = Field(default=120, ge=24, le=828)
    marketplace: str = "us"


class BackendKeywordsRequest(BaseModel):
    phrases: List[str] = Field(..., min_length=1)
    title_words: Optional[str] = ""
    slots: int = Field(default=7, ge=1, le=7)
    max_bytes_per_slot: int = Field(default=50, ge=20, le=100)


class SaveNicheRequest(BaseModel):
    keyword: str = Field(..., min_length=2, max_length=120)
    marketplace: str = "us"
    department: str = "digital-text"
    score: float = Field(..., ge=0, le=100)
    grade: str
    notes: str = ""
    snapshot: Dict[str, Any] = Field(default_factory=dict)
