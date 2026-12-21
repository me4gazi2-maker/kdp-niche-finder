import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/kdp_models.dart';
import 'kdp_engine.dart';

class KdpApiService {
  static const _timeout = Duration(seconds: 10);

  Future<NicheAnalysisResult> analyzeNiche({
    required String keyword,
    required String marketplace,
    required String department,
    required bool expandAz,
    required AppSettings settings,
  }) async {
    if (settings.useBackend && settings.backendUrl.trim().isNotEmpty) {
      try {
        return await _analyzeViaBackend(
          keyword: keyword,
          marketplace: marketplace,
          department: department,
          expandAz: expandAz,
          settings: settings,
        );
      } catch (_) {
        // Fallback seamlessly to direct free API calls from device.
      }
    }
    return _analyzeDirectly(
      keyword: keyword,
      marketplace: marketplace,
      department: department,
      expandAz: expandAz,
      settings: settings,
    );
  }

  Future<NicheAnalysisResult> _analyzeViaBackend({
    required String keyword,
    required String marketplace,
    required String department,
    required bool expandAz,
    required AppSettings settings,
  }) async {
    final base = settings.backendUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/api/v1/niches/analyze');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (settings.googleBooksKey.isNotEmpty) {
      headers['X-Google-Books-Key'] = settings.googleBooksKey;
    }
    if (settings.rapidApiKey.isNotEmpty) {
      headers['X-RapidAPI-Key'] = settings.rapidApiKey;
      headers['X-RapidAPI-Host'] = settings.rapidApiHost;
    }

