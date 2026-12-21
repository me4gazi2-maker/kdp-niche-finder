import 'package:material_ui/material_ui.dart';

import '../models/kdp_models.dart';

class SavedSettingsScreen extends StatefulWidget {
  final List<SavedNiche> savedNiches;
  final AppSettings settings;
  final ValueChanged<String> onDeleteSaved;
  final ValueChanged<AppSettings> onSaveSettings;
  final ValueChanged<SavedNiche> onOpenSaved;

  const SavedSettingsScreen({
    super.key,
    required this.savedNiches,
    required this.settings,
    required this.onDeleteSaved,
    required this.onSaveSettings,
    required this.onOpenSaved,
  });

  @override
  State<SavedSettingsScreen> createState() => _SavedSettingsScreenState();
}

class _SavedSettingsScreenState extends State<SavedSettingsScreen> {
  late bool _useBackend;
  late TextEditingController _backendUrl;
  late TextEditingController _googleKey;
  late TextEditingController _rapidKey;
  late TextEditingController _keepaKey;

  @override
  void initState() {
    super.initState();
    _useBackend = widget.settings.useBackend;
    _backendUrl = TextEditingController(text: widget.settings.backendUrl);
    _googleKey = TextEditingController(text: widget.settings.googleBooksKey);
    _rapidKey = TextEditingController(text: widget.settings.rapidApiKey);
    _keepaKey = TextEditingController(text: widget.settings.keepaKey);
  }

  @override
  void dispose() {
    _backendUrl.dispose();
    _googleKey.dispose();
    _rapidKey.dispose();
    _keepaKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'النيتشات المحفوظة (${widget.savedNiches.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        if (widget.savedNiches.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('لا توجد نيتشات محفوظة بعد.'),
            ),
          )
        else
          ...widget.savedNiches.map((n) => Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: ListTile(
                  onTap: () => widget.onOpenSaved(n),
                  leading: CircleAvatar(
                    child: Text(n.score.toStringAsFixed(0)),
                  ),
                  title: Text(n.keyword),
                  subtitle: Text('${n.marketplace.toUpperCase()} • ${n.grade}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => widget.onDeleteSaved(n.id),
                  ),
                ),
              )),
        const SizedBox(height: 18),
        Text(
          'إعدادات الـ API والربط (BYOK — اختياري)',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('استخدام خادم FastAPI Backend'),
                  subtitle:
                      const Text('يفيد بالكاش وRapidAPI وتجنب قيود الاتصال'),
                  value: _useBackend,
                  onChanged: (v) => setState(() => _useBackend = v),
                ),
                TextField(
                  controller: _backendUrl,
                  decoration: const InputDecoration(
                    labelText: 'رابط الـ Backend',
                    hintText: 'http://10.0.2.2:8000',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _googleKey,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Google Books API Key (مجاني اختياري)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _rapidKey,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'RapidAPI Key (اختياري لبيانات أمازون الحية)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _keepaKey,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Keepa API Key (اختياري لتاريخ BSR)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    widget.onSaveSettings(widget.settings.copyWith(
                      useBackend: _useBackend,
                      backendUrl: _backendUrl.text,
                      googleBooksKey: _googleKey.text,
                      rapidApiKey: _rapidKey.text,
                      keepaKey: _keepaKey.text,
                    ));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم حفظ الإعدادات محلياً')),
                    );
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ الإعدادات'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
