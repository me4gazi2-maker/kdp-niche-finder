import 'package:material_ui/material_ui.dart';

import '../models/kdp_models.dart';

class NicheFinderScreen extends StatefulWidget {
  final String defaultMarketplace;
  final bool loading;
  final NicheAnalysisResult? result;
  final String? errorMessage;
  final Future<void> Function(
    String keyword,
    String marketplace,
    String department,
    bool expandAz,
  ) onAnalyze;
  final Future<void> Function(NicheAnalysisResult result) onSave;

  const NicheFinderScreen({
    super.key,
    required this.defaultMarketplace,
    required this.loading,
    required this.result,
    required this.errorMessage,
    required this.onAnalyze,
    required this.onSave,
  });

  @override
  State<NicheFinderScreen> createState() => _NicheFinderScreenState();
}

class _NicheFinderScreenState extends State<NicheFinderScreen> {
  final _controller = TextEditingController(text: 'bold easy coloring book');
  late String _marketplace;
  String _department = 'digital-text';
  bool _expandAz = true;

  @override
  void initState() {
    super.initState();
    _marketplace = widget.defaultMarketplace;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _scoreColor(double score) {
    if (score >= 80) return const Color(0xFF0F766E);
    if (score >= 65) return const Color(0xFF0284C7);
    if (score >= 50) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

  String _breakdownLabel(String key) {
    switch (key) {
      case 'demand':
        return 'الطلب (Suggestions)';
      case 'competition':
        return 'المنافسة';
      case 'specificity':
        return 'التخصص (Long-Tail)';
      case 'pricing':
        return 'الربحية والتسعير';
      case 'opportunity':
        return 'فجوة السوق';
      default:
        return key;
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ابحث عن نيتش KDP مربح',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'الكلمة المفتاحية (بالإنجليزية أو العربية)',
                    hintText: 'مثال: cozy coloring book adults',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (v) {
                    if (v.trim().length >= 2) {
                      widget.onAnalyze(v.trim(), _marketplace, _department, _expandAz);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _marketplace,
                        decoration: const InputDecoration(
                          labelText: 'السوق',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: MarketplaceInfo.all
                            .map((m) => DropdownMenuItem(
                                  value: m.code,
                                  child: Text(m.code.toUpperCase()),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _marketplace = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: _department,
                        decoration: const InputDecoration(
                          labelText: 'القسم',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'digital-text', child: Text('Kindle eBooks')),
                          DropdownMenuItem(
                              value: 'stripbooks', child: Text('Books / Paperback')),
                          DropdownMenuItem(value: 'aps', child: Text('All Amazon')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _department = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('توسعة البحث التلقائي (a-f)'),
                  subtitle: const Text('يجلب كلمات طويلة الذيل أكثر من أمازون'),
                  value: _expandAz,
                  onChanged: (v) => setState(() => _expandAz = v),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: widget.loading
                      ? null
                      : () {
                          final q = _controller.text.trim();
                          if (q.length >= 2) {
                            widget.onAnalyze(q, _marketplace, _department, _expandAz);
                          }
                        },
                  icon: widget.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_graph),
                  label: Text(widget.loading ? 'جاري التحليل...' : 'تحليل النيتش مجاناً'),
                ),
                if (widget.errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.errorMessage!,
                    style: const TextStyle(color: Color(0xFFDC2626)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (result == null)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.explore_outlined, size: 44, color: Color(0xFF0F766E)),
                  SizedBox(height: 10),
                  Text(
                    'أدخل كلمة مفتاحية واضغط "تحليل النيتش مجاناً" لاستخراج اقتراحات أمازون، تقييم النيتش من 100، المنافسين، وكلمات KDP الخلفية.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else ...[
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _scoreColor(result.scoring.overallScore)
                              .withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          result.scoring.overallScore.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: _scoreColor(result.scoring.overallScore),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              result.keyword,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'التقييم: ${result.scoring.grade} • ${result.usedBackend ? "عبر Backend API" : "اتصال مباشر مجاني"}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: _scoreColor(result.scoring.overallScore),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'حفظ في المفضلة',
                        onPressed: () => widget.onSave(result),
                        icon: const Icon(Icons.bookmark_add_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(result.scoring.recommendation),
                  const Divider(height: 24),
                  ...result.scoring.breakdown.entries.map((e) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_breakdownLabel(e.key)),
                              Text('${e.value.toStringAsFixed(0)}%'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: (e.value / 100.0).clamp(0.0, 1.0),
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ],
                      ),
                    );
                  }),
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
                    'اقتراحات أمازون طويلة الذيل (${result.suggestions.length})',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (result.suggestions.isEmpty)
                    const Text('لم تصل اقتراحات لهذه الكلمة الآن.')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: result.suggestions.map((kw) {
                        return ActionChip(
                          label: Text(kw),
                          onPressed: () {
                            _controller.text = kw;
                            widget.onAnalyze(kw, _marketplace, _department, _expandAz);
                          },
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
