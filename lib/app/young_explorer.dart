import 'package:flutter/material.dart';

import '../features/learning/local_learning.dart';
import '../features/learning/student_ranking.dart';
import 'adventure_feedback.dart';
import 'adventure_home.dart';
import 'privacy_policy.dart';
import 'student_profile.dart';

class YoungExplorer extends StatefulWidget {
  const YoungExplorer({super.key});

  @override
  State<YoungExplorer> createState() => _YoungExplorerState();
}

class _YoungExplorerState extends State<YoungExplorer> {
  final learning = LocalLearning();
  bool loading = true;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await learning.restore();
    } catch (_) {
      error = 'Kaşif profilini açamadık.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> save(String name, int grade) async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await learning.saveProfile(name, grade);
    } catch (_) {
      if (mounted) setState(() => error = 'Profil kaydedilemedi. Tekrar dene.');
      rethrow;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = learning.nickname;
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Nunito'),
      ),
      child: Builder(
        builder: (context) {
          if (loading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (name != null) {
            return AdventureHome(
              profile: StudentProfile(
                uid: 'local-explorer',
                nickname: name,
                grade: learning.grade!,
                registrationStatus: 'active',
                consentComplianceState: 'unverified',
              ),
              onUpdateNickname: (_) async {},
              onChangeGrade: (_, _, _) async {},
              onLinkGoogle: (_) async {},
              onLinkPassword: (_) async {},
              onDeleteAccount: (_, _) async {},
              onLogout: () async {},
              reauthMethods: const {},
              allowGoogleLink: false,
              learningApi: learning,
              loadOverview: learning.overview,
              profileSheet: (_) => _ExplorerSheet(
                learning: learning,
                onSave: save,
                onErase: () async {
                  await learning.erase();
                  if (mounted) setState(() => error = null);
                },
              ),
            );
          }
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: Image.asset(
                            'assets/home/adventure-archipelago-v2.png',
                            height: 145,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Matematik Macera Evreni',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Kaşifini seç, sınıfını işaretle ve adaları keşfet.',
                        ),
                        const SizedBox(height: 20),
                        if (error != null) ...[
                          AdventureNotice(
                            message: error!,
                            kind: AdventureNoticeKind.error,
                          ),
                          if (error == 'Kaşif profilini açamadık.')
                            TextButton(
                              onPressed: restore,
                              child: const Text('Tekrar dene'),
                            ),
                        ],
                        if (error != 'Kaşif profilini açamadık.')
                          _ExplorerChoices(
                            busy: saving,
                            label: 'Maceraya başla',
                            onSubmit: (name, grade) async {
                              try {
                                await save(name, grade);
                              } catch (_) {}
                            },
                          ),
                        const SizedBox(height: 12),
                        const Center(child: PrivacyPolicyButton()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExplorerChoices extends StatefulWidget {
  const _ExplorerChoices({
    this.nickname,
    this.grade,
    required this.busy,
    required this.label,
    required this.onSubmit,
  });
  final String? nickname;
  final int? grade;
  final bool busy;
  final String label;
  final Future<void> Function(String, int) onSubmit;

  @override
  State<_ExplorerChoices> createState() => _ExplorerChoicesState();
}

class _ExplorerChoicesState extends State<_ExplorerChoices> {
  late String? name = widget.nickname;
  late int? grade = widget.grade;
  static const icons = [
    Icons.terrain,
    Icons.waves,
    Icons.cloud_outlined,
    Icons.star_outline_rounded,
    Icons.air_rounded,
    Icons.park_outlined,
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Takma adın', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (index, choice) in LocalLearning.names.indexed)
            ChoiceChip(
              avatar: Icon(icons[index], size: 18),
              label: Text(choice),
              selected: choice == name,
              onSelected: widget.busy
                  ? null
                  : (_) => setState(() => name = choice),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text('Sınıfın', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (var level = 1; level <= 5; level++)
            ChoiceChip(
              label: Text('$level. sınıf'),
              selected: level == grade,
              onSelected: widget.busy
                  ? null
                  : (_) => setState(() => grade = level),
            ),
        ],
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: widget.busy || name == null || grade == null
            ? null
            : () => widget.onSubmit(name!, grade!),
        icon: const Icon(Icons.explore_outlined),
        label: Text(widget.label),
      ),
    ],
  );
}

class _ExplorerSheet extends StatefulWidget {
  const _ExplorerSheet({
    required this.learning,
    required this.onSave,
    required this.onErase,
  });
  final LocalLearning learning;
  final Future<void> Function(String, int) onSave;
  final Future<void> Function() onErase;

  @override
  State<_ExplorerSheet> createState() => _ExplorerSheetState();
}

class _ExplorerSheetState extends State<_ExplorerSheet> {
  bool busy = false;
  String? error;

  Future<void> update(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'İşlemi tamamlayamadık. Tekrar dene.';
        });
      }
    }
  }

  Future<void> erase() async {
    final confirmed = await confirmAdventureAction(
      context,
      title: 'Profil silinsin mi?',
      message:
          'Yıldızların, bölüm ilerlemen ve varsa sıralama kaydın silinecek.',
      confirmLabel: 'Profili sil',
      backLabel: 'Vazgeç',
    );
    if (confirmed && mounted && !busy) await update(widget.onErase);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Kaşifim', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          FutureBuilder(
            future: widget.learning.overview(),
            builder: (context, snapshot) => ListTile(
              tileColor: const Color(0xFFFFF0CB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              leading: const Icon(Icons.stars_rounded),
              title: Text('${snapshot.data?.classPoints ?? 0} puan'),
              subtitle: const Text('Her yıldız 1 puan.'),
            ),
          ),
          const SizedBox(height: 20),
          if (StudentRanking.configured) ...[
            Text(
              'Sınıf sıralaması',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (widget.learning.ranking == null) ...[
              const Text(
                'Katılırsan sınıf düzeyin ve sıralama etkinliklerindeki cevapların rastgele bir profil kimliğiyle işlenir. Takma adın cihazında kalır.',
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => update(widget.learning.joinRanking),
                child: const Text('Sıralamaya katıl'),
              ),
            ] else ...[
              FutureBuilder(
                future: widget.learning.rankingPosition(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Sıralamayı şu an göremiyoruz.');
                  }
                  final data = snapshot.data;
                  if (data == null) return const LinearProgressIndicator();
                  final rank = data['rank'];
                  return Text(
                    rank == null
                        ? 'Puan kazanmak için bir etkinlik tamamla.'
                        : '${data['points']} sıralama puanı · $rank. sıra · ${data['participants']} kaşif',
                  );
                },
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => update(widget.learning.leaveRanking),
                child: const Text('Sıralamadan ayrıl'),
              ),
            ],
            const SizedBox(height: 16),
          ],
          _ExplorerChoices(
            nickname: widget.learning.nickname,
            grade: widget.learning.grade,
            busy: busy,
            label: 'Profilimi kaydet',
            onSubmit: (name, grade) => update(() => widget.onSave(name, grade)),
          ),
          const SizedBox(height: 12),
          if (error != null)
            AdventureNotice(message: error!, kind: AdventureNoticeKind.error),
          const PrivacyPolicyButton(),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : erase,
            child: const Text('Profilimi sil'),
          ),
        ],
      ),
    ),
  );
}
