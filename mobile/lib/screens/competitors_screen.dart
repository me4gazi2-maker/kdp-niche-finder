import 'package:material_ui/material_ui.dart';

import '../models/kdp_models.dart';

class CompetitorsScreen extends StatefulWidget {
  final NicheAnalysisResult? result;

  const CompetitorsScreen({super.key, required this.result});

  @override
  State<CompetitorsScreen> createState() => _CompetitorsScreenState();
}

class _CompetitorsScreenState extends State<CompetitorsScreen> {
  bool _showPublicDomain = false;

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    if (result == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'ابحث عن نيتش في تبويب "البحث" أولاً لعرض المنافسين وكتب الملكية العامة (Public Domain).',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final books =
        _showPublicDomain ? result.publicDomainBooks : result.competitors;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.menu_book),
                label: Text('المنافسون (${result.competitors.length})'),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.public),
                label: Text('ملكية عامة (${result.publicDomainBooks.length})'),
              ),
            ],
            selected: {_showPublicDomain},
            onSelectionChanged: (s) =>
                setState(() => _showPublicDomain = s.first),
          ),
        ),
        Expanded(
          child: books.isEmpty
              ? const Center(
                  child: Text('لا توجد نتائج من هذا المصدر حالياً.'),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: books.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final b = books[index];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF0F766E)
                              .withValues(alpha: 0.14),
                          child: Icon(
                            b.publicDomain ? Icons.history_edu : Icons.book,
                            color: const Color(0xFF0F766E),
                          ),
                        ),
                        title: Text(
                          b.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (b.authors.isNotEmpty)
                                Text(b.authors.join(', ')),
                              if (b.publishYear != null)
                                Text('• ${b.publishYear}'),
                              if (b.pages != null)
                                Text('• ${b.pages} صفحة'),
                              if (b.reviewCount != null)
                                Text('• ${b.reviewCount} تقييم'),
                              if (b.downloadCount != null)
                                Text('• ${b.downloadCount} تحميل'),
                              if (b.price != null)
                                Text('• \$${b.price!.toStringAsFixed(2)}'),
                              Text(
                                '(${b.source})',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
