import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/app/account_security.dart';
import 'package:matematik/app/firebase_dev_bootstrap.dart';
import 'package:matematik/app/session_preference.dart';
import 'package:matematik/app/student_access.dart';
import 'package:matematik/app/student_profile.dart';

import 'firebase_emulator_codes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Native Auth, profile, session policy, linking and UID isolation', (
    tester,
  ) async {
    expect(
      FirebaseDevBootstrap.useLocalEmulators,
      isTrue,
      reason: 'Refuse tests against live Firebase.',
    );
    final app = await FirebaseDevBootstrap.initialize();
    expect(app.options.projectId, 'demo-matematik-evreni');
    final sdk = FirebaseAuth.instanceFor(app: app);
    final profiles = FirebaseStudentProfileRepository();
    final policy = SecureSessionPreference();
    const fixturePrefix = String.fromEnvironment(
      'SESSION_FIXTURE_PREFIX',
      defaultValue: 'device-fixture',
    );
    const uidA = '$fixturePrefix-a';
    const uidB = '$fixturePrefix-b';
    const emailA = '$uidA@example.invalid';
    const emailB = '$uidB@example.invalid';
    const phase = String.fromEnvironment(
      'SESSION_TEST_PHASE',
      defaultValue: 'all',
    );
    if (phase != 'all') {
      final phaseAuth = FirebaseStudentAuth();
      if (phase == 'seed') {
        await policy.write(true);
        await phaseAuth.initialize();
        expect((await phaseAuth.signIn(emailA, 'SyntheticOnly1234')).uid, uidA);
        expect((await phaseAuth.refresh())?.uid, uidA);
      } else if (phase == 'restore') {
        expect((await phaseAuth.initialize())?.uid, uidA);
        await phaseAuth.setStaySignedIn(false);
        expect(await policy.read(), isFalse);
      } else if (phase == 'forget') {
        expect(await phaseAuth.initialize(), isNull);
        expect(sdk.currentUser, isNull);
        await policy.write(true);
      } else {
        fail('Unknown session test phase');
      }
      // Flutter force-stops the process when the test returns. Allow native
      // Auth and secure storage to finish their asynchronous disk writes.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      return;
    }
    await sdk.signOut();
    await policy.write(true);
    final auth = FirebaseStudentAuth();
    expect(await auth.initialize(), isNull);
    final email =
        'onboarding-${DateTime.now().microsecondsSinceEpoch}@example.invalid';
    const password = 'SyntheticOnly1234';
    final registered = await auth.register('YeniKaptan', email, password);
    expect(registered.verified, isFalse);
    expect(await profiles.load(registered.uid), isNull);
    final action = await emulatorActionCode(email, 'VERIFY_EMAIL');
    await sdk.applyActionCode(action);
    expect((await auth.refresh())?.verified, isTrue);
    expect(sdk.currentUser?.uid, registered.uid);
    final newProfile = await profiles.complete(registered.uid, 'YeniKaptan', 3);
    expect(newProfile.canOpenHome, isTrue);
    expect(newProfile.canEnterGame, isTrue);
    final gradeChanged = await profiles.changeGrade(
      registered.uid,
      4,
      newProfile.profileRevision,
      ProfileReauthMethod.password,
      password: password,
    );
    expect(gradeChanged.grade, 4);
    expect(gradeChanged.uid, registered.uid);
    final firestore = FirebaseFirestore.instanceFor(app: app);
    await firestore.disableNetwork();
    try {
      await expectLater(
        profiles.load(registered.uid),
        throwsA(
          isA<FirebaseException>().having(
            (error) => error.code,
            'code',
            'unavailable',
          ),
        ),
      );
    } finally {
      await firestore.enableNetwork();
    }
    expect((await profiles.load(registered.uid))?.grade, 4);
    await profiles.deleteAccount(
      registered.uid,
      ProfileReauthMethod.password,
      password: password,
    );
    expect(sdk.currentUser, isNull);

    final signedIn = await auth.signIn(emailA, 'SyntheticOnly1234');
    expect(signedIn.uid, uidA);
    expect(signedIn.verified, isTrue);
    expect((await auth.refresh())?.uid, signedIn.uid);
    final profile = await profiles.complete(signedIn.uid, 'CihazKaptani', 3);
    expect(profile.uid, signedIn.uid);
    expect(profile.canEnterGame, isTrue);
    expect((await profiles.complete(signedIn.uid, 'CihazKaptani', 3)).grade, 3);
    // A fresh adapter applies the native persisted policy before returning a UID.
    expect((await FirebaseStudentAuth().initialize())?.uid, signedIn.uid);
    await auth.setStaySignedIn(false);
    expect(await FirebaseStudentAuth().initialize(), isNull);
    expect(sdk.currentUser, isNull);
    await policy.write(true);
    await auth.signIn(emailA, 'SyntheticOnly1234');
    final functions = FirebaseFunctions.instanceFor(
      app: app,
      region: 'europe-west1',
    );
    final security = AccountSecurity(sdk, functions);
    String part(Map<String, Object> value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final token =
        '${part({'alg': 'none', 'typ': 'JWT'})}.${part({'sub': '$fixturePrefix-google-subject', 'email': '$fixturePrefix-oauth@example.invalid', 'email_verified': true, 'iss': 'https://accounts.google.com', 'aud': 'demo-matematik-evreni', 'iat': DateTime.now().millisecondsSinceEpoch ~/ 1000, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})}.';
    final google = GoogleAuthProvider.credential(idToken: token);
    await security.linkCredential(
      reauthentication: EmailAuthProvider.credential(
        email: emailA,
        password: 'SyntheticOnly1234',
      ),
      newCredential: google,
    );
    expect(sdk.currentUser?.uid, signedIn.uid);
    expect(
      sdk.currentUser!.providerData.map((p) => p.providerId),
      contains('google.com'),
    );
    await auth.signOut();
    expect(sdk.currentUser, isNull);
    final signedInWithGoogle = await sdk.signInWithCredential(google);
    expect(signedInWithGoogle.user?.uid, signedIn.uid);
    final googleUser = await FirebaseStudentAuth().initialize();
    expect(googleUser?.uid, signedIn.uid);
    await auth.signOut();
    await auth.signIn(emailB, 'SyntheticOnly1234');
    await expectLater(
      FirebaseFirestore.instanceFor(app: app)
          .collection('users')
          .doc(uidA)
          .get(const GetOptions(source: Source.server)),
      throwsA(isA<FirebaseException>()),
    );
    await expectLater(
      security.linkCredential(
        reauthentication: EmailAuthProvider.credential(
          email: emailB,
          password: 'SyntheticOnly1234',
        ),
        newCredential: google,
      ),
      throwsA(isA<FirebaseAuthException>()),
    );
    expect(sdk.currentUser?.uid, uidB);
    await auth.signOut();
    await policy.write(true);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
