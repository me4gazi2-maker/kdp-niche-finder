class MarketplaceInfo {
  final String code;
  final String name;
  final String mid;
  final String currency;
  final String symbol;
  final double deliveryPerMb;
  final double minBwFixed;
  final double bwPerPage;

  const MarketplaceInfo({
    required this.code,
    required this.name,
    required this.mid,
    required this.currency,
    required this.symbol,
    required this.deliveryPerMb,
    required this.minBwFixed,
    required this.bwPerPage,
  });

  static const List<MarketplaceInfo> all = [
    MarketplaceInfo(
      code: 'us',
      name: 'Amazon.com (US)',
      mid: 'ATVPDKIKX0DER',
      currency: 'USD',
      symbol: '\$',
      deliveryPerMb: 0.15,
      minBwFixed: 1.00,
      bwPerPage: 0.012,
    ),
    MarketplaceInfo(
      code: 'uk',
      name: 'Amazon.co.uk (UK)',
      mid: 'A1F83G8C2ARO7P',
      currency: 'GBP',
      symbol: '£',
      deliveryPerMb: 0.10,
      minBwFixed: 0.85,
      bwPerPage: 0.010,
    ),
    MarketplaceInfo(
      code: 'de',
      name: 'Amazon.de (DE)',
      mid: 'A1PA6795UKMFR9',
      currency: 'EUR',
      symbol: '€',
      deliveryPerMb: 0.12,
      minBwFixed: 1.00,
      bwPerPage: 0.012,
    ),
    MarketplaceInfo(
      code: 'fr',
      name: 'Amazon.fr (FR)',
      mid: 'A13V1IB3VIYZZH',
      currency: 'EUR',
      symbol: '€',
      deliveryPerMb: 0.12,
      minBwFixed: 1.00,
      bwPerPage: 0.012,
    ),
    MarketplaceInfo(
      code: 'ca',
      name: 'Amazon.ca (CA)',
      mid: 'A2EUQ1WTGCTBG2',
      currency: 'CAD',
      symbol: 'C\$',
      deliveryPerMb: 0.15,
      minBwFixed: 1.26,
      bwPerPage: 0.016,
    ),
    MarketplaceInfo(
      code: 'es',
      name: 'Amazon.es (ES)',
      mid: 'A1RKKUPIHCS9HS',
      currency: 'EUR',
      symbol: '€',
      deliveryPerMb: 0.12,
      minBwFixed: 1.00,
      bwPerPage: 0.012,
    ),
    MarketplaceInfo(
      code: 'it',
      name: 'Amazon.it (IT)',
      mid: 'APJ6JRA9NG5V4',
      currency: 'EUR',
      symbol: '€',
      deliveryPerMb: 0.12,
      minBwFixed: 1.00,
      bwPerPage: 0.012,
    ),
    MarketplaceInfo(
      code: 'au',
      name: 'Amazon.com.au (AU)',
      mid: 'A39IBJ37TRP1C6',
      currency: 'AUD',
      symbol: 'A\$',
      deliveryPerMb: 0.15,
      minBwFixed: 1.35,
      bwPerPage: 0.017,
    ),
  ];

  static MarketplaceInfo byCode(String code) {
    return all.firstWhere(
      (m) => m.code == code.toLowerCase(),
      orElse: () => all.first,
    );
  }
}

class BookItem {
  final String source;
  final String title;
  final List<String> authors;
  final int? publishYear;
  final int? pages;
  final double? price;
  final double? rating;
  final int? reviewCount;
  final int? downloadCount;
  final String? coverUrl;
  final String? url;
  final String? asin;
  final bool publicDomain;

  const BookItem({
    required this.source,
    required this.title,
    this.authors = const [],
    this.publishYear,
    this.pages,
    this.price,
    this.rating,
    this.reviewCount,
    this.downloadCount,
    this.coverUrl,
    this.url,
    this.asin,
    this.publicDomain = false,
  });

  factory BookItem.fromJson(Map<String, dynamic> json) {
    return BookItem(
      source: (json['source'] ?? 'open_library').toString(),
      title: (json['title'] ?? 'Untitled').toString(),
      authors: (json['authors'] is List)
          ? (json['authors'] as List).map((e) => e.toString()).toList()
          : const [],
      publishYear: _toInt(json['publish_year']),
      pages: _toInt(json['pages']),
      price: _toDouble(json['price']),
      rating: _toDouble(json['rating']),
      reviewCount: _toInt(json['review_count']),
      downloadCount: _toInt(json['download_count']),
      coverUrl: json['cover_url']?.toString(),
      url: json['url']?.toString(),
      asin: json['asin']?.toString(),
      publicDomain: json['public_domain'] == true,
    );
  }

  static int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.round();
    return int.tryParse(v.toString());
  }

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString());
  }
}

class NicheScore {
  final double overallScore;
  final String grade;
  final String recommendation;
  final Map<String, double> breakdown;

