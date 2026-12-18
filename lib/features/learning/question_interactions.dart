import 'package:flutter/material.dart';

class QuestionPairs extends StatelessWidget {
  const QuestionPairs({
    super.key,
    required this.sources,
    required this.targets,
    required this.assignments,
    required this.selectedSource,
    required this.enabled,
    required this.draggable,
    required this.onPick,
    required this.onPair,
  });

  final Map<String, String> sources;
  final Map<String, String> targets;
  final Map<String, String> assignments;
  final String? selectedSource;
  final bool enabled;
  final bool draggable;
  final ValueChanged<String> onPick;
  final void Function(String source, String target) onPair;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in sources.entries)
              if (draggable && enabled)
                LongPressDraggable<String>(
                  data: item.key,
                  feedback: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(16),
                    color: colors.primaryContainer,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(item.value),
                      ),
                    ),
                  ),
                  child: sourceButton(item, colors),
                )
              else
                sourceButton(item, colors),
          ],
        ),
        const SizedBox(height: 16),
        for (final target in targets.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DragTarget<String>(
              onWillAcceptWithDetails: (details) =>
                  enabled && draggable && sources.containsKey(details.data),
              onAcceptWithDetails: (details) =>
                  onPair(details.data, target.key),
              builder: (context, candidates, rejected) {
                final labels = assignments.entries
                    .where((pair) => pair.value == target.key)
                    .map((pair) => sources[pair.key]!)
                    .join(' · ');
                return OutlinedButton(
                  onPressed: enabled && selectedSource != null
                      ? () => onPair(selectedSource!, target.key)
                      : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: candidates.isNotEmpty
                        ? colors.primaryContainer
                        : null,
                    disabledBackgroundColor: colors.surfaceContainerLow,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Text(target.value),
                        if (labels.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            labels,
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget sourceButton(MapEntry<String, String> item, ColorScheme colors) {
    final selected = selectedSource == item.key;
    return Semantics(
      selected: selected,
      child: OutlinedButton.icon(
        onPressed: enabled ? () => onPick(item.key) : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: selected ? colors.primaryContainer : null,
        ),
        icon: Icon(
          assignments.containsKey(item.key)
              ? Icons.check_circle_outline_rounded
              : draggable
              ? Icons.drag_indicator_rounded
              : Icons.touch_app_outlined,
          size: 18,
        ),
        label: Text(item.value),
      ),
    );
  }
}

class QuestionHotspots extends StatelessWidget {
  const QuestionHotspots({
    super.key,
    required this.regions,
    required this.selected,
    required this.onToggle,
    this.picture,
  });

  final List<Map<String, dynamic>> regions;
  final Set<String> selected;
  final ValueChanged<String>? onToggle;
  final Widget? picture;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final image = picture;
    final bounds = <Rect?>[
      for (final region in regions) normalizedBounds(region['coordinates']),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (image != null) ...[
          AspectRatio(
            aspectRatio: 800 / 450,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                fit: StackFit.expand,
                children: [
                  image,
                  for (var i = 0; i < regions.length; i++)
                    if (bounds[i] case final Rect rect)
                      Positioned(
                        left: rect.left * constraints.maxWidth,
                        top: rect.top * constraints.maxHeight,
                        width: rect.width * constraints.maxWidth,
                        height: rect.height * constraints.maxHeight,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            excludeFromSemantics: true,
                            borderRadius: BorderRadius.circular(12),
                            onTap: onToggle == null
                                ? null
                                : () => onToggle!(regions[i]['id'] as String),
                            child: selected.contains(regions[i]['id'])
                                ? DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.primary.withValues(
                                        alpha: .12,
                                      ),
                                      border: Border.all(
                                        color: colors.primary,
                                        width: 2,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final region in regions)
              FilterChip(
                label: Text((region['label'] ?? region['id']).toString()),
                selected: selected.contains(region['id']),
                onSelected: onToggle == null
                    ? null
                    : (_) => onToggle!(region['id'] as String),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ],
        ),
      ],
    );
  }

  Rect? normalizedBounds(Object? coordinates) {
    if (coordinates is! List ||
        coordinates.length != 4 ||
        coordinates.any((value) => value is! num)) {
      return null;
    }
    final [left, top, width, height] = coordinates
        .map((value) => (value as num).toDouble())
        .toList();
    if (left < 0 ||
        top < 0 ||
        width <= 0 ||
        height <= 0 ||
        left + width > 1.001 ||
        top + height > 1.001) {
      return null;
    }
    return Rect.fromLTWH(left, top, width, height);
  }
}
