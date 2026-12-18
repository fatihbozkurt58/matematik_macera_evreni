import 'dart:math' as math;

import 'package:flutter/material.dart';

class QuestionIllustration extends StatelessWidget {
  const QuestionIllustration({super.key, required this.data});

  final Map data;

  @override
  Widget build(BuildContext context) {
    final values = (data['values'] as List)
        .map((value) => value.toString())
        .toList();
    final labels = (data['labels'] as List? ?? []).cast<String>();
    final colors = Theme.of(context).colorScheme;
    final kind = data['kind'] as String;
    final numbers = values.map(int.tryParse).toList();
    final faded = data['faded'] == true;

    final (String description, Widget graphic) = switch (kind) {
      'flags' => (
        'Soldan sağa ${values.join(', ')} bayraklar',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          children: [
            for (final (index, value) in values.indexed)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.flag_rounded,
                    size: 40,
                    color: [
                      Colors.blue.shade700,
                      Colors.amber.shade800,
                      Colors.green.shade700,
                    ][index],
                  ),
                  Text(value),
                ],
              ),
          ],
        ),
      ),
      'bars' => (
        [
          for (final (index, value) in values.indexed)
            '${labels[index]}: $value',
        ].join(', '),
        _chart(labels, numbers.cast<int>()),
      ),
      'groups' => (
        [
          for (final (index, value) in values.indexed)
            '${labels.isEmpty ? '${index + 1}. grup' : labels[index]}: $value',
        ].join(', '),
        Column(
          children: [
            for (final (index, count) in numbers.cast<int>().indexed)
              Padding(
                padding: const EdgeInsets.all(6),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    if (labels.isNotEmpty) Text(labels[index]),
                    for (var i = 0; i < count; i++)
                      Icon(
                        Icons.stars_rounded,
                        color: faded && index > 0
                            ? colors.outline
                            : [colors.primary, colors.tertiary][index % 2],
                        size: 24,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      'fraction' => (
        '${values.first} eş parçalı şerit. Renkli gruplar: ${values.skip(1).join(', ')}',
        _fractionBar(
          numbers.first!,
          numbers.skip(1).cast<int>().toList(),
          colors,
          faded: faded,
        ),
      ),
      'fractionCompare' => (
        [for (final value in values) '$value eş parçadan biri boyalı']
            .join(', '),
        Column(
          children: [
            for (final parts in numbers.cast<int>()) ...[
              _fractionBar(parts, const [1], colors),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
      'grid' => (
        '${values[0]} sütun ve ${values[1]} satırdan oluşan birim kareler',
        Center(
          child: SizedBox(
            height: 130,
            child: AspectRatio(
              aspectRatio: numbers[0]! / numbers[1]!,
              child: CustomPaint(
                painter: _GridPainter(numbers[0]!, numbers[1]!, colors.primary),
              ),
            ),
          ),
        ),
      ),
      'angle' => (
        '${values.first} derecelik açı',
        SizedBox(
          height: 118,
          width: 180,
          child: CustomPaint(
            painter: _AnglePainter(numbers.first!, colors.primary),
          ),
        ),
      ),
      _ => ('', const SizedBox.shrink()),
    };
    return Semantics(
      label: description,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: colors.surfaceContainerLow,
        ),
        child: Center(child: graphic),
      ),
    );
  }

  Widget _chart(List<String> labels, List<int> values) {
    final peak = values.reduce(math.max);
    return Column(
      children: [
        for (final (index, value) in values.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(flex: 2, child: Text(labels[index])),
                Expanded(
                  flex: 3,
                  child: LinearProgressIndicator(
                    value: value / peak,
                    minHeight: 14,
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$value'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _fractionBar(
    int parts,
    List<int> filled,
    ColorScheme colors, {
    bool faded = false,
  }) {
    final shaded = <Color>[
      for (final (index, count) in filled.indexed)
        for (var i = 0; i < count; i++)
          if (faded && index > 0)
            colors.outlineVariant
          else if (index.isEven)
            colors.primary
          else
            colors.tertiary,
    ];
    return Row(
      children: [
        for (var i = 0; i < parts; i++)
          Expanded(
            child: Container(
              height: 28,
              margin: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                color: i < shaded.length ? shaded[i] : colors.surface,
                border: Border.all(color: colors.outline),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.columns, this.rows, this.color);
  final int columns;
  final int rows;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: .12),
    );
    for (var column = 0; column <= columns; column++) {
      final x = column * size.width / columns;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var row = 0; row <= rows; row++) {
      final y = row * size.height / rows;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.columns != columns || old.rows != rows || old.color != color;
}

class _AnglePainter extends CustomPainter {
  const _AnglePainter(this.degrees, this.color);
  final int degrees;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * .38, size.height * .86);
    final length = size.shortestSide * .73;
    final radians = degrees * math.pi / 180;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawLine(origin, origin + Offset(length, 0), paint);
    canvas.drawLine(
      origin,
      origin + Offset(length * math.cos(radians), -length * math.sin(radians)),
      paint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: origin, radius: length * .37),
      -radians,
      radians,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_AnglePainter old) =>
      old.degrees != degrees || old.color != color;
}
