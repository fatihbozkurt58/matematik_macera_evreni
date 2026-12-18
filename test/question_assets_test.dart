import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('All 100 generated diagram files load as Flutter SVG assets', (
    tester,
  ) async {
    final files = Directory('assets/questions/2026.10.2')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.svg'))
        .toList();
    expect(files.length, 100);
    for (final file in files) {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SvgPicture.asset(file.path))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: file.path);
    }
  });
}
