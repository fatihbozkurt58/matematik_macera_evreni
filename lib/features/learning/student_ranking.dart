import 'dart:convert';
import 'dart:io';
import 'dart:math';

class StudentRanking {
  StudentRanking(this.token);
  final String token;
  static const endpoint = String.fromEnvironment('STUDENT_RANKING_URL');
  static bool get configured => endpoint.isNotEmpty;

  static String newToken() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<Map<String, dynamic>> request(
    String action, [
    Map<String, Object> fields = const {},
  ]) async {
    final url = Uri.parse(endpoint);
    if (url.scheme != 'https' &&
        !(url.scheme == 'http' && url.host == '127.0.0.1')) {
      throw StateError('Geçersiz sıralama adresi');
    }
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await http
          .postUrl(url)
          .timeout(const Duration(seconds: 5));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.headers.set('X-Student-Token', token);
      request.write(jsonEncode({'action': action, ...fields}));
      final reply = await request.close().timeout(const Duration(seconds: 5));
      if (reply.statusCode != 200) {
        throw StateError('Sıralama isteği başarısız');
      }
      final body = await reply
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 5));
      return jsonDecode(body) as Map<String, dynamic>;
    } finally {
      http.close(force: true);
    }
  }
}
