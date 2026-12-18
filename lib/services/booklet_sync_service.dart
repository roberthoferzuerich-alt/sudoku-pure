import 'dart:convert';
import 'package:http/http.dart' as http;

class BookletSyncService {
  static Uri _apiUri(String baseUrl, [Map<String, String>? query]) {
    final cleaned = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final base = Uri.parse(
      cleaned.isEmpty ? 'https://rhz.internet-box.ch:8085' : cleaned,
    );
    return base.replace(
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}/api/booklets.php',
      queryParameters: query,
    );
  }

  static Future<List<Map<String, dynamic>>?> fetchBooklets(
    String baseUrl,
  ) async {
    try {
      final res = await http
          .get(_apiUri(baseUrl))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['ok'] != true || data['booklets'] is! List) return null;
      return (data['booklets'] as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> saveBooklet(
    String baseUrl,
    Map<String, dynamic> draft,
  ) async {
    try {
      final res = await http
          .post(
            _apiUri(baseUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(draft),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['ok'] != true || data['booklet'] is! Map) return null;
      return Map<String, dynamic>.from(data['booklet'] as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteBooklet(String baseUrl, String id) async {
    try {
      final res = await http
          .delete(_apiUri(baseUrl, {'id': id}))
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
