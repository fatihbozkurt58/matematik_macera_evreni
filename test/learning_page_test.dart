import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart';
import 'package:matematik/features/learning/learning_page.dart';
import 'package:matematik/features/learning/learning_repository.dart';

class FakeLearningApi implements LearningApi {
  FakeLearningApi(this.questions);
  final List<Map<String, dynamic>> questions;
  final answers = <Map<String, Object>>[];
  int completions = 0;
  int cancellations = 0;
  String? activeSessionId;

  @override
  Future<void> cancel(String sessionId) async {
    cancellations++;
    if (sessionId == activeSessionId) activeSessionId = null;
  }

  @override
  Future<LearningSession> startOrResume(String levelId) async {
    if (activeSessionId case final String activeId) {
      throw ActiveLearningSession(activeId);
    }
    return LearningSession(
      id: 'test-session',
      levelId: levelId,
      questions: questions,
      answered: {},
    );
  }

  @override
  Future<Map<String, dynamic>> submit(
    String sessionId,
    String questionId,
    Map<String, Object> answer,
  ) async {
    answers.add(answer);
    return {
      'questionId': questionId,
      'correct': true,
      'explanation': 'Doğru çözüm.',
    };
  }

  @override
  Future<Map<String, dynamic>> complete(String sessionId) async {
    completions++;
    return {'correctCount': questions.length, 'stars': 3};
  }
}

Map<String, dynamic> question(String type, Map<String, dynamic> payload) => {
  'id': 'q_$type',
  'type': type,
  'prompt': 'Örnek soru',
  'instruction': 'Cevabı seç.',
  'payload': payload,
};

void main() {
  final fixtures = <String, Map<String, dynamic>>{
    'multipleChoice': {
      'options': [
        {'id': 'a', 'text': 'Bir'},
        {'id': 'b', 'text': 'İki'},
      ],
    },
    'visualChoice': {
      'options': [
        {'id': 'a', 'text': 'Bir'},
        {'id': 'b', 'text': 'İki'},
      ],
    },
    'trueFalse': {'statement': 'Bir eşittir birdir.'},
    'ordering': {
      'items': [
        {'id': 'a', 'text': 'Bir'},
        {'id': 'b', 'text': 'İki'},
      ],
    },
    'matching': {
      'left': [
        {'id': 'a', 'text': 'Bir'},
      ],
      'right': [
        {'id': 'b', 'text': '1'},
      ],
    },
    'numericInput': {'unit': null, 'min': 0, 'max': 10},
    'fillBlank': {'blankId': 'b1', 'template': '1, __, 3'},
    'dragDrop': {
      'draggables': [
        {'id': 'a', 'text': 'Bir'},
      ],
      'targets': [
        {'id': 'b', 'text': '1'},
      ],
    },
    'multiSelect': {
      'options': [
        {'id': 'a', 'text': 'Bir'},
        {'id': 'b', 'text': 'İki'},
      ],
      'minSelections': 1,
      'maxSelections': 2,
    },
    'hotspot': {
      'regions': [
        {'id': 'r1', 'label': 'Bir'},
      ],
    },
  };

  for (final entry in fixtures.entries) {
    testWidgets('${entry.key} renders on a compact phone', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeLearningApi([question(entry.key, entry.value)]);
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
      expect(find.text('Örnek soru'), findsOneWidget);
      if (entry.key == 'fillBlank') {
        expect(find.text('1, __, 3'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Question submits, locks and completes only after server response',
    (tester) async {
      final api = FakeLearningApi([
        question('multipleChoice', fixtures['multipleChoice']!),
      ]);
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
      await tester.tap(find.text('Bir'));
      await tester.pump();
      await tester.tap(find.text('Cevabı kontrol et'));
      await tester.pumpAndSettle();
      expect(api.answers, [
        {'optionId': 'a'},
      ]);
      expect(find.text('Doğru çözüm.'), findsOneWidget);
      await tester.tap(find.text('Sonuca geç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sonucu gör'));
      await tester.pumpAndSettle();
      expect(api.completions, 1);
      expect(find.text('1/1 doğru'), findsOneWidget);
    },
  );

  testWidgets('Opening another section asks before ending the active attempt', (
    tester,
  ) async {
    final api = FakeLearningApi([
      question('multipleChoice', fixtures['multipleChoice']!),
    ])..activeSessionId = 'unfinished-session';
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
    expect(find.text('İşlem tamamlanamadı. Tekrar dene.'), findsNothing);
    await tester.tap(find.text('Bu bölümü aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(api.activeSessionId, 'unfinished-session');
    expect(api.cancellations, 0);

    await tester.tap(find.text('Bu bölümü aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bırak ve bu bölümü aç'));
    await tester.pumpAndSettle();
    expect(api.cancellations, 1);
    expect(api.activeSessionId, isNull);
    expect(find.text('Örnek soru'), findsOneWidget);
  });

  Future<FakeLearningApi> openQuestion(
    WidgetTester tester,
    Map<String, dynamic> current,
  ) async {
    final api = FakeLearningApi([current]);
    await tester.pumpWidget(
      MaterialApp(
        home: LearningPage(
          levelId: 'g1_numbers_l04',
          title: 'TYMM',
          repository: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('Matching submits a pair selected by two taps', (tester) async {
    final api = await openQuestion(
      tester,
      question('matching', fixtures['matching']!),
    );
    await tester.tap(find.text('Bir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(api.answers, [
      {
        'pairs': [
          {'leftId': 'a', 'rightId': 'b'},
        ],
      },
    ]);
  });

  testWidgets('Long-press drag places a card into the selected target', (
    tester,
  ) async {
    final api = await openQuestion(
      tester,
      question('dragDrop', fixtures['dragDrop']!),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Bir')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveTo(tester.getCenter(find.text('1')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(api.answers, [
      {
        'placements': [
          {'itemId': 'a', 'targetId': 'b'},
        ],
      },
    ]);
  });

  testWidgets('A picture hotspot sends the selected region', (tester) async {
    final api = await openQuestion(tester, {
      ...question('hotspot', {
        'regions': [
          {
            'id': 'r1',
            'label': 'İki',
            'coordinates': [0.03, 0.18, 0.22, 0.64],
          },
          {
            'id': 'r2',
            'label': 'Üç',
            'coordinates': [0.275, 0.18, 0.22, 0.64],
          },
        ],
      }),
      'assetId': 'asset_g1_numbers_l02_q003',
    });
    // The question view is centered at a maximum of 650 logical pixels.
    final picture = find.byType(AspectRatio).last;
    final rect = tester.getRect(picture);
    await tester.tapAt(Offset(rect.left + rect.width * .38, rect.center.dy));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cevabı kontrol et'), 150);
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(api.answers, [
      {
        'regionIds': ['r2'],
      },
    ]);
  });

  testWidgets('Leaving a session cancels after confirmation', (tester) async {
    final api = FakeLearningApi([
      question('multipleChoice', fixtures['multipleChoice']!),
    ]);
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
    await tester.tap(find.text('Bırak').first);
    await tester.pumpAndSettle();
    expect(find.text('Bölümü bırak?'), findsOneWidget);
    await tester.tap(find.text('Bırak').last);
    await tester.pumpAndSettle();
    expect(api.cancellations, 1);
  });
}
