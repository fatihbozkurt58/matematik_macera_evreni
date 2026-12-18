import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matematik/features/learning/choice_question.dart';

void main() {
  const question = ChoiceQuestion(
    id: 'q1',
    prompt: '3 + 1 kaçtır?',
    options: [ChoiceOption('a', '3'), ChoiceOption('b', '4')],
  );

  testWidgets('First answer is submitted once and choices lock', (
    tester,
  ) async {
    final answers = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChoiceQuestionCard(
            question: question,
            onSubmit: (questionId, optionId) async =>
                answers.add('$questionId:$optionId'),
          ),
        ),
      ),
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(answers, ['q1:b']);
    expect(find.text('Yanıt gönderildi'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '3'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('Network failure allows retry without changing question', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChoiceQuestionCard(
            question: question,
            onSubmit: (_, _) async {
              calls++;
              if (calls == 1) throw StateError('network');
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(find.text('Yanıt gönderilemedi. Tekrar dene.'), findsOneWidget);
    await tester.tap(find.text('Cevabı kontrol et'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Yanıt gönderildi'), findsOneWidget);
  });
}
