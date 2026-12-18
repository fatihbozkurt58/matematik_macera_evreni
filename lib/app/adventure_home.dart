import 'dart:math' as math;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'adventure_feedback.dart';
import 'privacy_policy.dart';
import 'student_profile.dart';
import 'firebase_dev_bootstrap.dart';
import '../features/learning/learning_page.dart';
import '../features/learning/learning_repository.dart';

/// Read-only curriculum catalog. Game access remains a server-side decision.
class AdventureIsland {
  const AdventureIsland(this.id, this.name, this.lessons);
  final String id;
  final String name;
  final List<String> lessons;
}

List<AdventureIsland> islandsForGrade(int grade) => switch (grade) {
  1 => const [
    AdventureIsland('g1_numbers', 'Sayılar Ormanı', [
      '20’ye kadar çokluk',
      'Karşılaştırma ve sıra',
      'Ritmik sayma ve örüntü',
    ]),
    AdventureIsland('g1_quantities', 'Ölçme Köyü', [
      'Uzunlukları karşılaştırma',
      'Aynı birimle ölçme',
      'Paralarımızı tanıma',
    ]),
    AdventureIsland('g1_operations', 'İşlem Vadisi', [
      'Birleştirme',
      'Ayırma',
      'Eşitlik ve ters ilişki',
    ]),
    AdventureIsland('g1_geometry', 'Şekiller Bahçesi', [
      'Konum ve yön',
      'Eş nesneleri bulma',
      'Şekilleri sınıflandırma',
    ]),
    AdventureIsland('g1_data', 'Veri Çayırı', [
      'Küçük verileri okuma',
      'Sıklıkları karşılaştırma',
      'Veriden karar verme',
    ]),
  ],
  2 => const [
    AdventureIsland('g2_numbers', 'Sayılar Şehri', [
      '100’e kadar sayılar',
      'Sayıları karşılaştırma',
      'Artışlı örüntü',
    ]),
    AdventureIsland('g2_quantities', 'Ölçme Pazarı', [
      'Bütün, yarım ve çeyrek',
      'Saat okuma',
      'Uzunlukları karşılaştırma',
    ]),
    AdventureIsland('g2_operations', 'İşlem Kalesi', [
      'Toplama ve çıkarma',
      'Eş gruplama',
      'Adil paylaşım',
    ]),
    AdventureIsland('g2_geometry', 'Geometri Parkı', [
      'Cisimlerin özellikleri',
      'Konum ve yön',
      'Şekillerin özellikleri',
    ]),
    AdventureIsland('g2_data', 'Veri İstasyonu', [
      'Verileri okuma',
      'Sıklıkları karşılaştırma',
      'Veriden karar verme',
    ]),
  ],
  3 => const [
    AdventureIsland('g3_numbers', 'Büyük Sayılar Vadisi', [
      '1000’e kadar sayılar',
      'Sayıları karşılaştırma',
      'Artışlı örüntü',
    ]),
    AdventureIsland('g3_quantities', 'Kesir ve Ölçme Limanı', [
      'Kesirde pay ve payda',
      'Analog saat',
      'Metre ve santimetre',
    ]),
    AdventureIsland('g3_operations', 'İşlemler Krallığı', [
      'Toplama ve çıkarma',
      'Eş gruplama',
      'Eşit paylaşım',
    ]),
    AdventureIsland('g3_geometry', 'Geometri Atölyesi', [
      'Cisimler ve yüzler',
      'Çokgenler',
      'Düşey simetri',
    ]),
    AdventureIsland('g3_data', 'Veri Köyü', [
      'Tablo ve grafik okuma',
      'Sıklıkları karşılaştırma',
      'Veriden karar verme',
    ]),
  ],
  4 => const [
    AdventureIsland('g4_numbers', 'Doğal Sayılar Ülkesi', [
      'Çok basamaklı sayılar',
      'Sayıları sıralama',
      'Sabit artışlı örüntü',
    ]),
    AdventureIsland('g4_operations', 'Dört İşlem Adası', [
      'Toplama',
      'Çarpma',
      'Bölme',
    ]),
    AdventureIsland('g4_fractions', 'Kesir Krallığı', [
      'Kesir modelleri',
      'Denk kesirler ve sıralama',
      'Eş paydalı işlemler',
    ]),
    AdventureIsland('g4_measurement', 'Ölçme Laboratuvarı', [
      'Metre ve santimetre',
      'Saat ve süre',
      'Karenin çevresi',
    ]),
    AdventureIsland('g4_geometry_data', 'Geometri ve Veri Kalesi', [
      'Kenar ve köşe',
      'Düşey simetri',
      'Sütun grafikleri',
    ]),
  ],
  5 => const [
    AdventureIsland('g5_geometry', 'Geometrik Şekiller Üssü', [
      'Doğru ve ışın',
      'Açı ölçme',
      'Çokgenler',
    ]),
    AdventureIsland('g5_numbers', 'Sayılar Akademisi', [
      'Çok basamaklı sayılar',
      'Doğal sayılarla işlem',
      'Kesrin gösterimleri',
    ]),
    AdventureIsland('g5_quantities', 'Geometrik Nicelikler Lab.', [
      'Çevre ve kenar',
      'Alan ve birim',
      'Kesirleri karşılaştırma',
    ]),
    AdventureIsland('g5_algebra', 'Cebirsel Düşünme Üssü', [
      'Eşitlik ilişkisi',
      'Örüntü kuralı',
      'Aritmetik algoritmalar',
    ]),
    AdventureIsland('g5_data_probability', 'Veri ve Olasılık Merkezi', [
      'Soru ve veri planı',
      'Veri yorumlarını sınama',
      'Olasılık spektrumu',
    ]),
  ],
  _ => throw ArgumentError.value(grade, 'grade'),
};

