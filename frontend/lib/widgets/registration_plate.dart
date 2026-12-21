import 'dart:math';

import 'package:flutter/material.dart';

class RegistrationPlate extends StatelessWidget {
  final String number;

  const RegistrationPlate(this.number, {super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 520 / 114,
      child: CustomPaint(painter: _PlatePainter(number)),
    );
  }
}

class _PlatePainter extends CustomPainter {
  final String number;

  const _PlatePainter(this.number);

  static const _blue = Color(0xFF003399);
  static const _gold = Color(0xFFFFCC00);
  static const _black = Color(0xFF111111);

  static const double _plateWidth = 520;
  static const double _plateHeight = 114;

  static const String _fontFamily = 'Arklatrs';
  static const double _fontSize = 112;

  static const double _textLeft = 68;
  static const double _textRight = 505;

  static const double _stickerSlot = 42;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / _plateWidth, size.height / _plateHeight);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, _plateWidth, _plateHeight),
        const Radius.circular(8),
      ),
      Paint()..color = _black,
    );

    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(2.5, 2.5, 515, 109),
      const Radius.circular(5.5),
    );

    canvas.drawRRect(inner, Paint()..color = Colors.white);

    canvas.save();
    canvas.clipRRect(inner);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 41, 114), Paint()..color = _blue);
    canvas.restore();
    for (var i = 0; i < 12; i++) {
      final angle = i * pi / 6;
      _star(
        canvas,
        Offset(21.75 + 11.5 * sin(angle), 38 - 11.5 * cos(angle)),
        3.4,
      );
    }

    _drawLabel(canvas, 'PL', 28, Colors.white, 21.75, 92);

    _drawRegistrationNumber(canvas);

    canvas.restore();
  }

  TextPainter _layoutText(String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: _fontFamily,
          fontSize: _fontSize,
          fontWeight: FontWeight.normal,
          height: 1.0,
          color: _black,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    painter.layout();

    return painter;
  }

  int _findSplit(String value) {
    final firstDigit = value.indexOf(RegExp(r'\d'));

    if (firstDigit == 1) {
      return 2;
    }
    if (firstDigit > 1) {
      return firstDigit;
    }
    if (firstDigit == -1) {
      return min(3, value.length);
    }

    return 0;
  }

  void _drawRegistrationNumber(Canvas canvas) {
    final input = number.trim().toUpperCase();

    final normalized = input.replaceAll(RegExp(r'\s+'), '');

    if (normalized.isEmpty) {
      return;
    }

    final whitespace = RegExp(r'\s').firstMatch(input);
    final split = whitespace != null
        ? input.substring(0, whitespace.start).length
        : _findSplit(normalized);
    final hasGap = split > 0 && split < normalized.length;
    final prefix = hasGap ? normalized.substring(0, split) : normalized;
    final suffix = hasGap ? normalized.substring(split) : '';
    final prefixPainter = _layoutText(prefix);
    final suffixPainter = suffix.isNotEmpty ? _layoutText(suffix) : null;
    final prefixWidth = prefixPainter.width;
    final suffixWidth = suffixPainter?.width ?? 0.0;
    final totalTextWidth = prefixWidth + suffixWidth;
    final availableWidth = _textRight - _textLeft;
    final stickerWidth = hasGap ? _stickerSlot : 0.0;
    final maxTextWidth = availableWidth - stickerWidth;
    final scaleX = totalTextWidth > maxTextWidth
        ? maxTextWidth / totalTextWidth
        : 1.0;
    final renderedTextWidth = totalTextWidth * scaleX;
    final completeWidth = renderedTextWidth + stickerWidth;
    var x = _textLeft + (availableWidth - completeWidth) / 2;

    _paintTextRun(canvas, prefixPainter, x, 97, scaleX);
    x += prefixWidth * scaleX;

    if (hasGap) {
      _sticker(canvas, x + _stickerSlot / 2);
      x += _stickerSlot;
    }

    if (suffixPainter != null) {
      _paintTextRun(canvas, suffixPainter, x, 97, scaleX);
    }
  }

  void _paintTextRun(
    Canvas canvas,
    TextPainter painter,
    double x,
    double baseline,
    double scaleX,
  ) {
    final baselineOffset = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );

    canvas.save();

    canvas.translate(x, baseline);
    canvas.scale(scaleX, 1.0);

    painter.paint(canvas, Offset(0, -baselineOffset));

    canvas.restore();
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    double fontSize,
    Color color,
    double centerX,
    double baseline,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final baselineOffset = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );

    painter.paint(
      canvas,
      Offset(centerX - painter.width / 2, baseline - baselineOffset),
    );
  }

  void _star(Canvas canvas, Offset center, double radius) {
    final path = Path();

    for (var i = 0; i < 10; i++) {
      final angle = -pi / 2 + i * pi / 5;

      final point =
          center +
          Offset(cos(angle), sin(angle)) * (i.isEven ? radius : radius * 0.382);

      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(path..close(), Paint()..color = _gold);
  }

  void _sticker(Canvas canvas, double centerX) {
    final sticker = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(centerX, 57), width: 22, height: 30),
      const Radius.circular(2),
    );

    final shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFE8E8E8),
        Color(0xFFB9D7EA),
        Color(0xFFE9C9E9),
        Color(0xFFCFEBC9),
        Color(0xFFE8E8E8),
      ],
    ).createShader(sticker.outerRect);

    canvas.drawRRect(sticker, Paint()..shader = shader);

    canvas.drawRRect(
      sticker,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(_PlatePainter oldDelegate) {
    return oldDelegate.number != number;
  }
}
