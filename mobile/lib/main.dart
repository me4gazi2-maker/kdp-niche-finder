import 'package:material_ui/material_ui.dart';

import 'models/kdp_models.dart';
import 'screens/competitors_screen.dart';
import 'screens/keywords_screen.dart';
import 'screens/niche_finder_screen.dart';
import 'screens/royalty_screen.dart';
import 'screens/saved_settings_screen.dart';
import 'services/kdp_api_service.dart';
import 'services/storage_service.dart';

void main() {
  runApp(const KdpNicheFinderApp());
}

class KdpNicheFinderApp extends StatelessWidget {
  const KdpNicheFinderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KDP Niche Finder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF14B8A6),
          brightness: Brightness.dark,
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: KdpHomeShell(),
      ),
    );
  }
}

class KdpHomeShell extends StatefulWidget {
  const KdpHomeShell({super.key});

  @override
  State<KdpHomeShell> createState() => _KdpHomeShellState();
}

class _KdpHomeShellState extends State<KdpHomeShell> {
  final _api = KdpApiService();
  final _storage = StorageService();

  int _tabIndex = 0;
  bool _loading = false;
  String? _error;
  AppSettings _settings = const AppSettings();
  NicheAnalysisResult? _result;
  List<SavedNiche> _saved = [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final settings = await _storage.loadSettings();
    final saved = await _storage.loadSavedNiches();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _saved = saved;
    });
  }

  Future<void> _analyze(
    String keyword,
    String marketplace,
    String department,
    bool expandAz,
  ) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.analyzeNiche(
        keyword: keyword,
        marketplace: marketplace,
        department: department,
        expandAz: expandAz,
        settings: _settings,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'حدث خطأ أثناء جلب البيانات: $e';
        _loading = false;
      });
    }
  }

  Future<void> _saveNiche(NicheAnalysisResult res) async {
    final exists = _saved.any(
      (n) =>
          n.keyword.toLowerCase() == res.keyword.toLowerCase() &&
          n.marketplace == res.marketplace,
    );
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('هذا النيتش محفوظ بالفعل')),
      );
      return;
    }
    final item = SavedNiche(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      keyword: res.keyword,
      marketplace: res.marketplace,
      score: res.scoring.overallScore,
      grade: res.scoring.grade,
      notes: '',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final updated = [item, ..._saved];
    setState(() => _saved = updated);
    await _storage.saveNiches(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ النيتش في المفضلة')),
    );
  }

  Future<void> _deleteSaved(String id) async {
    final updated = _saved.where((n) => n.id != id).toList();
    setState(() => _saved = updated);
    await _storage.saveNiches(updated);
  }

  Future<void> _saveSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _storage.saveSettings(updated);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      NicheFinderScreen(
        defaultMarketplace: _settings.defaultMarketplace,
        loading: _loading,
        result: _result,
        errorMessage: _error,
        onAnalyze: _analyze,
        onSave: _saveNiche,
      ),
      CompetitorsScreen(result: _result),
      RoyaltyScreen(defaultMarketplace: _settings.defaultMarketplace),
      KeywordsScreen(result: _result),
      SavedSettingsScreen(
        savedNiches: _saved,
        settings: _settings,
        onDeleteSaved: _deleteSaved,
        onSaveSettings: _saveSettings,
        onOpenSaved: (n) {
          setState(() => _tabIndex = 0);
          _analyze(n.keyword, n.marketplace, 'digital-text', true);
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('KDP Niche Finder'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: IndexedStack(index: _tabIndex, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'البحث',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'المنافسون',
          ),
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'الأرباح',
          ),
          NavigationDestination(
            icon: Icon(Icons.tag_outlined),
            selectedIcon: Icon(Icons.tag),
            label: 'الكلمات',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}