    final resp = await http
        .post(
          uri,
          headers: headers,
          body: jsonEncode({
            'keyword': keyword,
            'marketplace': marketplace,
            'department': department,
            'expand_az': expandAz,
            'max_az_letters': expandAz ? 6 : 0,
            'include_public_domain': true,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (resp.statusCode != 200) {
      throw Exception('Backend error: ${resp.statusCode}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final rawSlots =
        ((data['backend_keywords'] as Map<String, dynamic>?)?['slots']
                as List<dynamic>?) ??
            [];
    final rawStatus = (data['provider_status'] as Map<String, dynamic>?) ?? {};
    return NicheAnalysisResult(
      keyword: (data['keyword'] ?? keyword).toString(),
      marketplace: (data['marketplace'] ?? marketplace).toString(),
      scoring: NicheScore.fromJson(data['scoring'] as Map<String, dynamic>),
      suggestions: ((data['suggestions'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toList(),
      competitors: ((data['competitors'] as List<dynamic>?) ?? [])
          .map((e) => BookItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      publicDomainBooks: ((data['public_domain_books'] as List<dynamic>?) ?? [])
          .map((e) => BookItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      backendSlots: rawSlots
          .map((e) => BackendSlot.fromJson(e as Map<String, dynamic>))
          .toList(),
      providerStatus: rawStatus.map((k, v) => MapEntry(k, v.toString())),
      usedBackend: true,
    );
  }

  Future<NicheAnalysisResult> _analyzeDirectly({
    required String keyword,
    required String marketplace,
    required String department,
    required bool expandAz,
    required AppSettings settings,
  }) async {
    final results = await Future.wait([
      _fetchAmazonAutocomplete(keyword, marketplace, department, expandAz),
      fetchOpenLibrary(keyword),
      fetchGoogleBooks(keyword, apiKey: settings.googleBooksKey),
      fetchGutendex(keyword),
    ]);

    final suggestions = results[0] as List<String>;
    final olBooks = results[1] as List<BookItem>;
    final gbBooks = results[2] as List<BookItem>;
    final pdBooks = results[3] as List<BookItem>;

    final competitors = <BookItem>[...olBooks, ...gbBooks];
    final scoring = KdpEngine.scoreNiche(
      keyword: keyword,
      suggestions: suggestions,
      competitors: competitors,
      publicDomainCount: pdBooks.length,
    );
    final slots = KdpEngine.packBackendKeywords(
      phrases: [keyword, ...suggestions],
      titleWords: keyword,
    );

    return NicheAnalysisResult(
      keyword: keyword.trim(),
      marketplace: marketplace,
      scoring: scoring,
      suggestions: suggestions,
      competitors: competitors,
      publicDomainBooks: pdBooks,
      backendSlots: slots,
      providerStatus: {
        'amazon_autocomplete': suggestions.isNotEmpty ? 'ok' : 'empty',
        'open_library': olBooks.isNotEmpty ? 'ok' : 'empty',
        'google_books': gbBooks.isNotEmpty ? 'ok' : 'empty_or_limit',
        'gutendex': pdBooks.isNotEmpty ? 'ok' : 'empty',
      },
      usedBackend: false,
    );
  }

  Future<List<String>> _fetchAmazonAutocomplete(
    String seed,
    String marketplace,
    String department,
    bool expandAz,
  ) async {
    final mp = MarketplaceInfo.byCode(marketplace);
    final seen = <String>{};
    final out = <String>[];

    Future<void> pull(String prefix) async {
      final uri = Uri.https('completion.amazon.com', '/api/2017/suggestions', {
        'mid': mp.mid,
        'alias': department,
        'prefix': prefix,
        'limit': '10',
        'plain-mid': '1',
        'suggestion-type': 'KEYWORD',
      });
      try {
        final resp = await http.get(uri).timeout(_timeout);
        if (resp.statusCode != 200) return;
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final items = (data['suggestions'] as List<dynamic>?) ?? [];
        for (final item in items) {
          if (item is Map<String, dynamic>) {
            final v = item['value']?.toString().trim() ?? '';
            if (v.isNotEmpty && seen.add(v.toLowerCase())) {
              out.add(v);
            }
          }
        }
      } catch (_) {}
    }

    await pull(seed.trim());
    if (expandAz) {
      for (final ch in ['a', 'b', 'c', 'd', 'e', 'f']) {
        await pull('${seed.trim()} $ch');
      }
    }
    return out;
  }

  Future<List<BookItem>> fetchOpenLibrary(String query) async {
    final uri = Uri.https('openlibrary.org', '/search.json', {
      'q': query,
      'limit': '10',
      'fields':
          'key,title,author_name,first_publish_year,number_of_pages_median,cover_i,ratings_average,ratings_count',
    });
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final docs = (data['docs'] as List<dynamic>?) ?? [];
      return docs.map((d) {
        final m = d as Map<String, dynamic>;
        final coverId = m['cover_i'];
        return BookItem(
          source: 'open_library',
          title: (m['title'] ?? 'Untitled').toString(),
          authors: ((m['author_name'] as List<dynamic>?) ?? [])
              .take(2)
              .map((e) => e.toString())
              .toList(),
          publishYear: (m['first_publish_year'] as num?)?.toInt(),
          pages: (m['number_of_pages_median'] as num?)?.toInt(),
          rating: (m['ratings_average'] as num?)?.toDouble(),
          reviewCount: (m['ratings_count'] as num?)?.toInt(),
          coverUrl: coverId != null
              ? 'https://covers.openlibrary.org/b/id/$coverId-M.jpg'
              : null,
          url: 'https://openlibrary.org${m['key'] ?? ''}',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<BookItem>> fetchGoogleBooks(String query,
      {String apiKey = ''}) async {
    final params = <String, String>{
      'q': query,
      'maxResults': '8',
      'printType': 'books',
    };
    if (apiKey.trim().isNotEmpty) {
      params['key'] = apiKey.trim();
    }
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', params);
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>?) ?? [];
      return items.map((e) {
        final m = e as Map<String, dynamic>;
        final info = (m['volumeInfo'] as Map<String, dynamic>?) ?? {};
        final sale = (m['saleInfo'] as Map<String, dynamic>?) ?? {};
        final listPrice = (sale['listPrice'] as Map<String, dynamic>?) ?? {};
        final pub = (info['publishedDate'] ?? '').toString();
        final year = pub.length >= 4 ? int.tryParse(pub.substring(0, 4)) : null;
        return BookItem(
          source: 'google_books',
          title: (info['title'] ?? 'Untitled').toString(),
          authors: ((info['authors'] as List<dynamic>?) ?? [])
              .take(2)
              .map((x) => x.toString())
              .toList(),
          publishYear: year,
          pages: (info['pageCount'] as num?)?.toInt(),
          price: (listPrice['amount'] as num?)?.toDouble(),
          rating: (info['averageRating'] as num?)?.toDouble(),
          reviewCount: (info['ratingsCount'] as num?)?.toInt(),
          url: info['infoLink']?.toString(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<BookItem>> fetchGutendex(String query) async {
    final uri = Uri.https('gutendex.com', '/books/', {'search': query});
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = (data['results'] as List<dynamic>?) ?? [];
      return results.take(8).map((e) {
        final m = e as Map<String, dynamic>;
        final authors = ((m['authors'] as List<dynamic>?) ?? [])
            .map((a) => (a as Map<String, dynamic>)['name']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
        return BookItem(
          source: 'gutendex',
          title: (m['title'] ?? 'Untitled').toString(),
          authors: authors.take(2).toList(),
          downloadCount: (m['download_count'] as num?)?.toInt(),
          publicDomain: true,
          url: 'https://www.gutenberg.org/ebooks/${m['id']}',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