class AdventureHome extends StatefulWidget {
  const AdventureHome({
    super.key,
    required this.profile,
    required this.onUpdateNickname,
    required this.onChangeGrade,
    required this.onLinkGoogle,
    required this.onLinkPassword,
    required this.onDeleteAccount,
    required this.reauthMethods,
    required this.onLogout,
    this.loadOverview,
    this.learningApi,
    this.profileSheet,
    this.allowGoogleLink = true,
    this.busy = false,
    this.error,
  });
  final StudentProfile profile;
  final Future<void> Function(String) onUpdateNickname;
  final Future<void> Function(int, ProfileReauthMethod, String?) onChangeGrade;
  final Future<void> Function(String) onLinkGoogle;
  final Future<void> Function(String) onLinkPassword;
  final Future<void> Function(ProfileReauthMethod, String?) onDeleteAccount;
  final Set<ProfileReauthMethod> reauthMethods;
  final Future<void> Function() onLogout;
  final Future<LearningOverview> Function()? loadOverview;
  final LearningApi? learningApi;
  final WidgetBuilder? profileSheet;
  final bool allowGoogleLink;
  final bool busy;
  final String? error;

  @override
  State<AdventureHome> createState() => _AdventureHomeState();
}

class _AdventureHomeState extends State<AdventureHome> {
  static const ink = Color(0xFF203E4A);
  static const forest = Color(0xFF17785E);
  int selected = 0;
  bool listMode = false;
  LearningOverview? overview;
  int overviewEpoch = 0;
  final mapController = ScrollController();
  List<AdventureIsland> get islands => islandsForGrade(widget.profile.grade);

  @override
  void initState() {
    super.initState();
    refreshOverview();
  }

  Future<void> refreshOverview() async {
    final loader = widget.loadOverview;
    final epoch = ++overviewEpoch;
    if (!widget.profile.canEnterGame || loader == null) return;
    try {
      final value = await loader();
      if (!mounted || epoch != overviewEpoch || !widget.profile.canEnterGame) {
        return;
      }
      setState(() => overview = value);
    } catch (_) {
      if (mounted && epoch == overviewEpoch) setState(() => overview = null);
    }
  }