  const NicheScore({
    required this.overallScore,
    required this.grade,
    required this.recommendation,
    required this.breakdown,
  });

  factory NicheScore.fromJson(Map<String, dynamic> json) {
    final raw = (json['breakdown'] as Map<String, dynamic>?) ?? {};
    return NicheScore(
      overallScore: (json['overall_score'] as num?)?.toDouble() ?? 0,
      grade: (json['grade'] ?? '').toString(),
      recommendation: (json['recommendation'] ?? '').toString(),
      breakdown: raw.map((k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0)),
    );
  }
}

class BackendSlot {
  final int slot;
  final String text;
  final int bytes;
  final int maxBytes;

  const BackendSlot({
    required this.slot,
    required this.text,
    required this.bytes,
    required this.maxBytes,
  });

  factory BackendSlot.fromJson(Map<String, dynamic> json) {
    return BackendSlot(
      slot: (json['slot'] as num?)?.toInt() ?? 1,
      text: (json['text'] ?? '').toString(),
      bytes: (json['bytes'] as num?)?.toInt() ?? 0,
      maxBytes: (json['max_bytes'] as num?)?.toInt() ?? 50,
    );
  }
}

class NicheAnalysisResult {
  final String keyword;
  final String marketplace;
  final NicheScore scoring;
  final List<String> suggestions;
  final List<BookItem> competitors;
  final List<BookItem> publicDomainBooks;
  final List<BackendSlot> backendSlots;
  final Map<String, String> providerStatus;
  final bool usedBackend;

  const NicheAnalysisResult({
    required this.keyword,
    required this.marketplace,
    required this.scoring,
    required this.suggestions,
    required this.competitors,
    required this.publicDomainBooks,
    required this.backendSlots,
    required this.providerStatus,
    required this.usedBackend,
  });
}

class SavedNiche {
  final String id;
  final String keyword;
  final String marketplace;
  final double score;
  final String grade;
  final String notes;
  final int createdAtMs;

  const SavedNiche({
    required this.id,
    required this.keyword,
    required this.marketplace,
    required this.score,
    required this.grade,
    required this.notes,
    required this.createdAtMs,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'keyword': keyword,
    'marketplace': marketplace,
    'score': score,
    'grade': grade,
    'notes': notes,
    'createdAtMs': createdAtMs,
  };

  factory SavedNiche.fromJson(Map<String, dynamic> json) => SavedNiche(
    id: (json['id'] ?? '').toString(),
    keyword: (json['keyword'] ?? '').toString(),
    marketplace: (json['marketplace'] ?? 'us').toString(),
    score: (json['score'] as num?)?.toDouble() ?? 0,
    grade: (json['grade'] ?? '').toString(),
    notes: (json['notes'] ?? '').toString(),
    createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
  );
}

class AppSettings {
  final bool useBackend;
  final String backendUrl;
  final String defaultMarketplace;
  final String googleBooksKey;
  final String rapidApiKey;
  final String rapidApiHost;
  final String keepaKey;

  const AppSettings({
    this.useBackend = false,
    this.backendUrl = 'http://10.0.2.2:8000',
    this.defaultMarketplace = 'us',
    this.googleBooksKey = '',
    this.rapidApiKey = '',
    this.rapidApiHost = 'real-time-amazon-data.p.rapidapi.com',
    this.keepaKey = '',
  });

  AppSettings copyWith({
    bool? useBackend,
    String? backendUrl,
    String? defaultMarketplace,
    String? googleBooksKey,
    String? rapidApiKey,
    String? rapidApiHost,
    String? keepaKey,
  }) {
    return AppSettings(
      useBackend: useBackend ?? this.useBackend,
      backendUrl: backendUrl ?? this.backendUrl,
      defaultMarketplace: defaultMarketplace ?? this.defaultMarketplace,
      googleBooksKey: googleBooksKey ?? this.googleBooksKey,
      rapidApiKey: rapidApiKey ?? this.rapidApiKey,
      rapidApiHost: rapidApiHost ?? this.rapidApiHost,
      keepaKey: keepaKey ?? this.keepaKey,
    );
  }
}

class RoyaltyResult {
  final String currency;
  final String symbol;
  final int royaltyRate;
  final double printingOrDeliveryCost;
  final double royaltyPerSale;
  final double marginPercent;
  final double minListPrice;
  final String note;

  const RoyaltyResult({
    required this.currency,
    required this.symbol,
    required this.royaltyRate,
    required this.printingOrDeliveryCost,
    required this.royaltyPerSale,
    required this.marginPercent,
    required this.minListPrice,
    this.note = '',
  });
}

class BsrEstimate {
  final int monthlySales;
  final double dailySales;
  final double monthlyRevenue;
  final double monthlyRoyalty;
  final String symbol;

  const BsrEstimate({
    required this.monthlySales,
    required this.dailySales,
    required this.monthlyRevenue,
    required this.monthlyRoyalty,
    required this.symbol,
  });
}
