import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Future<String> emulatorActionCode(String email, String requestType) async {
  final codes = await emulatorActionCodes();
  return codes.singleWhere(
        (entry) =>
            entry['email'] == email && entry['requestType'] == requestType,
      )['oobCode']
      as String;
}

Future<List<Map<String, dynamic>>> emulatorActionCodes() async {
  const host = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.http(
      '$host:9099',
      '/emulator/v1/projects/demo-matematik-evreni/oobCodes',
    );
    final response = await (await client.getUrl(uri)).close();
    expect(response.statusCode, HttpStatus.ok);
    final data = jsonDecode(
      await response.transform(utf8.decoder).join(),
    ) as Map<String, dynamic>;
    return (data['oobCodes'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
  } finally {
    client.close(force: true);
  }
}
