import 'package:flutter/material.dart';

enum AdventureNoticeKind { info, success, warning, error }

class AdventureNotice extends StatelessWidget {
  const AdventureNotice({
    super.key,
    required this.message,
    this.title,
    this.kind = AdventureNoticeKind.info,
  });

  final String message;
  final String? title;
  final AdventureNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (icon, ink, background) = switch (kind) {
      AdventureNoticeKind.info => (
        Icons.info_outline_rounded,
        const Color(0xFF23576A),
        const Color(0xFFE6F4F7),
      ),
      AdventureNoticeKind.success => (
        Icons.check_circle_outline_rounded,
        const Color(0xFF215F48),
        const Color(0xFFE3F3E9),
      ),
      AdventureNoticeKind.warning => (
        Icons.flag_outlined,
        const Color(0xFF744714),
        const Color(0xFFFFF1D9),
      ),
      AdventureNoticeKind.error => (
        Icons.error_outline_rounded,
        const Color(0xFF8E3039),
        const Color(0xFFFCEBED),
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    Text(
                      title!,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: ink, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    message,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: ink,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmAdventureAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String backLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        icon: const Icon(Icons.flag_rounded, color: Color(0xFF744714)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(message),
        actionsOverflowButtonSpacing: 8,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(backLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;
