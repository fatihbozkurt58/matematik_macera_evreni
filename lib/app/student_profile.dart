import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'request_envelope.dart';
import 'firebase_dev_bootstrap.dart';
import 'account_security.dart';

enum ProfileReauthMethod { password, google }

class ProfileReauthenticationCancelled implements Exception {
  const ProfileReauthenticationCancelled();
}

class StudentProfile {
  const StudentProfile({
    required this.uid,
    required this.nickname,
    required this.grade,
    required this.registrationStatus,
    required this.consentComplianceState,
    this.avatarId = 'explorer_basic',
    this.profileRevision = 1,
  });

  final String uid;
  final String nickname;
  final int grade;
  final String registrationStatus;
  final String consentComplianceState;
  final String avatarId;
  final int profileRevision;

  bool get isBlocked => const {
    'suspended',
    'disabled',
    'deleting',
    'deleted',
  }.contains(registrationStatus);

  bool get canEnterGame =>
      const {'active', 'pendingCompliance'}.contains(registrationStatus) &&
      const {'verified', 'unverified'}.contains(consentComplianceState);

  bool get canOpenHome => canEnterGame;

  factory StudentProfile.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) throw StateError('PROFILE_MISSING');
    return StudentProfile.fromData(document.id, data);
  }

  factory StudentProfile.fromData(String uid, Map<String, dynamic> data) {
    final nickname = data['nickname'];
    final grade = data['grade'];
    final status = data['registrationStatus'];
    final compliance = data['consentComplianceState'];
    final avatarId = data['avatarId'];
    final profileRevision = data['profileRevision'];
    if (nickname is! String ||
        !RegExp(r'^[a-zA-ZÇĞİÖŞÜçğıöşü][a-zA-ZÇĞİÖŞÜçğıöşü0-9_]{2,19}$')
            .hasMatch(nickname) ||
        grade is! int ||
        grade < 1 ||
        grade > 5 ||
        avatarId != 'explorer_basic' ||
        profileRevision is! int ||
        profileRevision < 1 ||
        !const {
          'pendingRegistration',
          'pendingCompliance',
          'active',
          'suspended',
          'disabled',
          'deleting',
          'deleted',
        }.contains(status) ||
        !const {
          'unverified',
          'verified',
          'pending',
          'revoked',
        }.contains(compliance)) {
      throw StateError('PROFILE_INVALID');
    }
    return StudentProfile(
      uid: uid,
      nickname: nickname,
      grade: grade,
      registrationStatus: status as String,
      consentComplianceState: compliance as String,
      avatarId: avatarId as String,
      profileRevision: profileRevision,
    );
  }
}

abstract interface class StudentProfileRepository {
  Set<ProfileReauthMethod> get reauthMethods;
  Future<StudentProfile?> load(String uid);
  Stream<StudentProfile?> watch(String uid);
  Future<StudentProfile> complete(String uid, String nickname, int grade);
  Future<StudentProfile> updateNickname(
    String uid,
    String nickname,
    int expectedProfileRevision,
  );
  Future<StudentProfile> changeGrade(
    String uid,
    int grade,
    int expectedProfileRevision,
    ProfileReauthMethod method, {
    String? password,
  });
  Future<void> linkGoogle(String uid, String password);
  Future<void> linkPassword(String uid, String newPassword);
  Future<void> deleteAccount(
    String uid,
    ProfileReauthMethod method, {
    String? password,
  });
}

class FirebaseStudentProfileRepository implements StudentProfileRepository {
  FirebaseApp get _app => FirebaseDevBootstrap.app;

  @override
  Set<ProfileReauthMethod> get reauthMethods {
    final providers = FirebaseAuth.instanceFor(app: _app)
        .currentUser
        ?.providerData
        .map((provider) => provider.providerId)
        .toSet();
    return {
      if (providers?.contains('password') ?? false)
        ProfileReauthMethod.password,
      if (providers?.contains('google.com') ?? false)
        ProfileReauthMethod.google,
    };
  }

