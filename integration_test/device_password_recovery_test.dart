import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/app/firebase_dev_bootstrap.dart';
import 'package:matematik/app/session_preference.dart';
import 'package:matematik/app/student_access.dart';

import 'firebase_emulator_codes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Mobile recovery code changes password and preserves UID', (
    _,
  ) async {
    expect(FirebaseDevBootstrap.useLocalEmulators, isTrue);
    final app = await FirebaseDevBootstrap.initialize();
    expect(app.options.projectId, 'demo-matematik-evreni');
    await emulatorActionCodes();
    final sdk = FirebaseAuth.instanceFor(app: app);
    final preference = SecureSessionPreference();
    final previousPolicy = await preference.read();
    final auth = FirebaseStudentAuth();
    final email =
        'recovery-${DateTime.now().microsecondsSinceEpoch}@example.invalid';
    const oldPassword = 'SyntheticOld1234';
    const newPassword = 'SyntheticNew1234';
    try {
      final created = await sdk.createUserWithEmailAndPassword(
        email: email,
        password: oldPassword,
      );
      final uid = created.user!.uid;
      await auth.setStaySignedIn(true);
      expect((await auth.initialize())?.uid, uid);
      await auth.signOut();
      await auth.resetPassword(email);

      final code = await emulatorActionCode(email, 'PASSWORD_RESET');
      expect(await sdk.verifyPasswordResetCode(code), email);
      await sdk.confirmPasswordReset(code: code, newPassword: newPassword);
      await expectLater(
        auth.signIn(email, oldPassword),
        throwsA(
          isA<FirebaseAuthException>().having(
            (error) => error.code,
            'code',
            isIn(['wrong-password', 'invalid-credential']),
          ),
        ),
      );
      expect((await auth.signIn(email, newPassword)).uid, uid);
      expect((await FirebaseStudentAuth().initialize())?.uid, uid);

      await auth.setStaySignedIn(false);
      expect(await FirebaseStudentAuth().initialize(), isNull);
      expect(sdk.currentUser, isNull);
    } finally {
      await sdk.signOut();
      await preference.write(previousPolicy);
    }
  });
}
