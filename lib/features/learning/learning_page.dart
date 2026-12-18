import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/adventure_feedback.dart';
import 'learning_repository.dart';
import 'question_illustration.dart';
import 'question_interactions.dart';

class LearningPage extends StatefulWidget {
  const LearningPage({
    super.key,
    required this.levelId,
    required this.title,
    required this.repository,
  });
  final String levelId;
  final String title;
  final LearningApi repository;

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage> {
  LearningSession? session;
  int index = 0;
  bool busy = true;
  String? error;
  ActiveLearningSession? activeConflict;
  Map<String, dynamic>? feedback;
  Map<String, dynamic>? result;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({String? sessionToCancel}) async {
    setState(() {
      busy = true;
      error = null;
      activeConflict = null;
    });
    try {
      if (sessionToCancel != null) {
        await widget.repository.cancel(sessionToCancel);
        if (!mounted) return;
      }
      final loaded = await widget.repository.startOrResume(widget.levelId);
      if (!mounted) return;
      setState(() {
        session = loaded;
        index = loaded.answered.length;
        busy = false;
      });
    } catch (cause) {
      if (mounted) {
        setState(() {
          if (cause is ActiveLearningSession) {
            activeConflict = cause;
          } else {
            error = _message(cause);
          }
          busy = false;
        });
      }
    }
  }

  Future<void> switchSession(ActiveLearningSession conflict) async {
    final confirmed = await confirmAdventureAction(
      context,
      title: 'Açık bölümü bırak?',
      message: 'Yarım kalan denemen sona erecek.',
      confirmLabel: 'Bırak ve bu bölümü aç',
      backLabel: 'Vazgeç',
    );
    if (confirmed && mounted && activeConflict == conflict && !busy) {
      await load(sessionToCancel: conflict.sessionId);
    }
  }

  Future<void> submit(Map<String, Object> answer) async {
    final current = session!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.repository.submit(
        current.id,
        current.questions[index]['id'] as String,
        answer,
      );
      if (mounted) {
        setState(() {
          feedback = response;
          busy = false;
        });
      }
    } catch (cause) {
      if (mounted) {
        setState(() {
          error = _message(cause);
          busy = false;
        });
      }
    }
  }

