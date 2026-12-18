import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:matematik/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'student starts without an identity provider and can erase profile',
    (tester) async {
      const storage = FlutterSecureStorage();
      const key = 'student.local.profile.v1';
      final prior = await storage.read(key: key);
      addTearDown(
        () => prior == null
            ? storage.delete(key: key)
            : storage.write(key: key, value: prior),
      );
      await storage.delete(key: key);
      await tester.pumpWidget(const MatematikEvreniApp());
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Google ile devam et'), findsNothing);

      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Martı'));
      await tap(find.text('1. sınıf'));
      await tap(find.text('Maceraya başla'));
      expect(find.text('Merhaba, Martı'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('adventure-map-viewport')),
        findsOneWidget,
      );
      for (
        var attempt = 0;
        attempt < 30 &&
            find.text('4 bölüm · 0/4 tamamlandı').evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('4 bölüm · 0/4 tamamlandı'), findsOneWidget);
      await tap(find.text('Adayı keşfet'));
      expect(find.text('Bölüme gir'), findsOneWidget);
      await tap(find.text('Bölüme gir'));
      expect(
        find.text('3 sayısından 1 fazla olan sayı kaçtır?'),
        findsOneWidget,
      );
      for (final value in ['4', '5', 'Doğru']) {
        await tap(find.widgetWithText(OutlinedButton, value));
        await tap(find.text('Cevabı kontrol et'));
        await tap(find.text('Sonraki soru'));
      }
      await tap(find.text('Cevabı kontrol et'));
      await tap(find.text('Sonuca geç'));
      await tap(find.text('Sonucu gör'));
      expect(find.text('3/4 doğru'), findsOneWidget);
      expect(find.text('2 yıldız'), findsOneWidget);
      await tap(find.text('Haritaya dön'));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MatematikEvreniApp());
      await tester.pumpAndSettle();
      expect(find.text('Merhaba, Martı'), findsOneWidget);
      await tap(find.byTooltip('Kaşifim'));
      expect(find.text('2 puan'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      if (const String.fromEnvironment('STUDENT_RANKING_URL').isNotEmpty) {
        await tap(find.text('Sıralamaya katıl'));
        await tap(find.byTooltip('Kaşifim'));
        expect(
          find.text('Puan kazanmak için bir etkinlik tamamla.'),
          findsOneWidget,
        );
        await tap(find.text('Sıralamadan ayrıl'));
        await tap(find.byTooltip('Kaşifim'));
        expect(find.text('Sıralamaya katıl'), findsOneWidget);
      }
      await tap(find.text('Profilimi sil'));
      await tap(find.text('Profili sil'));
      expect(find.text('Maceraya başla'), findsOneWidget);
      expect(await storage.read(key: 'student.local.profile.v1'), isNull);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
