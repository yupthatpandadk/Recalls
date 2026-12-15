import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class Api {
  final String baseUrl;
  Api(this.baseUrl);

  bool get configured => baseUrl.isNotEmpty;

  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    if (!configured) throw ApiException('Ingen server er sat op endnu.');
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: (query == null || query.isEmpty) ? null : query);
    final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    if (res.statusCode == 404) throw ApiException('404');
    if (res.statusCode != 200) throw ApiException('Serverfejl ${res.statusCode}. Prøv igen om lidt.');
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<List<Category>> categories() async {
    final j = await _get('/api/categories') as Map<String, dynamic>;
    return (j['categories'] as List).map((e) => Category.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Newest first. `before` pages backwards; `since` returns only recalls the server found after that time.
  Future<List<Recall>> recalls({
    Iterable<String> categories = const [],
    Iterable<String> regions = const [],
    String? before,
    int offset = 0,
    String? since,
    String? query,
    int limit = 30,
  }) async {
    final q = <String, String>{'limit': '$limit'};
    if (categories.isNotEmpty) q['category'] = categories.join(',');
    if (regions.isNotEmpty) q['region'] = regions.join(',');
    if (before != null) q['before'] = before;
    if (offset > 0) q['offset'] = '$offset';
    if (since != null) q['since'] = since;
    if (query != null && query.trim().isNotEmpty) q['q'] = query.trim();
    final j = await _get('/api/recalls', q) as Map<String, dynamic>;
    return (j['items'] as List).map((e) => Recall.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Raw items (keeps firstSeenAt, which the notification check needs).
  Future<List<Map<String, dynamic>>> newSince(String since, Iterable<String> categories, Iterable<String> regions, {String? query}) async {
    final q = <String, String>{'since': since, 'limit': '50'};
    if (categories.isNotEmpty) q['category'] = categories.join(',');
    if (regions.isNotEmpty) q['region'] = regions.join(',');
    if (query != null && query.isNotEmpty) q['q'] = query;
    final j = await _get('/api/recalls', q) as Map<String, dynamic>;
    return (j['items'] as List).cast<Map<String, dynamic>>();
  }

  /// Recalls with this barcode. Falls back to a text search if the server is an older version.
  Future<List<Recall>> barcode(String code) async {
    try {
      final j = await _get('/api/barcode/${Uri.encodeComponent(code)}') as Map<String, dynamic>;
      return (j['items'] as List).map((e) => Recall.fromJson(e as Map<String, dynamic>)).toList();
    } on ApiException catch (e) {
      if (e.message != '404') rethrow;
      final all = await recalls(query: code, limit: 20);
      return all.where((r) => r.barcodes.contains(code) || '${r.details} ${r.description}'.contains(code)).toList();
    }
  }

  Future<Recall> recall(String id) async {
    final j = await _get('/api/recalls/${Uri.encodeComponent(id)}') as Map<String, dynamic>;
    return Recall.fromJson(j);
  }
}