  Future<AuthCredential> _googleCredential() async {
    final account = await GoogleSignIn(scopes: const ['email']).signIn();
    if (account == null) throw const ProfileReauthenticationCancelled();
    final tokens = await account.authentication;
    if (tokens.idToken == null) throw StateError('GOOGLE_TOKEN_MISSING');
    return GoogleAuthProvider.credential(
      idToken: tokens.idToken,
      accessToken: tokens.accessToken,
    );
  }

  @override
  Future<void> linkGoogle(String uid, String password) async {
    final auth = FirebaseAuth.instanceFor(app: _app);
    final user = auth.currentUser;
    if (user == null || user.uid != uid) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
    if (reauthMethods.contains(ProfileReauthMethod.google)) {
      await AccountSecurity(
        auth,
        FirebaseFunctions.instanceFor(app: _app, region: 'europe-west1'),
      ).syncProviders(expectedUid: uid);
      return;
    }
    if (!reauthMethods.contains(ProfileReauthMethod.password) ||
        user.email == null ||
        password.isEmpty) {
      throw StateError('PASSWORD_REQUIRED');
    }
    final googleCredential = await _googleCredential();
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    await AccountSecurity(
      auth,
      FirebaseFunctions.instanceFor(app: _app, region: 'europe-west1'),
    ).linkCredential(
      reauthentication: EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      ),
      newCredential: googleCredential,
    );
    await user.reload();
    if (auth.currentUser?.uid != uid ||
        !reauthMethods.contains(ProfileReauthMethod.google)) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
  }

  @override
  Future<void> linkPassword(String uid, String newPassword) async {
    if (newPassword.length < 8) throw StateError('PASSWORD_TOO_SHORT');
    final auth = FirebaseAuth.instanceFor(app: _app);
    final user = auth.currentUser;
    if (user == null || user.uid != uid) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
    if (reauthMethods.contains(ProfileReauthMethod.password)) {
      await AccountSecurity(
        auth,
        FirebaseFunctions.instanceFor(app: _app, region: 'europe-west1'),
      ).syncProviders(expectedUid: uid);
      return;
    }
    if (!reauthMethods.contains(ProfileReauthMethod.google) ||
        user.email == null) {
      throw StateError('GOOGLE_REQUIRED');
    }
    final googleCredential = await _googleCredential();
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    await AccountSecurity(
      auth,
      FirebaseFunctions.instanceFor(app: _app, region: 'europe-west1'),
    ).linkCredential(
      reauthentication: googleCredential,
      newCredential: EmailAuthProvider.credential(
        email: user.email!,
        password: newPassword,
      ),
    );
    await user.reload();
    if (auth.currentUser?.uid != uid ||
        !reauthMethods.contains(ProfileReauthMethod.password)) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
  }

  @override
  Future<void> deleteAccount(
    String uid,
    ProfileReauthMethod method, {
    String? password,
  }) async {
    final auth = FirebaseAuth.instanceFor(app: _app);
    final user = auth.currentUser;
    if (user == null || user.uid != uid || !reauthMethods.contains(method)) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
    final AuthCredential credential;
    switch (method) {
      case ProfileReauthMethod.password:
        if (user.email == null || password == null || password.isEmpty) {
          throw StateError('PASSWORD_REQUIRED');
        }
        credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        break;
      case ProfileReauthMethod.google:
        credential = await _googleCredential();
        break;
    }
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    await AccountSecurity(
      auth,
      FirebaseFunctions.instanceFor(app: _app, region: 'europe-west1'),
    ).deleteAccount(reauthentication: credential);
  }

  @override
  Stream<StudentProfile?> watch(String uid) =>
      FirebaseFirestore.instanceFor(app: _app)
          .collection('users')
          .doc(uid)
          .snapshots(includeMetadataChanges: true)
          .where((document) => !document.metadata.isFromCache)
          .map(
            (document) =>
                document.exists ? StudentProfile.fromDocument(document) : null,
          );

  @override
  Future<StudentProfile?> load(String uid) async {
    final document = await FirebaseFirestore.instanceFor(app: _app)
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    return document.exists ? StudentProfile.fromDocument(document) : null;
  }

  @override
  Future<StudentProfile> complete(
    String uid,
    String nickname,
    int grade,
  ) async {
    final functions = FirebaseFunctions.instanceFor(
      app: _app,
      region: 'europe-west1',
    );
    final result = await functions
        .httpsCallable('completeRegistration')
        .call(
          requestEnvelope({
            'nickname': nickname,
            'grade': grade,
            'avatarId': 'explorer_basic',
          }, expectedUid: uid),
        );
    final response = result.data is Map ? result.data['result'] : null;
    if (response is! Map || response['uid'] != uid) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
    final profile = await load(uid);
    if (profile == null ||
        profile.nickname != nickname ||
        profile.grade != grade) {
      throw StateError('PROFILE_READBACK_MISMATCH');
    }
    return profile;
  }

  @override
  Future<StudentProfile> updateNickname(
    String uid,
    String nickname,
    int expectedProfileRevision,
  ) async {
    final auth = FirebaseAuth.instanceFor(app: _app);
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    final functions = FirebaseFunctions.instanceFor(
      app: _app,
      region: 'europe-west1',
    );
    final result = await AccountSecurity(auth, functions).updateProfile(
      nickname: nickname,
      avatarId: 'explorer_basic',
      expectedProfileRevision: expectedProfileRevision,
    );
    if (result['nickname'] != nickname ||
        result['profileRevision'] != expectedProfileRevision + 1) {
      throw StateError('PROFILE_READBACK_MISMATCH');
    }
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    final profile = await load(uid);
    if (profile == null ||
        profile.uid != uid ||
        profile.nickname != nickname ||
        profile.profileRevision != expectedProfileRevision + 1) {
      throw StateError('PROFILE_READBACK_MISMATCH');
    }
    return profile;
  }

  @override
  Future<StudentProfile> changeGrade(
    String uid,
    int grade,
    int expectedProfileRevision,
    ProfileReauthMethod method, {
    String? password,
  }) async {
    if (grade < 1 || grade > 5) throw ArgumentError.value(grade, 'grade');
    final auth = FirebaseAuth.instanceFor(app: _app);
    final user = auth.currentUser;
    if (user == null || user.uid != uid) {
      throw StateError('PROFILE_UID_MISMATCH');
    }
    late final AuthCredential credential;
    switch (method) {
      case ProfileReauthMethod.password:
        final email = user.email;
        if (email == null || password == null || password.isEmpty) {
          throw StateError('PASSWORD_REQUIRED');
        }
        credential = EmailAuthProvider.credential(
          email: email,
          password: password,
        );
        break;
      case ProfileReauthMethod.google:
        credential = await _googleCredential();
        break;
    }
    if (auth.currentUser?.uid != uid) throw StateError('PROFILE_UID_MISMATCH');
    final functions = FirebaseFunctions.instanceFor(
      app: _app,
      region: 'europe-west1',
    );
    final result = await AccountSecurity(auth, functions).changeGrade(
      reauthentication: credential,
      grade: grade,
      expectedProfileRevision: expectedProfileRevision,
    );
    if (result['grade'] != grade ||
        result['profileRevision'] != expectedProfileRevision + 1 ||
        auth.currentUser?.uid != uid) {
      throw StateError('PROFILE_READBACK_MISMATCH');
    }
    final profile = await load(uid);
    if (profile == null ||
        profile.uid != uid ||
        profile.grade != grade ||
        profile.profileRevision != expectedProfileRevision + 1) {
      throw StateError('PROFILE_READBACK_MISMATCH');
    }
    return profile;
  }
}
