import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/features/learning/learning_page.dart';
import 'package:matematik/features/learning/learning_repository.dart';

class _DeviceLearningApi implements LearningApi {
  int submitted = 0;
  int completed = 0;

  @override
  Future<LearningSession> startOrResume(String levelId) async =>
      LearningSession(
        id: 'device-ui-session',
        levelId: levelId,
        answered: {},
        questions: [
          for (var index = 1; index <= 4; index++)
            {
              'id': 'q$index',
              'type': 'multipleChoice',
              'prompt': '$index. soru',
              'instruction': 'Cevabı seç.',
              'payload': {
                'options': [
                  {'id': 'a', 'text': 'Bir'},
                  {'id': 'b', 'text': 'İki'},
                ],
              },
            },
        ],
      );

  @override
  Future<Map<String, dynamic>> submit(
    String sessionId,
    String questionId,
    Map<String, Object> answer,
  ) async {
    expect(answer, {'optionId': 'a'});
    submitted++;
    return {
      'questionId': questionId,
      'correct': true,
      'explanation': 'Doğru çözüm.',
    };
  }

  @override
  Future<Map<String, dynamic>> complete(String sessionId) async {
    completed++;
    return {'correctCount': 4, 'stars': 3, 'earnedXp': 18};
  }

  @override
  Future<void> cancel(String sessionId) async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('four questions and result on physical device', (tester) async {
    final api = _DeviceLearningApi();
    await tester.pumpWidget(
      MaterialApp(
        home: LearningPage(
          levelId: 'g1_numbers_l01',
          title: 'Sayılar',
          repository: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var index = 1; index <= 4; index++) {
      expect(find.text('$index. soru'), findsOneWidget);
      await tester.tap(find.text('Bir'));
      await tester.pump();
      await tester.tap(find.text('Cevabı kontrol et'));
      await tester.pumpAndSettle();
      expect(find.text('Doğru çözüm.'), findsOneWidget);
      await tester.tap(find.text(index == 4 ? 'Sonuca geç' : 'Sonraki soru'));
      await tester.pumpAndSettle();
    }
    expect(api.submitted, 4);
    await tester.tap(find.text('Sonucu gör'));
    await tester.pumpAndSettle();
    expect(api.completed, 1);
    expect(find.text('4/4 doğru'), findsOneWidget);
    expect(find.text('3 yıldız'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