  List<({String id, String title})> lessonsForIsland(AdventureIsland island) =>
      [
        for (var i = 0; i < island.lessons.length; i++)
          (id: '${island.id}_l0${i + 1}', title: island.lessons[i]),
        for (final lesson
            in (overview?.levelTitles ?? const <String, String>{}).entries)
          if (lesson.key.startsWith('${island.id}_l'))
            (id: lesson.key, title: lesson.value),
      ];

  String islandProgress(AdventureIsland island) {
    final lessons = lessonsForIsland(island);
    final summary = '${lessons.length} bölüm';
    final current = overview;
    if (current == null) return summary;
    final completed = lessons
        .where((lesson) => (current.bestStars[lesson.id] ?? 0) >= 2)
        .length;
    return '$summary · $completed/${lessons.length} tamamlandı';
  }

  Future<void> openContinue() async {
    final levelId = overview?.activeSessionLevelId ?? overview?.nextLevelId;
    if (levelId == null || !widget.profile.canEnterGame) return;
    for (final lesson in islands.expand(lessonsForIsland)) {
      if (lesson.id == levelId) {
        await openLesson(lesson);
        return;
      }
    }
  }

  Future<void> openLesson(({String id, String title}) lesson) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LearningPage(
          levelId: lesson.id,
          title: lesson.title,
          repository:
              widget.learningApi ??
              LearningRepository(FirebaseDevBootstrap.app),
        ),
      ),
    );
    if (mounted) await refreshOverview();
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }

  void selectIsland(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      selected = index;
      listMode = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !mapController.hasClients) return;
      const ys = [.79, .60, .43, .27, .13];
      final position = mapController.position;
      final extent = position.maxScrollExtent;
      final total = extent + position.viewportDimension;
      final top = (total * ys[index] - position.viewportDimension / 2).clamp(
        0.0,
        extent,
      );
      if (MediaQuery.disableAnimationsOf(context)) {
        mapController.jumpTo(extent - top);
      } else {
        mapController.animateTo(
          extent - top,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void openRoute() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7FAF5),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: .72,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 4, 24, 16),
                child: Text(
                  'Adalarını keşfet',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: islands.length,
                  itemBuilder: (context, index) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    leading: Text(
                      '0${index + 1}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: forest,
                      ),
                    ),
                    title: Text(
                      islands[index].name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    trailing: Icon(
                      selected == index
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                      color: forest,
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      selectIsland(index);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AdventureHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.profile.grade != widget.profile.grade) {
      selected = 0;
    }
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.profile.grade != widget.profile.grade ||
        oldWidget.profile.canEnterGame != widget.profile.canEnterGame) {
      overview = null;
      refreshOverview();
    }
  }

  void openAccount() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7FAF5),
      builder:
          widget.profileSheet ??
          (sheetContext) => _AccountSheet(
            profile: widget.profile,
            overview: overview,
            onUpdateNickname: widget.onUpdateNickname,
            onChangeGrade: widget.onChangeGrade,
            onLinkGoogle: widget.onLinkGoogle,
            allowGoogleLink: widget.allowGoogleLink,
            onLinkPassword: widget.onLinkPassword,
            onDeleteAccount: widget.onDeleteAccount,
            reauthMethods: widget.reauthMethods,
            onLogout: widget.onLogout,
            busy: widget.busy,
          ),
    );
  }

  void openIsland(int index) {
    setState(() => selected = index);
    final island = islands[index];
    final lessons = lessonsForIsland(island);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7FAF5),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ADA ${index + 1} · ${widget.profile.grade}. SINIF',
                style: const TextStyle(
                  color: forest,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                island.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 24),
              for (var i = 0; i < lessons.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE4EDE2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: forest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                lessons[i].title,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed:
                                    widget.profile.canEnterGame &&
                                        (overview?.availableLevelIds?.contains(
                                              lessons[i].id,
                                            ) ??
                                            true)
                                    ? () {
                                        Navigator.pop(sheetContext);
                                        openLesson(lessons[i]);
                                      }
                                    : null,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      overview?.availableLevelIds?.contains(
                                                lessons[i].id,
                                              ) ==
                                              false
                                          ? Icons.lock_outline_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        (overview?.bestStars[lessons[i].id] ??
                                                    0) >=
                                                2
                                            ? 'Tekrar oyna'
                                            : overview?.availableLevelIds
                                                      ?.contains(
                                                        lessons[i].id,
                                                      ) ==
                                                  false
                                            ? 'Önceki bölümü tamamla'
                                            : 'Bölüme gir',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Haritaya dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F3),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFE4ECE1)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x10174234),
                    blurRadius: 20,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: duration,
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE5AB),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Text(
                          '${selected + 1}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: duration,
                          child: Column(
                            key: ValueKey(selected),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                islands[selected].name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.2,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                islandProgress(islands[selected]),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF658077),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (overview?.activeSessionLevelId != null ||
                          overview?.nextLevelId != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: TextButton(
                            onPressed: openContinue,
                            child: Text(
                              overview?.activeSessionLevelId == null
                                  ? 'Başla'
                                  : 'Devam et',
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => openIsland(selected),
                    style: FilledButton.styleFrom(
                      backgroundColor: forest,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Image.asset(
                              'assets/branding/app-icon-master.png',
                              width: 24,
                              height: 24,
                              excludeFromSemantics: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Flexible(
                            child: Text(
                              'Adayı keşfet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.asset(
                            'assets/branding/app-icon-master.png',
                            width: 34,
                            height: 34,
                            excludeFromSemantics: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Merhaba, ${widget.profile.nickname}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Kaşifim',
                          onPressed: widget.busy ? null : openAccount,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFFFE7C9),
                            foregroundColor: const Color(0xFF876032),
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.face_rounded, size: 26),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            const Text(
                              'Haydi keşfe!',
                              style: TextStyle(
                                fontSize: 23,
                                height: 1.2,
                                fontWeight: FontWeight.w900,
                                color: ink,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE1EFE1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${widget.profile.grade}. sınıf',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: forest,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: openRoute,
                              icon: const Icon(Icons.route_rounded, size: 18),
                              label: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Keşif rotan',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(Icons.expand_more_rounded, size: 18),
                                ],
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: forest,
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFFDDE9DE),
                                ),
                                minimumSize: const Size(48, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                setState(() => listMode = !listMode);
                              },
                              icon: Icon(
                                listMode
                                    ? Icons.map_outlined
                                    : Icons.format_list_bulleted_rounded,
                                size: 19,
                              ),
                              label: Text(
                                listMode ? 'Harita görünümü' : 'Liste görünümü',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: forest,
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ],
                        ),
                        if (widget.error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: AdventureNotice(
                              message: widget.error!,
                              kind: AdventureNoticeKind.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverLayoutBuilder(
                  builder: (context, sliverConstraints) {
                    final mapHeight = math.max(
                      180.0,
                      sliverConstraints.viewportMainAxisExtent -
                          sliverConstraints.precedingScrollExtent -
                          30,
                    );
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                      sliver: SliverToBoxAdapter(
                        child: listMode
                            ? _islandList()
                            : _mapCanvas(reduced, mapHeight),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _islandList() => Column(
    key: const ValueKey('island-list'),
    children: [
      for (var i = 0; i < islands.length; i++)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Material(
            color: selected == i ? const Color(0xFFE3F1E5) : Colors.white,
            borderRadius: BorderRadius.circular(23),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(23),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              leading: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected == i
                      ? const Color(0xFFFFDF91)
                      : const Color(0xFFF0F5ED),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
              ),
              title: Text(
                islands[i].name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              subtitle: Text(
                islandProgress(islands[i]),
                style: const TextStyle(fontSize: 12, color: Color(0xFF658077)),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: forest),
              onTap: () => openIsland(i),
            ),
          ),
        ),
    ],
  );

  Widget _mapCanvas(bool reduced, double viewportHeight) => LayoutBuilder(
    key: const ValueKey('adventure-map-viewport'),
    builder: (context, constraints) {
      final height = math.max(constraints.maxWidth * 1.5, viewportHeight);
      const positions = [
        Offset(.32, .79),
        Offset(.74, .60),
        Offset(.30, .43),
        Offset(.74, .27),
        Offset(.32, .13),
      ];
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: reduced ? Duration.zero : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - value)),
            child: child,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: SizedBox(
            height: viewportHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onHorizontalDragEnd: (details) {
                      final speed = details.primaryVelocity ?? 0;
                      if (speed.abs() < 150) return;
                      final next = (selected + (speed < 0 ? 1 : -1)).clamp(
                        0,
                        islands.length - 1,
                      );
                      if (next != selected) selectIsland(next);
                    },
                    child: SingleChildScrollView(
                      controller: mapController,
                      reverse: true,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        height: height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ExcludeSemantics(
                                child: Image.asset(
                                  'assets/home/adventure-archipelago-v2.png',
                                  fit: BoxFit.fill,
                                ),
                              ),
                            ),
                            for (var i = 0; i < positions.length; i++)
                              Positioned(
                                left:
                                    constraints.maxWidth * positions[i].dx - 27,
                                top: height * positions[i].dy - 27,
                                child: Semantics(
                                  label: '${i + 1}. ada, ${islands[i].name}',
                                  button: true,
                                  selected: selected == i,
                                  child: ExcludeSemantics(
                                    child: Tooltip(
                                      message: islands[i].name,
                                      child: AnimatedScale(
                                        scale: selected == i ? 1.08 : 1,
                                        duration: reduced
                                            ? Duration.zero
                                            : const Duration(milliseconds: 260),
                                        curve: Curves.easeOutBack,
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              24,
                                            ),
                                            onTap: () => selectIsland(i),
                                            child: AnimatedContainer(
                                              duration: reduced
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 220,
                                                    ),
                                              width: 54,
                                              height: 54,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: selected == i
                                                    ? const Color(0xFFFFDE88)
                                                    : Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(22),
                                                border: Border.all(
                                                  color: selected == i
                                                      ? const Color(0xFFFFF0BC)
                                                      : const Color(0xFFF0F8EE),
                                                  width: 3,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        (selected == i
                                                                ? const Color(
                                                                    0xFFB88930,
                                                                  )
                                                                : const Color(
                                                                    0xFF6E9A83,
                                                                  ))
                                                            .withValues(
                                                              alpha: .30,
                                                            ),
                                                    blurRadius: 0,
                                                    offset: const Offset(0, 5),
                                                  ),
                                                  const BoxShadow(
                                                    color: Color(0x15174234),
                                                    blurRadius: 16,
                                                    offset: Offset(0, 8),
                                                  ),
                                                ],
                                              ),
                                              child: Text(
                                                '${i + 1}',
                                                style: const TextStyle(
                                                  fontSize: 21,
                                                  fontWeight: FontWeight.w900,
                                                  color: ink,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Önceki ada',
                        onPressed: selected == 0
                            ? null
                            : () => selectIsland(selected - 1),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: forest,
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 22),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Sonraki ada',
                        onPressed: selected == islands.length - 1
                            ? null
                            : () => selectIsland(selected + 1),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: forest,
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 22),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ClassScoreCard extends StatelessWidget {
  const _ClassScoreCard({
    required this.grade,
    required this.overview,
    this.showDetails = false,
  });

  final int grade;
  final LearningOverview overview;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final position = overview.classRanking;
    final rank = position?.rank;
    const brown = Color(0xFF60401E);
    const gold = Color(0xFFFFE4A5);
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5DE),
        border: Border.all(color: const Color(0xFFF2DEAE)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 19,
                backgroundColor: gold,
                foregroundColor: brown,
                child: Icon(Icons.star_rounded, size: 25),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Yıldızların · $grade. sınıf',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: brown,
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _scoreBadge(context, '${overview.classPoints} puan', gold, brown),
              if (rank != null)
                _scoreBadge(
                  context,
                  '$rank. sıradasın',
                  const Color(0xFFDDF0E2),
                  const Color(0xFF235943),
                ),
            ],
          ),
          if (rank != null ||
              position != null && overview.classPoints == 0 ||
              showDetails) ...[
            const SizedBox(height: 8),
            if (rank != null)
              Text(
                '${position!.participants} kaşif arasında',
                style: theme.textTheme.bodySmall?.copyWith(color: brown),
              )
            else if (position != null && overview.classPoints == 0)
              Text(
                'İlk yıldızını kazan, sıralamaya katıl!',
                style: theme.textTheme.bodySmall?.copyWith(color: brown),
              ),
            if (showDetails) ...[
              const SizedBox(height: 4),
              Text(
                'Her bölümdeki en iyi yıldızların puanını oluşturur. Her yıldız 1 puan!',
                style: theme.textTheme.bodySmall?.copyWith(color: brown),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _scoreBadge(
    BuildContext context,
    String label,
    Color fill,
    Color ink,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: ink,
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({
    required this.profile,
    required this.overview,
    required this.onUpdateNickname,
    required this.onChangeGrade,
    required this.onLinkGoogle,
    required this.allowGoogleLink,
    required this.onLinkPassword,
    required this.onDeleteAccount,
    required this.reauthMethods,
    required this.onLogout,
    required this.busy,
  });

  final StudentProfile profile;
  final LearningOverview? overview;
  final Future<void> Function(String) onUpdateNickname;
  final Future<void> Function(int, ProfileReauthMethod, String?) onChangeGrade;
  final Future<void> Function(String) onLinkGoogle;
  final bool allowGoogleLink;
  final Future<void> Function(String) onLinkPassword;
  final Future<void> Function(ProfileReauthMethod, String?) onDeleteAccount;
  final Set<ProfileReauthMethod> reauthMethods;
  final Future<void> Function() onLogout;
  final bool busy;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  final formKey = GlobalKey<FormState>();
  late final nickname = TextEditingController(text: widget.profile.nickname);
  final password = TextEditingController();
  final linkSecret = TextEditingController();
  final linkConfirmation = TextEditingController();
  final deleteConfirmation = TextEditingController();
  final deletePassword = TextEditingController();
  late int selectedGrade = widget.profile.grade;
  bool editingGrade = false;
  bool editingLink = false;
  bool editingDeletion = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    nickname.dispose();
    password.dispose();
    linkSecret.dispose();
    linkConfirmation.dispose();
    deleteConfirmation.dispose();
    deletePassword.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onUpdateNickname(nickname.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (cause) {
      if (!mounted) return;
      setState(() {
        error = cause is FirebaseFunctionsException && cause.code == 'aborted'
            ? 'Profil başka bir cihazda değişti. Yeniden açıp deneyin.'
            : 'Takma ad kaydedilemedi. Yeniden deneyin.';
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> saveGrade(ProfileReauthMethod method) async {
    if (selectedGrade == widget.profile.grade || saving) return;
    if (method == ProfileReauthMethod.password && password.text.isEmpty) {
      setState(() => error = 'Şifre girin.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onChangeGrade(
        selectedGrade,
        method,
        method == ProfileReauthMethod.password ? password.text : null,
      );
      if (mounted) Navigator.pop(context);
    } catch (cause) {
      if (!mounted) return;
      if (cause is ProfileReauthenticationCancelled) return;
      setState(() {
        error = switch (cause) {
          FirebaseFunctionsException(code: 'aborted') =>
            'Profil başka bir cihazda değişti. Yeniden açıp deneyin.',
          FirebaseFunctionsException(code: 'failed-precondition') =>
            'Açık oyun oturumunu bitirip yeniden deneyin.',
          FirebaseAuthException() => 'Kimlik doğrulanamadı. Yeniden deneyin.',
          _ => 'Sınıf kaydedilemedi. Yeniden deneyin.',
        };
      });
    } finally {
      password.clear();
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> saveLink() async {
    if (saving) return;
    final hasPassword = widget.reauthMethods.contains(
      ProfileReauthMethod.password,
    );
    if (linkSecret.text.isEmpty) {
      setState(() => error = 'Şifre girin.');
      return;
    }
    if (!hasPassword &&
        (linkSecret.text.length < 8 ||
            linkSecret.text != linkConfirmation.text)) {
      setState(() => error = 'Yeni şifreleri eşleştirin (en az 8 karakter).');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (hasPassword) {
        await widget.onLinkGoogle(linkSecret.text);
      } else {
        await widget.onLinkPassword(linkSecret.text);
      }
      if (mounted) Navigator.pop(context);
    } catch (cause) {
      if (!mounted) return;
      if (cause is ProfileReauthenticationCancelled) return;
      setState(() {
        error = cause is FirebaseAuthException
            ? 'Hesap doğrulanamadı veya sağlayıcı başka bir hesaba bağlı.'
            : 'Hesap bağlanamadı. Yeniden deneyin.';
      });
    } finally {
      linkSecret.clear();
      linkConfirmation.clear();
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> deleteAccount(ProfileReauthMethod method) async {
    if (saving || deleteConfirmation.text.trim() != 'SİL') return;
    if (method == ProfileReauthMethod.password && deletePassword.text.isEmpty) {
      setState(() => error = 'Şifre girin.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onDeleteAccount(
        method,
        method == ProfileReauthMethod.password ? deletePassword.text : null,
      );
      if (mounted) Navigator.pop(context);
    } catch (cause) {
      if (!mounted) return;
      if (cause is ProfileReauthenticationCancelled) return;
      setState(() {
        error = cause is FirebaseAuthException
            ? 'Kimlik doğrulanamadı. Yeniden deneyin.'
            : 'Hesap silinemedi. Yeniden deneyin.';
      });
    } finally {
      deletePassword.clear();
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kaşifim',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF203E4A),
                ),
              ),
              if (widget.overview?.classPoints != null) ...[
                const SizedBox(height: 14),
                _ClassScoreCard(
                  grade: widget.profile.grade,
                  overview: widget.overview!,
                  showDetails: true,
                ),
              ],
              const SizedBox(height: 20),
              TextFormField(
                controller: nickname,
                textInputAction: TextInputAction.done,
                inputFormatters: [LengthLimitingTextInputFormatter(20)],
                decoration: const InputDecoration(labelText: 'Takma adın'),
                onChanged: (_) => setState(() => error = null),
                onFieldSubmitted: (_) {
                  if (!saving &&
                      nickname.text.trim() != widget.profile.nickname) {
                    save();
                  }
                },
                validator: (value) =>
                    RegExp(
                      r'^[a-zA-ZÇĞİÖŞÜçğıöşü][a-zA-ZÇĞİÖŞÜçğıöşü0-9_]{2,19}$',
                    ).hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Geçerli bir takma ad girin.',
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.profile.grade}. sınıf',
                style: const TextStyle(fontSize: 15, color: Color(0xFF526E61)),
              ),
              if (widget.reauthMethods.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: saving || widget.busy
                      ? null
                      : () => setState(() {
                          editingGrade = !editingGrade;
                          error = null;
                        }),
                  child: const Text('Sınıfı değiştir'),
                ),
              ],
              if (editingGrade) ...[
                DropdownButtonFormField<int>(
                  initialValue: selectedGrade,
                  decoration: const InputDecoration(labelText: 'Sınıf'),
                  items: [
                    for (var grade = 1; grade <= 5; grade++)
                      DropdownMenuItem(
                        value: grade,
                        child: Text('$grade. sınıf'),
                      ),
                  ],
                  onChanged: saving
                      ? null
                      : (value) => setState(() => selectedGrade = value!),
                ),
                if (widget.reauthMethods.contains(
                  ProfileReauthMethod.password,
                )) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Şifre'),
                    onChanged: (_) => setState(() => error = null),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        saving ||
                            widget.busy ||
                            selectedGrade == widget.profile.grade
                        ? null
                        : () => saveGrade(ProfileReauthMethod.password),
                    child: const Text('Şifreyle doğrula ve kaydet'),
                  ),
                ],
                if (widget.reauthMethods.contains(
                  ProfileReauthMethod.google,
                )) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed:
                        saving ||
                            widget.busy ||
                            selectedGrade == widget.profile.grade
                        ? null
                        : () => saveGrade(ProfileReauthMethod.google),
                    child: const Text('Google ile doğrula ve kaydet'),
                  ),
                ],
              ],
              if (widget.reauthMethods.length == 1 &&
                  (widget.allowGoogleLink ||
                      !widget.reauthMethods.contains(
                        ProfileReauthMethod.password,
                      ))) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: saving || widget.busy
                      ? null
                      : () => setState(() {
                          editingLink = !editingLink;
                          editingGrade = false;
                          error = null;
                        }),
                  child: Text(
                    widget.reauthMethods.contains(ProfileReauthMethod.password)
                        ? 'Google hesabı bağla'
                        : 'Şifre ekle',
                  ),
                ),
              ],
              if (editingLink) ...[
                TextField(
                  controller: linkSecret,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText:
                        widget.reauthMethods.contains(
                          ProfileReauthMethod.password,
                        )
                        ? 'Mevcut şifre'
                        : 'Yeni şifre',
                  ),
                  onChanged: (_) => setState(() => error = null),
                ),
                if (!widget.reauthMethods.contains(
                  ProfileReauthMethod.password,
                )) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: linkConfirmation,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Yeni şifre tekrar',
                    ),
                    onChanged: (_) => setState(() => error = null),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: saving || widget.busy ? null : saveLink,
                  child: const Text('Hesabı bağla'),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: saving || widget.busy
                    ? null
                    : () => setState(() {
                        editingDeletion = !editingDeletion;
                        editingGrade = false;
                        editingLink = false;
                        error = null;
                      }),
                child: const Text('Hesabımı sil'),
              ),
              const SizedBox(height: 8),
              const PrivacyPolicyButton(),
              if (editingDeletion) ...[
                const Text('Hesap ve kayıtlar kalıcı olarak silinir.'),
                const SizedBox(height: 12),
                TextField(
                  controller: deleteConfirmation,
                  decoration: const InputDecoration(labelText: 'SİL yazın'),
                  onChanged: (_) => setState(() => error = null),
                ),
                if (widget.reauthMethods.contains(
                  ProfileReauthMethod.password,
                )) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: deletePassword,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Şifre'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        saving ||
                            widget.busy ||
                            deleteConfirmation.text.trim() != 'SİL'
                        ? null
                        : () => deleteAccount(ProfileReauthMethod.password),
                    child: const Text('Şifreyle doğrula ve sil'),
                  ),
                ],
                if (widget.reauthMethods.contains(
                  ProfileReauthMethod.google,
                )) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed:
                        saving ||
                            widget.busy ||
                            deleteConfirmation.text.trim() != 'SİL'
                        ? null
                        : () => deleteAccount(ProfileReauthMethod.google),
                    child: const Text('Google ile doğrula ve sil'),
                  ),
                ],
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                AdventureNotice(
                  message: error!,
                  kind: AdventureNoticeKind.error,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed:
                    saving ||
                        widget.busy ||
                        nickname.text.trim() == widget.profile.nickname
                    ? null
                    : save,
                child: const Text('Takma adı kaydet'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: saving || widget.busy
                    ? null
                    : () {
                        Navigator.pop(context);
                        widget.onLogout();
                      },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Çıkış yap'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
