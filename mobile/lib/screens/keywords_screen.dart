import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/kdp_models.dart';
import '../services/kdp_engine.dart';

class KeywordsScreen extends StatefulWidget {
  final NicheAnalysisResult? result;

  const KeywordsScreen({super.key, required this.result});

  @override
  State<KeywordsScreen> createState() => _KeywordsScreenState();
}

class _KeywordsScreenState extends State<KeywordsScreen> {
  final _titleController = TextEditingController();
  final _phrasesController = TextEditingController();
  List<BackendSlot> _slots = const [];

  @override
  void initState() {
    super.initState();
    _loadFromResult();
  }

  @override
  void didUpdateWidget(covariant KeywordsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.result != oldWidget.result && widget.result != null) {
      _loadFromResult();
    }
  }

  void _loadFromResult() {
    final res = widget.result;
    if (res == null) {
      _slots = KdpEngine.packBackendKeywords(phrases: const []);
      return;
    }
    _titleController.text = res.keyword;
    _phrasesController.text = res.suggestions.join('\n');
    _slots = res.backendSlots;
  }

  void _generate() {
    final phrases = _phrasesController.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    setState(() {
      _slots = KdpEngine.packBackendKeywords(
        phrases: phrases.isEmpty ? [_titleController.text] : phrases,
        titleWords: _titleController.text,
      );
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _phrasesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                  'مولّد خانات KDP الخلفية (7 × 50 Bytes)',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'عنوان الكتاب (لاستبعاد التكرار تلقائياً)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phrasesController,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'عبارات الكلمات المفتاحية (كل عبارة في سطر)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _generate,
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('توليد وتقسيم الكلمات'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ..._slots.map((slot) {
          return Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: ListTile(
              title: Text(
                'الخانة ${slot.slot} (${slot.bytes}/${slot.maxBytes} بايت)',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  slot.text.isEmpty ? 'فارغة' : slot.text,
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'نسخ الخانة',
                onPressed: slot.text.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: slot.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تم نسخ الخانة ${slot.slot}')),
                        );
                      },
              ),
            ),
          );
        }),
      ],
    );
  }
}
