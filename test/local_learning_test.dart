import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:matematik/features/learning/local_learning.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundled questions accept every canonical answer across all formats',
    () async {
      final bank = jsonDecode(
        await rootBundle.loadString('assets/learning/bank.json'),
      ) as Map;
      final questions = bank['questions'] as Map;
      expect(questions.length, 1319);
      expect((bank['questionIdsByLevel'] as Map).length, 109);
      for (final question in questions.values.cast<Map>()) {
        final answer = Map.of(question['answer'] as Map);
        if (question['type'] == 'fillBlank') {
          final values = answer.remove('acceptedValuesByBlank') as Map;
          answer['valuesByBlank'] = values.map(
            (key, options) => MapEntry(key, (options as List).first),
          );
        }
        expect(
          evaluateLocalAnswer(question, answer),
          isTrue,
          reason: question['id'] as String,
        );
        expect(
          evaluateLocalAnswer(question, const {}),
          isFalse,
          reason: question['id'] as String,
        );
      }
    },
  );
  test(
    'every grade opens the bundled catalog and locks later levels',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final learning = LocalLearning();
      for (var grade = 1; grade <= 5; grade++) {
        await learning.saveProfile('Martı', grade);
        final overview = await learning.overview();
        expect(overview.totalLevels, greaterThan(10));
        expect(overview.availableLevelIds, {overview.nextLevelId});
        final session = await learning.startOrResume(overview.nextLevelId!);
        expect(session.questions.length, 4);
        expect(
          session.questions.map((question) => question['type']).toSet().length,
          greaterThanOrEqualTo(3),
        );
        expect(
          session.questions.every(
            (question) => !question.containsKey('answer'),
          ),
          isTrue,
        );
      }
    },
  );
  test(
    'all grades unlock lessons inside each island before the next island',
    () async {
      final bank = jsonDecode(
        await rootBundle.loadString('assets/learning/bank.json'),
      ) as Map;
      for (var grade = 1; grade <= 5; grade++) {
        FlutterSecureStorage.setMockInitialValues({});
        final learning = LocalLearning();
        await learning.saveProfile('Martı', grade);
        final levels = (bank['levelOrderByGrade']['$grade'] as List)
            .cast<String>();
        final islandIds = levels
            .map((id) => id.replaceFirst(RegExp(r'_l\d+$'), ''))
            .toSet();
        final expected = [
          for (final island in islandIds)
            ...(levels.where((id) => id.startsWith('${island}_l')).toList()
              ..sort()),
        ];
        expect(levels, expected, reason: 'Grade $grade catalog order');
        for (var index = 0; index < levels.length; index++) {
          final overview = await learning.overview();
          expect(overview.nextLevelId, levels[index]);
          expect(overview.availableLevelIds, levels.take(index + 1).toSet());
          if (index + 1 < levels.length) {
            await expectLater(
              learning.startOrResume(levels[index + 1]),
              throwsStateError,
            );
          }
          learning.best[levels[index]] = 2;
        }
        expect((await learning.overview()).nextLevelId, isNull);
      }
    },
  );

  test(
    'old out-of-order progress is preserved but cannot bypass prerequisites',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final learning = LocalLearning();
      await learning.saveProfile('Martı', 1);
      learning.best.addAll({
        'g1_numbers_l01': 3,
        'g1_numbers_l02': 2,
        'g1_numbers_l03': 3,
        'g1_quantities_l01': 3,
      });
      final before = await learning.overview();
      expect(before.availableLevelIds, {
        'g1_numbers_l01',
        'g1_numbers_l02',
        'g1_numbers_l03',
        'g1_numbers_l04',
      });
      await expectLater(
        learning.startOrResume('g1_quantities_l01'),
        throwsStateError,
      );
      await learning.saveProfile('Martı', 1);
      final restored = LocalLearning();
      await restored.restore();
      expect(restored.best, learning.best);
      restored.best['g1_numbers_l04'] = 2;
      final after = await restored.overview();
      expect(
        after.availableLevelIds,
        containsAll({'g1_quantities_l01', 'g1_quantities_l02'}),
      );
      expect(after.bestStars['g1_quantities_l01'], 3);
      expect(after.nextLevelId, 'g1_quantities_l02');
    },
  );
}
