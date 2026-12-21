import 'dart:convert';
import 'dart:math' as math;

import '../models/kdp_models.dart';

class KdpEngine {
  static const Set<String> _stopWords = {
    'a', 'an', 'and', 'are', 'as', 'at', 'be', 'by', 'for', 'from', 'in', 'is',
    'it', 'of', 'on', 'or', 'that', 'the', 'to', 'with', 'book', 'books', 'ebook',
    'kindle', 'paperback', 'edition', 'new', 'best', 'free', 'buy',
  };

  static List<String> _tokenize(String text) {
    final cleaned = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF\s-]'), ' ');
    return cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();
  }

  static int utf8ByteLength(String text) => utf8.encode(text).length;

  static RoyaltyResult calculateKindle({
    required double listPrice,
    required double fileSizeMb,
    required int preferredRate,
    required String marketplaceCode,
  }) {
    final mp = MarketplaceInfo.byCode(marketplaceCode);
    final eligible70 = listPrice >= 2.99 && listPrice <= 9.99;
    final rate = (preferredRate == 70 && eligible70) ? 70 : 35;
    final delivery = rate == 70
        ? double.parse((fileSizeMb * mp.deliveryPerMb).toStringAsFixed(2))
        : 0.0;
    final royalty = math.max(
      0.0,
      double.parse(((listPrice * rate / 100.0) - delivery).toStringAsFixed(2)),
    );
    final margin = listPrice > 0
        ? double.parse(((royalty / listPrice) * 100.0).toStringAsFixed(1))
        : 0.0;
    return RoyaltyResult(
      currency: mp.currency,
      symbol: mp.symbol,
      royaltyRate: rate,
      printingOrDeliveryCost: delivery,
      royaltyPerSale: royalty,
      marginPercent: margin,
      minListPrice: rate == 35 ? 0.99 : 2.99,
      note: (preferredRate == 70 && !eligible70)
          ? 'نسبة 70% متاحة فقط بين 2.99 و 9.99؛ تم تطبيق 35% تلقائياً.'
          : '',
    );
  }

  static RoyaltyResult calculatePaperback({
    required double listPrice,
    required int pages,
    required String inkType,
    required bool largeTrim,
    required String marketplaceCode,
  }) {
    final mp = MarketplaceInfo.byCode(marketplaceCode);
    double cost;
    if (inkType == 'bw') {
      if (pages <= 108) {
        cost = largeTrim ? 2.84 : 2.30;
      } else {
        cost = mp.minBwFixed + pages * mp.bwPerPage * (largeTrim ? 1.42 : 1.0);
      }
    } else if (inkType == 'standard_color') {
      cost = 1.00 + pages * (largeTrim ? 0.042 : 0.0255);
    } else {
      cost = 1.00 + pages * (largeTrim ? 0.080 : 0.065);
    }
    final printing = double.parse(cost.toStringAsFixed(2));
    final minPrice = double.parse((printing / 0.60).toStringAsFixed(2));
    final royalty = math.max(
      0.0,
      double.parse(((listPrice * 0.60) - printing).toStringAsFixed(2)),
    );
    final margin = listPrice > 0
        ? double.parse(((royalty / listPrice) * 100.0).toStringAsFixed(1))
        : 0.0;
    return RoyaltyResult(
      currency: mp.currency,
      symbol: mp.symbol,
      royaltyRate: 60,
      printingOrDeliveryCost: printing,
      royaltyPerSale: royalty,
      marginPercent: margin,
      minListPrice: minPrice,
      note: listPrice < minPrice
          ? 'السعر أقل من الحد الأدنى المطلوب للطباعة (${mp.symbol}${minPrice.toStringAsFixed(2)}).'
          : '',
    );
  }

  static BsrEstimate estimateSalesFromBsr({
    required int bsr,
    required bool isKindle,
    required double price,
    required int pages,
    required String marketplaceCode,
  }) {
    const multipliers = {
      'us': 1.0,
      'uk': 0.42,
      'de': 0.45,
      'fr': 0.25,
      'ca': 0.22,
      'es': 0.18,
      'it': 0.16,
      'au': 0.12,
    };
    final mult = multipliers[marketplaceCode.toLowerCase()] ?? 1.0;
    final clamped = math.max(1, bsr);
    final daily = isKindle
        ? 6000.0 * math.pow(clamped, -0.78) * mult
        : 4200.0 * math.pow(clamped, -0.76) * mult;
    final dailyRounded = math.max(0.05, double.parse(daily.toStringAsFixed(2)));
    final monthly = math.max(1, (dailyRounded * 30).round());
    final royalty = isKindle
        ? calculateKindle(
            listPrice: price,
            fileSizeMb: 2.0,
            preferredRate: 70,
            marketplaceCode: marketplaceCode,
          )
        : calculatePaperback(
            listPrice: price,
            pages: pages,
            inkType: 'bw',
            largeTrim: false,
            marketplaceCode: marketplaceCode,
          );
    return BsrEstimate(
      monthlySales: monthly,
      dailySales: dailyRounded,
      monthlyRevenue: double.parse((monthly * price).toStringAsFixed(2)),
      monthlyRoyalty:
          double.parse((monthly * royalty.royaltyPerSale).toStringAsFixed(2)),
      symbol: royalty.symbol,
    );
  }

  static List<BackendSlot> packBackendKeywords({
    required List<String> phrases,
    String titleWords = '',
    int slots = 7,
    int maxBytesPerSlot = 50,
  }) {
    final excluded = <String>{..._tokenize(titleWords), ..._stopWords};
    final seen = <String>{};
    final candidates = <String>[];

    for (final phrase in phrases) {
      for (final word in _tokenize(phrase)) {
        if (excluded.contains(word) || seen.contains(word)) continue;
        seen.add(word);
        candidates.add(word);
      }
    }

    final result = <BackendSlot>[];
    final current = <String>[];
    var currentBytes = 0;

    for (final word in candidates) {
      final wBytes = utf8ByteLength(word);
      if (wBytes > maxBytesPerSlot) continue;
      final sep = current.isEmpty ? 0 : 1;
      if (currentBytes + sep + wBytes <= maxBytesPerSlot) {
        current.add(word);
        currentBytes += sep + wBytes;
      } else {
        if (result.length < slots) {
          final text = current.join(' ');
          result.add(BackendSlot(
            slot: result.length + 1,
            text: text,
            bytes: utf8ByteLength(text),
            maxBytes: maxBytesPerSlot,
          ));
        }
        if (result.length >= slots) {
          current.clear();
          break;
        }
        current
          ..clear()
          ..add(word);
        currentBytes = wBytes;
      }
    }

    if (current.isNotEmpty && result.length < slots) {
      final text = current.join(' ');
      result.add(BackendSlot(
        slot: result.length + 1,
        text: text,
        bytes: utf8ByteLength(text),
        maxBytes: maxBytesPerSlot,
      ));
    }

    while (result.length < slots) {
      result.add(BackendSlot(
        slot: result.length + 1,
        text: '',
        bytes: 0,
        maxBytes: maxBytesPerSlot,
      ));
    }

    return result;
  }

  static NicheScore scoreNiche({
    required String keyword,
    required List<String> suggestions,
    required List<BookItem> competitors,
    required int publicDomainCount,
    double estimatedPrice = 4.99,
  }) {
    final wordCount = _tokenize(keyword).length;
    final demand = suggestions.isEmpty
        ? 30.0
        : math.min(100.0, 25.0 + suggestions.length * 2.2);

    var competition = competitors.isEmpty
        ? 70.0
        : competitors.length <= 8
            ? 86.0
            : competitors.length <= 15
                ? 72.0
                : 54.0;
    final reviewed = competitors
        .where((b) => b.reviewCount != null)
        .map((b) => b.reviewCount!)
        .toList();
    if (reviewed.isNotEmpty) {
      final avgRev = reviewed.reduce((a, b) => a + b) / reviewed.length;
      if (avgRev < 50) {
        competition = math.min(100.0, competition + 12);
      } else if (avgRev < 250) {
        competition = math.min(100.0, competition + 4);
      } else if (avgRev > 1000) {
        competition = math.max(15.0, competition - 22);
      }
    }

    final specificity = wordCount >= 5
        ? 94.0
        : wordCount == 4
            ? 86.0
            : wordCount == 3
                ? 74.0
                : wordCount == 2
                    ? 52.0
                    : 28.0;

    final pricing = (estimatedPrice >= 2.99 && estimatedPrice <= 9.99)
        ? 85.0
        : (estimatedPrice > 9.99 && estimatedPrice <= 19.99)
            ? 92.0
            : estimatedPrice > 19.99
                ? 78.0
                : 45.0;

    final years = competitors
        .where((b) => b.publishYear != null && b.publishYear! >= 1900)
        .map((b) => b.publishYear!)
        .toList();
    final avgYear = years.isEmpty
        ? 2020.0
        : years.reduce((a, b) => a + b) / years.length;
    var opportunity = 62.0;
    if (avgYear <= 2018) opportunity += 18.0;
    if (avgYear >= 2024) opportunity += 10.0;
    if (publicDomainCount > 0) opportunity = math.min(100.0, opportunity + 10.0);

    final overall = double.parse((demand * 0.25 +
            competition * 0.25 +
            specificity * 0.20 +
            pricing * 0.15 +
            opportunity * 0.15)
        .toStringAsFixed(1));

    String grade;
    String recommendation;
    if (overall >= 80) {
      grade = 'ممتاز';
      recommendation =
          'نيتش واعد جداً — الطلب واضح والتخصص قوي. ابدأ بتحليل المنافسين وتصميم غلاف جذاب.';
    } else if (overall >= 65) {
      grade = 'جيد جداً';
      recommendation =
          'فرصة جيدة للدخول؛ جرّب التعمق بكلمات فرعية من الاقتراحات لزيادة التخصص.';
    } else if (overall >= 50) {
      grade = 'متوسط';
      recommendation =
          'منافسة مرتفعة أو الكلمة عامة. أضف فئة مستهدفة مثل beginners أو kids أو seniors.';
    } else {
      grade = 'ضعيف';
      recommendation =
          'كلمة واسعة جداً أو إشارات الطلب ضعيفة. اختر عبارة أطول وأكثر تحديداً.';
    }

    return NicheScore(
      overallScore: overall,
      grade: grade,
      recommendation: recommendation,
      breakdown: {
        'demand': double.parse(demand.toStringAsFixed(1)),
        'competition': double.parse(competition.toStringAsFixed(1)),
        'specificity': double.parse(specificity.toStringAsFixed(1)),
        'pricing': double.parse(pricing.toStringAsFixed(1)),
        'opportunity': double.parse(opportunity.toStringAsFixed(1)),
      },
    );
  }
}
