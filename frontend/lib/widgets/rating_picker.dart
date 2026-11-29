import 'dart:math';

import 'package:flutter/material.dart';

const _count = 10;
const _step = 2 * pi / _count;

Future<int?> pickRating(BuildContext context, String title, {int? current}) {
  final size = (MediaQuery.sizeOf(context).height * 0.35)
      .clamp(120.0, 240.0)
      .toDouble();
  final center = Offset(size / 2, size / 2);
  var angle = -((current ?? 1) - 1) * _step;
  int selected() => ((-angle / _step).round() % _count) + 1;

  return showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialog) {
        final theme = Theme.of(context);
        final s = selected();
        double at(int k) => -pi / 2 + (k - 1) * _step + angle;

        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_drop_down, size: 32),
              GestureDetector(
                onPanUpdate: (d) {
                  final a = (d.localPosition - center).direction;
                  final b = (d.localPosition - d.delta - center).direction;
                  setDialog(() => angle += (a - b + pi) % (2 * pi) - pi);
                },
                onPanEnd: (_) =>
                    setDialog(() => angle = -(selected() - 1) * _step),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.secondaryContainer,
                        ),
                      ),
                      Text('$s', style: TextStyle(fontSize: size / 5)),
                      for (var k = 1; k <= _count; k++)
                        Align(
                          alignment: Alignment(
                            0.8 * cos(at(k)),
                            0.8 * sin(at(k)),
                          ),
                          child: Text(
                            '$k',
                            style: TextStyle(
                              fontSize: size / 11,
                              fontWeight: k == s ? FontWeight.bold : null,
                              color: k == s ? theme.colorScheme.primary : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            if (current != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 0),
                child: const Text('Usuń ocenę'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Anuluj'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, s),
              child: const Text('OK'),
            ),
          ],
        );
      },
    ),
  );
}
