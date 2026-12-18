import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/app/adventure_home.dart';
import 'package:matematik/app/student_profile.dart';
import 'package:matematik/features/learning/local_learning.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(preferencesKeyPrefix: 'island-regression-test'),
    iOptions: IOSOptions(accountName: 'island-regression-test'),
  );

  testWidgets('real catalog progression and secure persistence on device', (
    tester,
  ) async {
    final bank = jsonDecode(
      await rootBundle.loadString('assets/learning/bank.json'),
    ) as Map;
    late LocalLearning learning;
    await tester.runAsync(() async {
      await storage.delete(key: 'student.local.profile.v1');
      learning = LocalLearning(storage);
      for (var grade = 1; grade <= 5; grade++) {
        await learning.saveProfile('Martı', grade);
        final levels = (bank['levelOrderByGrade']['$grade'] as List)
            .cast<String>();
        for (var index = 0; index < levels.length; index++) {
          final before = await learning.overview();
          expect(before.nextLevelId, levels[index]);
          expect(before.availableLevelIds, levels.take(index + 1).toSet());
          if (index + 1 < levels.length) {
            await expectLater(
              learning.startOrResume(levels[index + 1]),
              throwsStateError,
            );
          }
          final session = await learning.startOrResume(levels[index]);
          for (final question in session.questions) {
            final source = bank['questions'][question['id']] as Map;
            final answer = Map<String, Object>.from(source['answer'] as Map);
            if (question['type'] == 'fillBlank') {
              final values = answer.remove('acceptedValuesByBlank') as Map;
              answer['valuesByBlank'] = values.map(
                (key, options) => MapEntry(key, (options as List).first),
              );
            }
            final result = await learning.submit(
              session.id,
              question['id'] as String,
              answer,
            );
            expect(result['correct'], isTrue);
          }
          expect((await learning.complete(session.id))['stars'], 3);
          learning = LocalLearning(storage);
          await learning.restore();
          expect(learning.best[levels[index]], 3);
        }
        expect((await learning.overview()).nextLevelId, isNull);
      }
      await learning.saveProfile('Martı', 1);
      // Reproduce a returning player's first three completed lessons.
      learning.best.clear();
      learning.best.addAll({
        'g1_numbers_l01': 3,
        'g1_numbers_l02': 3,
        'g1_numbers_l03': 3,
      });
    });

    Widget home() => MaterialApp(
      home: AdventureHome(
        key: UniqueKey(),
        profile: const StudentProfile(
          uid: 'regression',
          nickname: 'Martı',
          grade: 1,
          registrationStatus: 'active',
          consentComplianceState: 'unverified',
        ),
        onUpdateNickname: (_) async {},
        onChangeGrade: (_, _, _) async {},
        reauthMethods: const {},
        onLinkGoogle: (_) async {},
        onLinkPassword: (_) async {},
        onDeleteAccount: (_, _) async {},
        onLogout: () async {},
        loadOverview: learning.overview,
        learningApi: learning,
      ),
    );
    await tester.pumpWidget(home());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adayı keşfet'));
    await tester.pumpAndSettle();
    expect(find.text('Önceki bölümü tamamla'), findsNothing);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Bölüme gir'))
          .onPressed,
      isNotNull,
    );
    Navigator.of(tester.element(find.text('Haritaya dön'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liste görünümü'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ölçme Köyü'));
    await tester.pumpAndSettle();
    final locked = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Önceki bölümü tamamla'),
    );
    expect(locked, hasLength(5));
    expect(locked.every((button) => button.onPressed == null), isTrue);
    await tester.runAsync(
      () => storage.delete(key: 'student.local.profile.v1'),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
