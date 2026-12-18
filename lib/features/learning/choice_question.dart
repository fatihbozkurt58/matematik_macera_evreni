import 'package:flutter/material.dart';

import '../../app/adventure_feedback.dart';

/// Public question data only. Answer keys stay on the server.
class ChoiceQuestion {
  const ChoiceQuestion({
    required this.id,
    required this.prompt,
    required this.options,
  });

  final String id;
  final String prompt;
  final List<ChoiceOption> options;
}

class ChoiceOption {
  const ChoiceOption(this.id, this.label);
  final String id;
  final String label;
}

/// Displays one choice question and sends the first answer to the caller.
/// The caller must use an authoritative server result before moving on.
class ChoiceQuestionCard extends StatefulWidget {
  const ChoiceQuestionCard({
    super.key,
    required this.question,
    required this.onSubmit,
  });

  final ChoiceQuestion question;
  final Future<void> Function(String questionId, String optionId) onSubmit;

  @override
  State<ChoiceQuestionCard> createState() => _ChoiceQuestionCardState();
}

class _ChoiceQuestionCardState extends State<ChoiceQuestionCard> {
  String? selected;
  bool submitting = false;
  bool submitted = false;
  String? error;

  @override
  void didUpdateWidget(covariant ChoiceQuestionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.id != widget.question.id) {
      selected = null;
      submitting = false;
      submitted = false;
      error = null;
    }
  }

  Future<void> submit() async {
    if (selected == null || submitting || submitted) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      await widget.onSubmit(widget.question.id, selected!);
      if (mounted) setState(() => submitted = true);
    } catch (_) {
      if (mounted) setState(() => error = 'Yanıt gönderilemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = submitting || submitted;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.question.prompt,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          for (final option in widget.question.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                selected: selected == option.id,
                child: OutlinedButton(
                  onPressed: locked
                      ? null
                      : () => setState(() => selected = option.id),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: selected == option.id
                        ? const Color(0xFFE1EFE1)
                        : null,
                  ),
                  child: Text(option.label),
                ),
              ),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdventureNotice(
                message: error!,
                kind: AdventureNoticeKind.error,
              ),
            ),
          FilledButton(
            onPressed: selected == null || locked ? null : submit,
            child: Text(
              submitting
                  ? 'Gönderiliyor…'
                  : submitted
                  ? 'Yanıt gönderildi'
                  : 'Cevabı kontrol et',
            ),
          ),
        ],
      ),
    );
  }
}
