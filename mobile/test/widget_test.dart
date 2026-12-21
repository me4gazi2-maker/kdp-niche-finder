import 'package:flutter_test/flutter_test.dart';
import 'package:kdp_niche_finder/models/kdp_models.dart';
import 'package:kdp_niche_finder/services/kdp_engine.dart';

void main() {
  test('Kindle 70% royalty calculation and fallback', () {
    final r70 = KdpEngine.calculateKindle(
      listPrice: 4.99,
      fileSizeMb: 2.0,
      preferredRate: 70,
      marketplaceCode: 'us',
    );
    expect(r70.royaltyRate, 70);
    expect(r70.printingOrDeliveryCost, 0.30);
    expect(r70.royaltyPerSale, closeTo(3.19, 0.01));

    final r35 = KdpEngine.calculateKindle(
      listPrice: 1.99,
      fileSizeMb: 2.0,
      preferredRate: 70,
      marketplaceCode: 'us',
    );
    expect(r35.royaltyRate, 35);
  });

  test('Backend keyword packer enforces 50 UTF-8 bytes per slot', () {
    final slots = KdpEngine.packBackendKeywords(
      phrases: [
        'cozy bold coloring book adults stress relief',
        'تلوين للكبار استرخاء رسومات سهلة',
      ],
      titleWords: 'coloring book adults',
    );
    expect(slots.length, 7);
    for (final s in slots) {
      expect(KdpEngine.utf8ByteLength(s.text), lessThanOrEqualTo(50));
    }
  });

  test('BSR estimator returns higher monthly sales for lower BSR', () {
    final high = KdpEngine.estimateSalesFromBsr(
      bsr: 1000,
      isKindle: false,
      price: 12.99,
      pages: 120,
      marketplaceCode: 'us',
    );
    final low = KdpEngine.estimateSalesFromBsr(
      bsr: 150000,
      isKindle: false,
      price: 12.99,
      pages: 120,
      marketplaceCode: 'us',
    );
    expect(high.monthlySales, greaterThan(low.monthlySales));
  });

  test('Niche scorer returns valid 0-100 score', () {
    final score = KdpEngine.scoreNiche(
      keyword: 'bold easy cozy coloring seniors',
      suggestions: List.generate(20, (i) => 'coloring niche $i'),
      competitors: const [
        BookItem(source: 'open_library', title: 'Sample', reviewCount: 25, publishYear: 2024),
      ],
      publicDomainCount: 1,
    );
    expect(score.overallScore, greaterThanOrEqualTo(75));
    expect(score.overallScore, lessThanOrEqualTo(100));
  });
}
