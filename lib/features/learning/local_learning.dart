import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'learning_repository.dart';
import 'student_ranking.dart';

class LocalLearning implements LearningApi {
  LocalLearning([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _key = 'student.local.profile.v1';
  late final Future<Map<String, dynamic>> _bank = rootBundle
      .loadString('assets/learning/bank.json')
      .then((json) => jsonDecode(json) as Map<String, dynamic>);
  static const names = ['Ada', 'Deniz', 'Bulut', 'Yıldız', 'Martı', 'Çınar'];
  String? nickname;
  int? grade;
  final best = <String, int>{};
  final attempts = <String, int>{};
  LearningSession? _session;
  final _answers = <String, bool>{};
  Map<String, dynamic>? _lastResult;
  StudentRanking? ranking;
  String? _roundId;
  final _rankedAnswers = <String, Map<String, Object>>{};

  Future<void> joinRanking() async {
    final next = StudentRanking(StudentRanking.newToken());
    await next.request('position', {'grade': grade!});
    await _write(nickname!, grade!, best, attempts, next.token);
    ranking = next;
    _session = null;
    _roundId = null;
  }

  Future<void> leaveRanking() async {
    final current = ranking;
    if (current == null) return;
    await current.request('erase');
    await _write(nickname!, grade!, best, attempts, null);
    ranking = null;
    _roundId = null;
  }

  Future<Map<String, dynamic>> rankingPosition() =>
      ranking!.request('position', {'grade': grade!});

  Future<void> restore() async {
    final data = await _storage.read(key: _key);
    if (data == null) return;
    final profile = jsonDecode(data) as Map<String, dynamic>;
    final token = profile['rankToken'] as String?;
    ranking = token == null ? null : StudentRanking(token);
    nickname = names[profile['name'] as int];
    grade = profile['grade'] as int;
    best.addAll(Map<String, int>.from(profile['best'] as Map));
    attempts.addAll(Map<String, int>.from(profile['attempts'] as Map));
  }

  Future<void> saveProfile(String name, int level) async {
    if (!names.contains(name) || level < 1 || level > 5) {
      throw ArgumentError('Geçersiz kaşif profili');
    }
    await _write(name, level, best, attempts, ranking?.token);
    if (grade != level) _session = null;
    nickname = name;
    grade = level;
  }

  Future<void> _write(
    String name,
    int level,
    Map<String, int> stars,
    Map<String, int> rounds,
    String? token,
  ) => _storage.write(
    key: _key,
    value: jsonEncode({
      'name': names.indexOf(name),
      'grade': level,
      'best': stars,
      'attempts': rounds,
      if (token != null) 'rankToken': token,
    }),
  );

  Future<void> erase() async {
    await ranking?.request('erase');
    await _storage.delete(key: _key);
    ranking = null;
    _roundId = null;
    nickname = null;
    grade = null;
    best.clear();
    attempts.clear();
    _answers.clear();
    _session = null;
    _lastResult = null;
  }

  List<String> _levels(Map<String, dynamic> bank) =>
      (bank['levelOrderByGrade']['$grade'] as List).cast<String>();

  bool _unlocked(List<String> levels, int index) =>
      levels.take(index).every((id) => (best[id] ?? 0) >= 2);

  Future<LearningOverview> overview() async {
    final bank = await _bank;
    final levels = _levels(bank);
    final available = {
      for (var index = 0; index < levels.length; index++)
        if (_unlocked(levels, index)) levels[index],
    };
    final stars = {for (final id in levels) id: best[id] ?? 0};
    return LearningOverview(
      bestStars: stars,
      completedLevels: stars.values.where((count) => count >= 2).length,
      totalLevels: levels.length,
      totalXp: 0,
      explorerLevel: 1,
      activeSessionLevelId: _session?.levelId,
      nextLevelId: available.where((id) => stars[id]! < 2).firstOrNull,
      levelTitles: {
        for (final id in levels)
          if (bank['levelTitles'][id] case final String title) id: title,
      },
      availableLevelIds: available,
      classPoints: stars.values.fold<int>(0, (sum, count) => sum + count),
    );
  }

  @override
  Future<LearningSession> startOrResume(String levelId) async {
    final bank = await _bank;
    final levels = _levels(bank);
    final index = levels.indexOf(levelId);
    if (index < 0 || !_unlocked(levels, index)) {
      throw StateError('Bölüm kilitli');
    }
    final current = _session;
    if (current != null) {
      if (current.levelId == levelId) return current;
      throw ActiveLearningSession(current.id);
    }
    final ids = (bank['questionIdsByLevel'][levelId] as List).cast<String>();
    final attempt = attempts[levelId] ?? 0;
    int gcd(int a, int b) => b == 0 ? a : gcd(b, a % b);
    final step = [
      4,
      5,
      3,
      7,
      1,
    ].firstWhere((step) => gcd(step, ids.length) == 1);
    final offset = (attempt * step) % ids.length;
    final ordered = [...ids.skip(offset), ...ids.take(offset)];
    final selected = <String>{};
    final types = <String>{};
    for (final id in ordered) {
      if (types.add(bank['questions'][id]['type'] as String)) selected.add(id);
      if (types.length == 3) break;
    }
    selected.add(ordered.firstWhere((id) => !selected.contains(id)));
    var questionIds = ordered.where(selected.contains).toList();
    _roundId = null;
    _rankedAnswers.clear();
    if (ranking case final activeRanking?) {
      try {
        final round = await activeRanking.request('start', {
          'grade': grade!,
          'levelId': levelId,
        });
        final remote = (round['questionIds'] as List).cast<String>();
        if (remote.length == 4 &&
            remote.toSet().length == 4 &&
            remote.every(ids.contains)) {
          _roundId = round['roundId'] as String;
          questionIds = remote;
        }
      } catch (_) {
        // Local practice remains available if ranking is unreachable.
      }
    }
    _answers.clear();
    _lastResult = null;
    return _session = LearningSession(
      id: '$levelId-$attempt',
      levelId: levelId,
      questions: [
        for (final id in questionIds)
          Map<String, dynamic>.from(bank['questions'][id] as Map)
            ..remove('answer')
            ..remove('explanation'),
      ],
      answered: <String>{},
    );
  }

  @override
  Future<Map<String, dynamic>> submit(
    String sessionId,
    String questionId,
    Map<String, Object> answer,
  ) async {
    final bank = await _bank;
    final session = _session;
    if (session == null ||
        session.id != sessionId ||
        session.answered.length >= session.questions.length ||
        session.questions[session.answered.length]['id'] != questionId) {
      throw StateError('Geçersiz soru');
    }
    final question = bank['questions'][questionId] as Map;
    final correct = evaluateLocalAnswer(question, answer);
    _answers[questionId] = correct;
    if (_roundId != null) _rankedAnswers[questionId] = answer;
    session.answered.add(questionId);
    return {'correct': correct, 'explanation': question['explanation']};
  }

  @override
  Future<Map<String, dynamic>> complete(String sessionId) async {
    if (_lastResult?['id'] == sessionId) return _lastResult!;
    final session = _session;
    if (session == null ||
        session.id != sessionId ||
        _answers.length != session.questions.length) {
      throw StateError('Bölüm henüz bitmedi');
    }
    final correct = _answers.values.where((value) => value).length;
    final stars = correct < 2 ? 0 : correct - 1;
    final nextBest = {...best};
    final nextAttempts = {
      ...attempts,
      session.levelId: (attempts[session.levelId] ?? 0) + 1,
    };
    if (stars > (best[session.levelId] ?? 0)) nextBest[session.levelId] = stars;
    bool? rankingUpdated;
    if (_roundId case final round?) {
      try {
        await ranking!.request('finish', {
          'grade': grade!,
          'roundId': round,
          'answers': _rankedAnswers,
        });
        rankingUpdated = true;
      } catch (_) {
        rankingUpdated = false;
      }
    } else if (ranking != null) {
      rankingUpdated = false;
    }
    await _write(nickname!, grade!, nextBest, nextAttempts, ranking?.token);
    best.addAll(nextBest);
    attempts.addAll(nextAttempts);
    _session = null;
    return _lastResult = {
      'id': sessionId,
      'correctCount': correct,
      'stars': stars,
      'rankingUpdated': rankingUpdated,
    };
  }

  @override
  Future<void> cancel(String sessionId) async {
    if (_session?.id == sessionId) _session = null;
  }
}

@visibleForTesting
bool evaluateLocalAnswer(Map question, Map submitted) {
  final answer = question['answer'] as Map;
  bool setMatches(String key) {
    final actual = submitted[key];
    final expected = answer[key] as List;
    return actual is List &&
        actual.length == expected.length &&
        actual.toSet().containsAll(expected);
  }

  bool pairsMatch(String key, String left, String right) {
    final actual = submitted[key];
    final expected = answer[key] as List;
    return actual is List &&
        actual.length == expected.length &&
        actual.every((pair) => pair is Map) &&
        actual.map((pair) => pair[left]).toSet().length == expected.length &&
        actual.every(
          (pair) => expected.any(
            (item) => pair[left] == item[left] && pair[right] == item[right],
          ),
        );
  }

  String normalized(String value) =>
      value.trim().replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  return switch (question['type']) {
    'multipleChoice' ||
    'visualChoice' => submitted['optionId'] == answer['optionId'],
    'trueFalse' => submitted['value'] == answer['value'],
    'numericInput' =>
      submitted['value'] is num &&
          (submitted['value'] as num).isFinite &&
          (submitted['value'] as num) >= question['payload']['min'] &&
          (submitted['value'] as num) <= question['payload']['max'] &&
          ((submitted['value'] as num) - (answer['value'] as num)).abs() <=
              answer['tolerance'],
    'ordering' =>
      submitted['orderedItemIds'] is List &&
          listEquals(
            submitted['orderedItemIds'] as List,
            answer['orderedItemIds'] as List,
          ),
    'matching' => pairsMatch('pairs', 'leftId', 'rightId'),
    'dragDrop' => pairsMatch('placements', 'itemId', 'targetId'),
    'multiSelect' => setMatches('optionIds'),
    'hotspot' => setMatches('regionIds'),
    'fillBlank' => switch (submitted['valuesByBlank']) {
      final Map values =>
        values.length == (answer['acceptedValuesByBlank'] as Map).length &&
            (answer['acceptedValuesByBlank'] as Map).entries.every(
              (entry) =>
                  values[entry.key] is String &&
                  (entry.value as List).any(
                    (item) =>
                        normalized(values[entry.key] as String) ==
                        normalized(item as String),
                  ),
            ),
      _ => false,
    },
    _ => false,
  };
}
