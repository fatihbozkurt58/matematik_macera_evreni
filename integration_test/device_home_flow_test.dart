import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/app/adventure_home.dart';
import 'package:matematik/app/firebase_dev_bootstrap.dart';
import 'package:matematik/app/student_access.dart';
import 'package:matematik/app/student_profile.dart';
import 'package:matematik/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signed-in device opens the first island sheet', (tester) async {
    expect(FirebaseDevBootstrap.useLocalEmulators, isTrue);
    final firebase = await FirebaseDevBootstrap.initialize();
    await FirebaseAuth.instanceFor(app: firebase).signOut();
    final auth = FirebaseStudentAuth();
    await auth.setStaySignedIn(true);
    await auth.initialize();
    final session = await auth.signIn(
      'home-fixture-a@example.invalid',
      'SyntheticOnly1234',
    );
    await FirebaseStudentProfileRepository().complete(
      session.uid,
      'HaritaKasifi',
      3,
    );
    await tester.pumpWidget(
      app.MatematikEvreniApp(
        auth: FirebaseStudentAuth(),
        profiles: FirebaseStudentProfileRepository(),
      ),
    );

    final explore = find.text('Adayı keşfet');
    for (
      var attempt = 0;
      attempt < 40 && find.text('4 bölüm · 0/4 tamamlandı').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('4 bölüm · 0/4 tamamlandı'), findsOneWidget);
    expect(explore, findsOneWidget);
    expect(find.text('Yıldızların · 3. sınıf'), findsNothing);
    expect(find.text('0 puan'), findsNothing);

    await tester.tap(explore);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Haritaya dön'), findsOneWidget);
    expect(find.text('Bölüme gir'), findsOneWidget);
    final canEnterGame = tester
        .widget<AdventureHome>(find.byType(AdventureHome))
        .profile
        .canEnterGame;
    debugPrint('DEVICE_GAME_ACCESS: $canEnterGame');
    final lessonButtons = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Bölüme gir'),
    );
    expect(lessonButtons.length, 1);
    final locked = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Önceki bölümü tamamla'),
    );
    expect(locked.length, 3);
    expect(locked.every((button) => button.onPressed == null), isTrue);
    for (final button in lessonButtons) {
      expect(button.onPressed != null, canEnterGame);
    }

    await tester.ensureVisible(find.text('Haritaya dön'));
    await tester.tap(find.text('Haritaya dön'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Adayı keşfet'), findsOneWidget);

    await tester.tap(find.text('Liste görünümü'));
    await tester.pump();
    expect(find.byKey(const ValueKey('island-list')), findsOneWidget);
    await tester.tap(find.text('Harita görünümü'));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('adventure-map-viewport')),
      findsOneWidget,
    );

    await tester.tap(find.text('Keşif rotan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Adalarını keşfet'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Kaşifim'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Kaşifim'), findsOneWidget);
    expect(find.text('0 puan'), findsOneWidget);
    expect(find.text('Hesabımı sil'), findsOneWidget);
    expect(find.text('Verilerimi dışa aktar'), findsNothing);
    await tester.ensureVisible(find.text('Gizlilik politikası'));
    await tester.tap(find.text('Gizlilik politikası'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hangi veriler kullanılır?'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