  Future<void> finish() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.repository.complete(session!.id);
      if (mounted) {
        setState(() {
          result = response;
          busy = false;
        });
      }
    } catch (cause) {
      if (mounted) {
        setState(() {
          error = _message(cause);
          busy = false;
        });
      }
    }
  }

  Future<void> cancel() async {
    final current = session;
    if (current == null || busy) return;
    final confirmed = await confirmAdventureAction(
      context,
      title: 'Bölümü bırak?',
      message: 'Yarım kalan denemen sona erecek.',
      confirmLabel: 'Bırak',
      backLabel: 'Devam et',
    );
    if (!confirmed || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.repository.cancel(current.id);
      if (mounted) Navigator.pop(context);
    } catch (cause) {
      if (mounted) {
        setState(() {
          error = _message(cause);
          busy = false;
        });
      }
    }
  }

  String _message(Object cause) {
    if (cause is FirebaseFunctionsException) {
      switch (cause.code) {
        case 'unauthenticated':
          return 'Oturum doğrulanamadı. Uygulamayı kapatıp yeniden aç.';
        case 'resource-exhausted':
          return 'Çok hızlı denedik. Biraz bekleyip yeniden dene.';
        case 'unavailable':
        case 'deadline-exceeded':
          return 'Bağlantı kesildi. İnternetini kontrol edip tekrar dene.';
      }
    }
    final value = cause.toString();
    if (value.contains('INVALID_LEVEL')) {
      return 'Bu bölüm sınıfında bulunamadı. Haritaya dön.';
    }
    if (value.contains('SESSION_EXPIRED') ||
        value.contains('SESSION_NOT_ACTIVE')) {
      return 'Bu deneme sona erdi. Haritadan yeniden başlayabilirsin.';
    }
    if (value.contains('GAME_ACCESS_NOT_READY')) {
      return 'Bu bölüm henüz hesabında açılmadı.';
    }
    if (value.contains('LEVEL_LOCKED')) return 'Önce önceki bölümü tamamla.';
    if (value.contains('CONTENT_NOT_READY')) {
      return 'Sorular şu anda hazır değil.';
    }
    if (value.contains('SESSION_ACTIVE')) return 'Açık bölümü tamamla.';
    return 'İşlem tamamlanamadı. Tekrar dene.';
  }

  @override
  Widget build(BuildContext context) {
    final current = session;
    final conflict = activeConflict;
    final Widget content;
    if (current == null) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy) const CircularProgressIndicator(),
          if (error != null) ...[
            AdventureNotice(
              title: 'Bölüm açılamadı',
              message: error!,
              kind: AdventureNoticeKind.error,
            ),
            const SizedBox(height: 12),
          ],
          if (conflict != null) ...[
            const AdventureNotice(
              title: 'Bir bölüm yarım kaldı',
              message: 'Haritadan devam edebilir ya da bu bölüme geçebilirsin.',
              kind: AdventureNoticeKind.warning,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => switchSession(conflict),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Bu bölümü aç'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Haritaya dön'),
            ),
          ] else if (!busy)
            TextButton(
              onPressed: () => load(),
              child: const Text('Tekrar dene'),
            ),
        ],
      );
    } else if (result != null) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4D9),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: const Color(0xFFF3DDAA)),
            ),
            child: Column(
              children: [
                Text(
                  'Bölümü bitirdin!',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF60401E),
                  ),
                ),
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    children: [
                      for (var star = 0; star < 3; star++)
                        Icon(
                          star < (result!['stars'] as int)
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: const Color(0xFF946018),
                          size: 43,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${result!['stars']} yıldız',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${result!['correctCount']}/${current.questions.length} doğru',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          if (result!['rankingUpdated'] == false)
            const Text('Yıldızların kaydedildi. Bu tur sıralamaya eklenemedi.'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Haritaya dön'),
          ),
        ],
      );
    } else if (index >= current.questions.length) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AdventureNotice(
            title: 'Dört soruyu tamamladın!',
            message: 'Kaç yıldız kazandığını görmeye hazır mısın?',
            kind: AdventureNoticeKind.success,
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            AdventureNotice(message: error!, kind: AdventureNoticeKind.error),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : finish,
            child: const Text('Sonucu gör'),
          ),
        ],
      );
    } else {
      final question = current.questions[index];
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Soru ${index + 1} / ${current.questions.length}',
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Semantics(
                  label: 'Bölüm ilerlemesi',
                  child: LinearProgressIndicator(
                    value:
                        (index + (feedback == null ? 0 : 1)) /
                        current.questions.length,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _QuestionForm(
              key: ValueKey(question['id']),
              question: question,
              enabled: !busy && feedback == null,
              onSubmit: submit,
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            AdventureNotice(message: error!, kind: AdventureNoticeKind.error),
          ],
          if (feedback != null) ...[
            Flexible(
              child: SingleChildScrollView(
                child: AdventureNotice(
                  title: feedback!['correct'] == true
                      ? 'Harika!'
                      : 'Birlikte öğreniyoruz.',
                  message:
                      feedback!['explanation'] as String? ??
                      (feedback!['correct'] == true
                          ? 'Doğru cevap!'
                          : 'Sonraki soruya geçebilirsin.'),
                  kind: feedback!['correct'] == true
                      ? AdventureNoticeKind.success
                      : AdventureNoticeKind.info,
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => setState(() {
                index++;
                feedback = null;
                error = null;
              }),
              child: Text(
                index + 1 == current.questions.length
                    ? 'Sonuca geç'
                    : 'Sonraki soru',
              ),
            ),
          ],
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (session != null && result == null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: busy ? null : cancel,
                child: const Text('Bırak'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child:
                  current == null ||
                      result != null ||
                      index >= current.questions.length
                  ? SingleChildScrollView(child: content)
                  : content,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionForm extends StatefulWidget {
  const _QuestionForm({
    super.key,
    required this.question,
    required this.enabled,
    required this.onSubmit,
  });
  final Map<String, dynamic> question;
  final bool enabled;
  final Future<void> Function(Map<String, Object>) onSubmit;
  @override
  State<_QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends State<_QuestionForm> {
  String? selected;
  final selectedIds = <String>{};
  final assignments = <String, String>{};
  String? selectedSource;
  final input = TextEditingController();
  List<String>? ordering;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Map<String, Object>? answer() {
    final p = Map<String, dynamic>.from(widget.question['payload'] as Map);
    switch (widget.question['type']) {
      case 'multipleChoice':
      case 'visualChoice':
        return selected == null ? null : {'optionId': selected!};
      case 'trueFalse':
        return selected == null ? null : {'value': selected == 'true'};
      case 'ordering':
        return {'orderedItemIds': ordering!};
      case 'matching':
        return assignments.length != (p['left'] as List).length
            ? null
            : {
                'pairs': assignments.entries
                    .map((item) => {'leftId': item.key, 'rightId': item.value})
                    .toList(),
              };
      case 'numericInput':
        final value = num.tryParse(input.text.trim().replaceAll(',', '.'));
        return value == null || !value.isFinite ? null : {'value': value};
      case 'fillBlank':
        return input.text.trim().isEmpty
            ? null
            : {
                'valuesByBlank': {p['blankId'] as String: input.text.trim()},
              };
      case 'dragDrop':
        return assignments.length != (p['draggables'] as List).length
            ? null
            : {
                'placements': assignments.entries
                    .map((item) => {'itemId': item.key, 'targetId': item.value})
                    .toList(),
              };
      case 'multiSelect':
        return selectedIds.length < (p['minSelections'] as int) ||
                selectedIds.length > (p['maxSelections'] as int)
            ? null
            : {'optionIds': selectedIds.toList()};
      case 'hotspot':
        return selectedIds.isEmpty ? null : {'regionIds': selectedIds.toList()};
      default:
        return null;
    }
  }

  Widget choices(List options, {bool multiple = false}) => Column(
    children: [
      for (final raw in options.cast<Map>())
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            selected: multiple
                ? selectedIds.contains(raw['id'])
                : selected == raw['id'],
            child: OutlinedButton(
              onPressed: !widget.enabled
                  ? null
                  : () => setState(() {
                      final id = raw['id'] as String;
                      if (multiple) {
                        if (selectedIds.contains(id)) {
                          selectedIds.remove(id);
                        } else if (selectedIds.length <
                            (widget.question['payload']['maxSelections']
                                as int)) {
                          selectedIds.add(id);
                        }
                      } else {
                        selected = id;
                      }
                    }),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor:
                    (multiple
                        ? selectedIds.contains(raw['id'])
                        : selected == raw['id'])
                    ? const Color(0xFFE1EFE1)
                    : null,
              ),
              child: Text((raw['text'] ?? raw['id']).toString()),
            ),
          ),
        ),
    ],
  );

  Map<String, String> optionLabels(List items) => {
    for (final raw in items.cast<Map>())
      raw['id'] as String: raw['text'] as String,
  };

  void reorder(int from, int to) {
    setState(() {
      final item = ordering!.removeAt(from);
      ordering!.insert(to, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final p = Map<String, dynamic>.from(q['payload'] as Map);
    final type = q['type'] as String;
    final Widget? picture = q['assetId'] is String
        ? SvgPicture.asset(
            (q['assetBundlePath'] as String?) ??
                "assets/questions/2026.10.2/${q['assetId']}.svg",
            semanticsLabel: (q['assetAltText'] ?? '').toString(),
            fit: BoxFit.contain,
          )
        : null;
    ordering ??= type == 'ordering'
        ? (p['items'] as List)
              .map((item) => (item as Map)['id'] as String)
              .toList()
        : null;
    final items = type == 'ordering'
        ? {
            for (final raw in p['items'] as List)
              (raw as Map)['id'] as String: raw['text'].toString(),
          }
        : <String, String>{};
    return ListView(
      children: [
        Text(
          q['prompt'] as String,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          q['instruction'] as String,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 18),
        if (picture != null && type != 'hotspot') ...[
          SizedBox(height: 210, child: picture),
          const SizedBox(height: 16),
        ],
        if (p['illustration'] case final Map data)
          QuestionIllustration(data: data),
        if (type == 'multipleChoice' || type == 'visualChoice')
          choices(p['options'] as List),
        if (type == 'trueFalse') ...[
          Text(p['statement'] as String),
          choices(const [
            {'id': 'true', 'text': 'Doğru'},
            {'id': 'false', 'text': 'Yanlış'},
          ]),
        ],
        if (p['template'] case final String template
            when type == 'fillBlank') ...[
          Text(template),
          const SizedBox(height: 12),
        ],
        if (type == 'multiSelect')
          choices(p['options'] as List, multiple: true),
        if (type == 'hotspot')
          QuestionHotspots(
            regions: (p['regions'] as List)
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList(),
            selected: selectedIds,
            picture: picture,
            onToggle: !widget.enabled
                ? null
                : (id) => setState(() {
                    if (selectedIds.remove(id)) return;
                    if (picture == null) selectedIds.clear();
                    selectedIds.add(id);
                  }),
          ),
        if (type == 'ordering')
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: ordering!.length,
            onReorderItem: reorder,
            itemBuilder: (context, i) => ListTile(
              key: ValueKey(ordering![i]),
              title: Text(items[ordering![i]]!),
              leading: widget.enabled
                  ? ReorderableDragStartListener(
                      index: i,
                      child: const Icon(Icons.drag_indicator_rounded),
                    )
                  : null,
              trailing: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Yukarı taşı',
                    onPressed: widget.enabled && i > 0
                        ? () => reorder(i, i - 1)
                        : null,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Aşağı taşı',
                    onPressed: widget.enabled && i < ordering!.length - 1
                        ? () => reorder(i, i + 1)
                        : null,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                ],
              ),
            ),
          ),
        if (type == 'matching' || type == 'dragDrop')
          QuestionPairs(
            sources: optionLabels(
              p[type == 'matching' ? 'left' : 'draggables'] as List,
            ),
            targets: optionLabels(
              p[type == 'matching' ? 'right' : 'targets'] as List,
            ),
            assignments: assignments,
            selectedSource: selectedSource,
            enabled: widget.enabled,
            draggable: type == 'dragDrop',
            onPick: (id) => setState(
              () => selectedSource = selectedSource == id ? null : id,
            ),
            onPair: (source, target) => setState(() {
              assignments[source] = target;
              selectedSource = null;
            }),
          ),
        if (type == 'numericInput' || type == 'fillBlank')
          TextField(
            controller: input,
            enabled: widget.enabled,
            keyboardType: type == 'numericInput'
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            decoration: InputDecoration(
              labelText: type == 'numericInput' ? 'Cevabın' : 'Boşluğu doldur',
              border: const OutlineInputBorder(),
              suffixText: p['unit']?.toString(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: widget.enabled && answer() != null
              ? () => widget.onSubmit(answer()!)
              : null,
          child: const Text('Cevabı kontrol et'),
        ),
      ],
    );
  }
}
