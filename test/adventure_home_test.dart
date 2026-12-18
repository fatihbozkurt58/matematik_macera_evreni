import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matematik/app/adventure_home.dart';
import 'package:matematik/app/student_profile.dart';
import 'package:matematik/features/learning/learning_repository.dart';

const profile = StudentProfile(
  uid: 'home-test',
  nickname: 'BilgeKaptan',
  grade: 3,
  registrationStatus: 'pendingCompliance',
  consentComplianceState: 'unverified',
);

void main() {
  test('Existing profiles can play without a separate approval', () {
    expect(profile.canOpenHome, isTrue);
    expect(profile.canEnterGame, isTrue);
    for (var grade = 1; grade <= 5; grade++) {
      final islands = islandsForGrade(grade);
      expect(islands.length, 5);
      expect(islands.map((i) => i.id).toSet().length, 5);
      expect(islands.every((i) => i.lessons.length == 3), isTrue);
    }
    expect(islandsForGrade(5).first.id, 'g5_geometry');
  });

  testWidgets(
    'Home opens island catalog, list alternative and account logout',
    (tester) async {
      var logouts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: AdventureHome(
            profile: profile,
            onUpdateNickname: (_) async {},

            onChangeGrade: (_, _, _) async {},

            reauthMethods: const {ProfileReauthMethod.password},
            onLinkGoogle: (_) async {},
            onLinkPassword: (_) async {},
            onDeleteAccount: (_, _) async {},
            onLogout: () async {
              logouts++;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Merhaba, BilgeKaptan'), findsOneWidget);
      await tester.tap(find.text('Liste görünümü'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kesir ve Ölçme Limanı'));
      await tester.pumpAndSettle();
      expect(find.text('Kesirde pay ve payda'), findsOneWidget);
      final lessonButtons = tester.widgetList<TextButton>(
        find.widgetWithText(TextButton, 'Bölüme gir'),
      );
      expect(lessonButtons, hasLength(3));
      expect(lessonButtons.every((button) => button.onPressed != null), isTrue);
      await tester.ensureVisible(find.text('Haritaya dön'));
      await tester.tap(find.text('Haritaya dön'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byTooltip('Kaşifim'), -400);
      await tester.tap(find.byTooltip('Kaşifim'));
      await tester.pumpAndSettle();
      expect(find.text('BilgeKaptan'), findsOneWidget);
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();
      expect(logouts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Published TYMM lessons appear on the matching island', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdventureHome(
          profile: profile,
          onUpdateNickname: (_) async {},
          onChangeGrade: (_, _, _) async {},
          reauthMethods: const {},
          onLinkGoogle: (_) async {},
          onLinkPassword: (_) async {},
          onDeleteAccount: (_, _) async {},
          onLogout: () async {},
          loadOverview: () async => const LearningOverview(
            bestStars: {'g3_numbers_l01': 3},
            completedLevels: 1,
            totalLevels: 16,
            totalXp: 18,
            explorerLevel: 1,
            nextLevelId: 'g3_numbers_l04',
            levelTitles: {'g3_numbers_l04': 'Sayılar, tek-çift ve tahmin'},
            classPoints: 3,
            classRanking: (rank: 2, participants: 4),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4 bölüm · 1/4 tamamlandı'), findsOneWidget);
    expect(find.text('Yıldızların · 3. sınıf'), findsNothing);
    expect(find.text('3 puan'), findsNothing);
    expect(find.text('2. sıradasın'), findsNothing);
    await tester.tap(find.byTooltip('Kaşifim'));
    await tester.pumpAndSettle();
    expect(find.text('4 kaşif arasında'), findsOneWidget);
    expect(find.text('3 puan'), findsOneWidget);
    expect(find.text('2. sıradasın'), findsOneWidget);
    expect(find.textContaining('Her yıldız 1 puan'), findsOneWidget);
    Navigator.of(tester.element(find.textContaining('Her yıldız 1 puan')))
        .pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adayı keşfet'));
    await tester.pumpAndSettle();
    expect(find.text('Sayılar, tek-çift ve tahmin'), findsOneWidget);
    expect(find.text('Tekrar oyna'), findsOneWidget);
  });

  testWidgets('Compact home supports 200 percent text and reduced motion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: AdventureHome(
          profile: profile,
          onUpdateNickname: (_) async {},

          onChangeGrade: (_, _, _) async {},

          reauthMethods: const {ProfileReauthMethod.password},
          onLinkGoogle: (_) async {},
          onLinkPassword: (_) async {},
          onDeleteAccount: (_, _) async {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Adayı keşfet'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adayı keşfet'));
    await tester.pumpAndSettle();
    expect(find.text('1000’e kadar sayılar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Account editor rejects invalid nickname before server call', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AdventureHome(
          profile: profile,
          onUpdateNickname: (_) async {
            calls++;
          },

          onChangeGrade: (_, _, _) async {},

          reauthMethods: const {ProfileReauthMethod.password},
          onLinkGoogle: (_) async {},
          onLinkPassword: (_) async {},
          onDeleteAccount: (_, _) async {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kaşifim'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Takma adın'),
      'A',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Takma adı kaydet'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Takma adı kaydet'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('Geçerli bir takma ad girin.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google-only account changes grade without password field', (
    tester,
  ) async {
    ProfileReauthMethod? usedMethod;
    int? savedGrade;
    await tester.pumpWidget(
      MaterialApp(
        home: AdventureHome(
          profile: profile,
          onUpdateNickname: (_) async {},
          onChangeGrade: (grade, method, password) async {
            savedGrade = grade;
            usedMethod = method;
            expect(password, isNull);
          },
          reauthMethods: const {ProfileReauthMethod.google},
          onLinkGoogle: (_) async {},
          onLinkPassword: (_) async {},
          onDeleteAccount: (_, _) async {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kaşifim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sınıfı değiştir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Şifre'), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4. sınıf').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google ile doğrula ve kaydet'));
    await tester.pumpAndSettle();
    expect(savedGrade, 4);
    expect(usedMethod, ProfileReauthMethod.google);
  });

  testWidgets('Map fills tablet space and remains usable on short phones', (
    tester,
  ) async {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(1024, 1366),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          home: AdventureHome(
            profile: profile,
            onUpdateNickname: (_) async {},

            onChangeGrade: (_, _, _) async {},

            reauthMethods: const {ProfileReauthMethod.password},
            onLinkGoogle: (_) async {},
            onLinkPassword: (_) async {},
            onDeleteAccount: (_, _) async {},
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final map = find.byKey(const ValueKey('adventure-map-viewport'));
      final mapSize = tester.getSize(map);
      expect(mapSize.height, greaterThanOrEqualTo(180));
      if (size.width >= 800) {
        expect(mapSize.height, greaterThan(700));
        final gap =
            tester.getTopLeft(find.text('Adayı keşfet')).dy -
            tester.getBottomLeft(map).dy;
        expect(gap, lessThan(140));
      }
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets(
    'Route control selects an island and updates the persistent dock',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdventureHome(
            profile: profile,
            onUpdateNickname: (_) async {},

            onChangeGrade: (_, _, _) async {},

            reauthMethods: const {ProfileReauthMethod.password},
            onLinkGoogle: (_) async {},
            onLinkPassword: (_) async {},
            onDeleteAccount: (_, _) async {},
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keşif rotan'));
      await tester.pumpAndSettle();
      expect(find.text('Adalarını keşfet'), findsOneWidget);
      await tester.ensureVisible(find.text('Geometri Atölyesi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Geometri Atölyesi'));
      await tester.pumpAndSettle();
      expect(find.text('Adalarını keşfet'), findsNothing);
      expect(find.text('Haydi keşfe!'), findsOneWidget);
      expect(find.text('Geometri Atölyesi'), findsOneWidget);
      await tester.tap(find.text('Adayı keşfet'));
      await tester.pumpAndSettle();
      expect(find.text('Düşey simetri'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Rapid map-list toggles keep a single map scroll controller', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdventureHome(
          profile: profile,
          onUpdateNickname: (_) async {},

          onChangeGrade: (_, _, _) async {},

          reauthMethods: const {ProfileReauthMethod.password},
          onLinkGoogle: (_) async {},
          onLinkPassword: (_) async {},
          onDeleteAccount: (_, _) async {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liste görünümü'));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(find.text('Harita görünümü'));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Sonraki ada'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sonraki ada'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Kesir ve Ölçme Limanı'), findsOneWidget);
  });
}
