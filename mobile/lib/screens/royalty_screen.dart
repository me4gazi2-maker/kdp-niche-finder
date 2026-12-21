import 'package:material_ui/material_ui.dart';

import '../services/kdp_engine.dart';

class RoyaltyScreen extends StatefulWidget {
  final String defaultMarketplace;

  const RoyaltyScreen({super.key, required this.defaultMarketplace});

  @override
  State<RoyaltyScreen> createState() => _RoyaltyScreenState();
}

class _RoyaltyScreenState extends State<RoyaltyScreen> {
  bool _isKindle = false;
  late String _marketplace;
  double _price = 12.99;
  int _pages = 120;
  double _fileSizeMb = 2.0;
  String _inkType = 'bw';
  bool _largeTrim = false;
  int _bsr = 15000;

  @override
  void initState() {
    super.initState();
    _marketplace = widget.defaultMarketplace;
  }

  @override
  Widget build(BuildContext context) {
    final royalty = _isKindle
        ? KdpEngine.calculateKindle(
            listPrice: _price,
            fileSizeMb: _fileSizeMb,
            preferredRate: 70,
            marketplaceCode: _marketplace,
          )
        : KdpEngine.calculatePaperback(
            listPrice: _price,
            pages: _pages,
            inkType: _inkType,
            largeTrim: _largeTrim,
            marketplaceCode: _marketplace,
          );

    final bsrEst = KdpEngine.estimateSalesFromBsr(
      bsr: _bsr,
      isKindle: _isKindle,
      price: _price,
      pages: _pages,
      marketplaceCode: _marketplace,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.menu_book),
              label: Text('Paperback ورقي'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.tablet_android),
              label: Text('Kindle إلكتروني'),
            ),
          ],
          selected: {_isKindle},
          onSelectionChanged: (s) {
            setState(() {
              _isKindle = s.first;
              _price = _isKindle ? 4.99 : 12.99;
            });
          },
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'سعر البيع: ${royalty.symbol}${_price.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Slider(
                  min: _isKindle ? 0.99 : 3.99,
                  max: _isKindle ? 14.99 : 49.99,
                  value: _price.clamp(_isKindle ? 0.99 : 3.99, _isKindle ? 14.99 : 49.99),
                  onChanged: (v) => setState(() => _price = v),
                ),
                if (!_isKindle) ...[
                  Text('عدد الصفحات: $_pages'),
                  Slider(
                    min: 24,
                    max: 500,
                    divisions: 476,
                    value: _pages.toDouble(),
                    onChanged: (v) => setState(() => _pages = v.round()),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _inkType,
                    decoration: const InputDecoration(
                      labelText: 'نوع الطباعة',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'bw', child: Text('أبيض وأسود')),
                      DropdownMenuItem(
                          value: 'standard_color', child: Text('ملوّن قياسي')),
                      DropdownMenuItem(
                          value: 'premium_color', child: Text('ملوّن فاخر')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _inkType = v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('مقاس كبير (Large Trim مثل 8.5×11)'),
                    value: _largeTrim,
                    onChanged: (v) => setState(() => _largeTrim = v),
                  ),
                ] else ...[
                  Text('حجم ملف الكتاب: ${_fileSizeMb.toStringAsFixed(1)} MB'),
                  Slider(
                    min: 0.5,
                    max: 25.0,
                    value: _fileSizeMb,
                    onChanged: (v) => setState(() => _fileSizeMb = v),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          color: const Color(0xFF0F766E).withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'صافي الربح لكل نسخة: ${royalty.symbol}${royalty.royaltyPerSale.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F766E),
                      ),
                ),
                const SizedBox(height: 8),
                Text('نسبة العائد (Royalty): ${royalty.royaltyRate}%'),
                Text(
                    'تكلفة الطباعة/التوصيل: ${royalty.symbol}${royalty.printingOrDeliveryCost.toStringAsFixed(2)}'),
                Text('هامش الربح: ${royalty.marginPercent}%'),
                Text(
                    'الحد الأدنى لسعر القائمة: ${royalty.symbol}${royalty.minListPrice.toStringAsFixed(2)}'),
                if (royalty.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    royalty.note,
                    style: const TextStyle(color: Color(0xFFD97706)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تقدير المبيعات الشهرية من BSR (#$_bsr)',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Slider(
                  min: 500,
                  max: 250000,
                  value: _bsr.toDouble().clamp(500, 250000),
                  onChanged: (v) => setState(() => _bsr = v.round()),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('مبيعات شهرية: ~${bsrEst.monthlySales} نسخة'),
                    Text(
                      'ربح شهري: ~${bsrEst.symbol}${bsrEst.monthlyRoyalty.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'تقدير تقريبي يعتمد على منحنى BSR قياسي للسوق (${_marketplace.toUpperCase()}).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
