import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../app/request_envelope.dart';

class LearningSession {
  const LearningSession({
    required this.id,
    required this.levelId,
    required this.questions,
    required this.answered,
  });
  final String id;
  final String levelId;
  final List<Map<String, dynamic>> questions;
  final Set<String> answered;

  factory LearningSession.fromData(Map<String, dynamic> data) =>
      LearningSession(
        id: data['sessionId'] as String,
        levelId: data['levelId'] as String,
        questions: (data['questions'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(),
        answered: (data['answered'] as List).cast<String>().toSet(),
      );
}

class LearningOverview {
  const LearningOverview({
    required this.bestStars,
    required this.completedLevels,
    required this.totalLevels,
    required this.totalXp,
    required this.explorerLevel,
    this.activeSessionLevelId,
    this.nextLevelId,
    this.levelTitles = const {},
    this.availableLevelIds,
    this.classPoints,
    this.classRanking,
  });

  final Map<String, int> bestStars;
  final int completedLevels;
  final int totalLevels;
  final int totalXp;
  final int explorerLevel;
  final String? activeSessionLevelId;
  final String? nextLevelId;
  final Map<String, String> levelTitles;
  final Set<String>? availableLevelIds;
  final int? classPoints;
  final ({int? rank, int participants})? classRanking;

  factory LearningOverview.fromData(Map<String, dynamic> data) =>
      LearningOverview(
        availableLevelIds: (data['availableLevelIds'] as List?)
            ?.cast<String>()
            .toSet(),
        classPoints: data['classPoints'] as int?,
        classRanking: switch (data['classRanking']) {
          {'rank': final int? rank, 'participants': final int participants} => (
            rank: rank,
            participants: participants,
          ),
          _ => null,
        },
        bestStars: (data['bestStars'] as Map).map(
          (key, value) => MapEntry(key as String, value as int),
        ),
        completedLevels: data['completedLevels'] as int,
        totalLevels: data['totalLevels'] as int,
        totalXp: data['totalXp'] as int,
        explorerLevel: data['explorerLevel'] as int,
        activeSessionLevelId: data['activeSessionLevelId'] as String?,
        nextLevelId: data['nextLevelId'] as String?,
        levelTitles: Map<String, String>.from(
          data['levelTitles'] as Map? ?? const {},
        ),
      );
}

abstract class LearningApi {
  Future<LearningSession> startOrResume(String levelId);
  Future<Map<String, dynamic>> submit(
    String sessionId,
    String questionId,
    Map<String, Object> answer,
  );
  Future<Map<String, dynamic>> complete(String sessionId);
  Future<void> cancel(String sessionId);
}

class ActiveLearningSession implements Exception {
  const ActiveLearningSession(this.sessionId);

  final String sessionId;
}

class LearningRepository implements LearningApi {
  LearningRepository(this.app);
  final FirebaseApp app;

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, Object> payload,
  ) async {
    final user = FirebaseAuth.instanceFor(app: app).currentUser;
    if (user == null) throw StateError('Oturum bulunamadı');
    final response = await FirebaseFunctions.instanceFor(
      app: app,
      region: 'europe-west1',
    ).httpsCallable(name).call(requestEnvelope(payload, expectedUid: user.uid));
    final envelope = Map<String, dynamic>.from(response.data as Map);
    return Map<String, dynamic>.from(envelope['result'] as Map);
  }

  Future<LearningOverview> overview() async =>
      LearningOverview.fromData(await _call('getLearningOverview', {}));

  Future<LearningSession?> _activeFor(String levelId) async {
    final active = await _call('getActiveSession', {});
    final data = active['session'];
    if (data == null) return null;
    final session = LearningSession.fromData(
      Map<String, dynamic>.from(data as Map),
    );
    if (session.levelId != levelId) throw ActiveLearningSession(session.id);
    return session;
  }

  @override
  Future<LearningSession> startOrResume(String levelId) async {
    final active = await _activeFor(levelId);
    if (active != null) return active;
    try {
      return LearningSession.fromData(
        await _call('startSession', {'levelId': levelId}),
      );
    } on FirebaseFunctionsException catch (error) {
      if (error.message == 'SESSION_ACTIVE') {
        final concurrent = await _activeFor(levelId);
        if (concurrent != null) return concurrent;
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> submit(
    String sessionId,
    String questionId,
    Map<String, Object> answer,
  ) => _call('submitAnswer', {
    'sessionId': sessionId,
    'questionId': questionId,
    'answer': answer,
  });

  @override
  Future<Map<String, dynamic>> complete(String sessionId) =>
      _call('completeSession', {'sessionId': sessionId});

  @override
  Future<void> cancel(String sessionId) async {
    await _call('cancelSession', {'sessionId': sessionId});
  }
}
