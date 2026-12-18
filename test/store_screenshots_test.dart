import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matematik/app/adventure_home.dart';
import 'package:matematik/app/student_profile.dart';
import 'package:matematik/app/adventure_theme.dart';
import 'package:matematik/features/learning/learning_repository.dart';

const _profile = StudentProfile(
  uid: 'store-preview',
  nickname: 'Kaşif',
  grade: 3,
  registrationStatus: 'active',
  consentComplianceState: 'verified',
);

void main() {
  testWidgets('Store home, profile and island screenshots', (tester) async {
    await tester.runAsync(() async {
      final configFile = File('.dart_tool/package_config.json').absolute;
      final config = jsonDecode(await configFile.readAsString()) as Map;
      final flutter = (config['packages'] as List).cast<Map>().singleWhere(
        (package) => package['name'] == 'flutter',
      );
      final packageRoot = Directory.fromUri(
        configFile.uri.resolve(flutter['rootUri'] as String),
      );
      final sdk = packageRoot.parent.parent;
      for (final entry in {
        'Roboto': 'Roboto-Regular.ttf',
        'MaterialIcons': 'MaterialIcons-Regular.otf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(
            File(
              '${sdk.path}/bin/cache/artifacts/material_fonts/${entry.value}',
            ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
          );
        await loader.load();
      }
      final nunito = FontLoader('Nunito')
        ..addFont(rootBundle.load('assets/fonts/Nunito.ttf'));
      await nunito.load();
    });
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const example = LearningOverview(
      bestStars: {
        'g3_numbers_l01': 3,
        'g3_numbers_l02': 2,
        'g3_numbers_l03': 2,
      },
      completedLevels: 3,
      totalLevels: 21,
      totalXp: 48,
      explorerLevel: 1,
      nextLevelId: 'g3_quantities_l01',
      levelTitles: {'g3_numbers_l04': 'Sayılar, tek-çift ve tahmin'},
      classPoints: 7,
      classRanking: (rank: 2, participants: 8),
    );

    for (final (suffix, resolution, scale, showIsland) in [
      ('iphone-1179x2556', const Size(1179, 2556), 3.0, true),
      ('ipad-2048x2732', const Size(2048, 2732), 2.0, false),
      ('android-1080x1920', const Size(1080, 1920), 3.0, true),
    ]) {
      tester.view.physicalSize = resolution;
      tester.view.devicePixelRatio = scale;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: adventureTheme(),
          home: AdventureHome(
            profile: _profile,
            onUpdateNickname: (_) async {},
            onChangeGrade: (_, _, _) async {},
            reauthMethods: const {ProfileReauthMethod.password},
            allowGoogleLink: false,
            onLinkGoogle: (_) async {},
            onLinkPassword: (_) async {},
            onDeleteAccount: (_, _) async {},
            onLogout: () async {},
            loadOverview: () async => example,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/home/adventure-archipelago-v2.png'),
          tester.element(find.byType(AdventureHome)),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('store/home-$suffix.png'),
      );
      await tester.tap(find.byTooltip('Kaşifim'));
      await tester.pumpAndSettle();
      expect(find.text('7 puan'), findsOneWidget);
      expect(find.text('2. sıradasın'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('store/profile-$suffix.png'),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      if (showIsland) {
        await tester.tap(find.text('Adayı keşfet'));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('store/island-$suffix.png'),
        );
      }
    }
  });
}
