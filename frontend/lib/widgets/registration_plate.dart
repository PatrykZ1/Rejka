
import 'dart:math';

import 'package:flutter/material.dart';

class RegistrationPlate extends StatelessWidget {
  final String number;

  const RegistrationPlate(this.number, {super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 520 / 114,
      child: CustomPaint(
        painter: _PlatePainter(number),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  final String number;

  const _PlatePainter(this.number);

  static const _blue = Color(0xFF003399);
  static const _gold = Color(0xFFFFCC00);
  static const _black = Color(0xFF111111);

  // Wymiary tablicy w jednostkach 520 x 114.
  static const double _plateWidth = 520;
  static const double _plateHeight = 114;

  // Konfiguracja tekstu.
  static const String _fontFamily = 'Arklatrs';
  static const double _fontSize = 112;

  // Obszar przeznaczony na numer rejestracyjny.
  static const double _textLeft = 68;
  static const double _textRight = 505;

  // Szerokość pola przeznaczonego na hologram.
  static const double _stickerSlot = 42;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(
      size.width / _plateWidth,
      size.height / _plateHeight,
    );

    // Zewnętrzna czarna powierzchnia.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, _plateWidth, _plateHeight),
        const Radius.circular(8),
      ),
      Paint()..color = _black,
    );

    // Wewnętrzna biała powierzchnia.
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(2.5, 2.5, 515, 109),
      const Radius.circular(5.5),
    );

    canvas.drawRRect(
      inner,
      Paint()..color = Colors.white,
    );

    // Niebieski pas UE.
    canvas.save();
    canvas.clipRRect(inner);

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 41, 114),
      Paint()..color = _blue,
    );

    canvas.restore();

    // Gwiazdki Unii Europejskiej.
    for (var i = 0; i < 12; i++) {
      final angle = i * pi / 6;

      _star(
        canvas,
        Offset(
          21.75 + 11.5 * sin(angle),
          38 - 11.5 * cos(angle),
        ),
        3.4,
      );
    }

    // Oznaczenie kraju.
    _drawLabel(
      canvas,
      'PL',
      28,
      Colors.white,
      21.75,
      92,
    );

    // Numer rejestracyjny.
    _drawRegistrationNumber(canvas);

    canvas.restore();
  }

  /// Przygotowuje tekst do narysowania, korzystając z fontu Arklatrs.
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

  /// Określa miejsce podziału numeru na dwie części.
  int _findSplit(String value) {
    final firstDigit = value.indexOf(RegExp(r'\d'));

    // Przykład: W1A2345 -> W1 | A2345.
    if (firstDigit == 1) {
      return 2;
    }

    // Przykład: KR12345 -> KR | 12345.
    // Przykład: WPI12345 -> WPI | 12345.
    if (firstDigit > 1) {
      return firstDigit;
    }

    // W przypadku braku cyfr przyjmujemy trzy pierwsze znaki.
    if (firstDigit == -1) {
      return min(3, value.length);
    }

    return 0;
  }

  /// Rysuje numer, uwzględniając rzeczywistą szerokość znaków.
  void _drawRegistrationNumber(Canvas canvas) {
    final input = number.trim().toUpperCase();

    final normalized = input.replaceAll(
      RegExp(r'\s+'),
      '',
    );

    if (normalized.isEmpty) {
      return;
    }

    // Pozwalamy również samodzielnie wskazać podział spacją.
    final whitespace = RegExp(r'\s').firstMatch(input);

    final split = whitespace != null
        ? input.substring(0, whitespace.start).length
        : _findSplit(normalized);

    final hasGap = split > 0 && split < normalized.length;

    final prefix = hasGap
        ? normalized.substring(0, split)
        : normalized;

    final suffix = hasGap
        ? normalized.substring(split)
        : '';

    // Mierzymy rzeczywistą szerokość tekstu za pomocą fontu Arklatrs.
    final prefixPainter = _layoutText(prefix);

    final suffixPainter = suffix.isNotEmpty
        ? _layoutText(suffix)
        : null;

    final prefixWidth = prefixPainter.width;
    final suffixWidth = suffixPainter?.width ?? 0.0;

    final totalTextWidth = prefixWidth + suffixWidth;

    final availableWidth = _textRight - _textLeft;

    final stickerWidth = hasGap ? _stickerSlot : 0.0;

    // Dostępna szerokość dla samych znaków.
    final maxTextWidth = availableWidth - stickerWidth;

    // Pomniejszamy wyłącznie szerokość tekstu, jeżeli jest to konieczne.
    // Dzięki temu znaki nigdy nie wyjdą poza przeznaczone pole.
    final scaleX = totalTextWidth > maxTextWidth
        ? maxTextWidth / totalTextWidth
        : 1.0;

    final renderedTextWidth = totalTextWidth * scaleX;

    final completeWidth = renderedTextWidth + stickerWidth;

    // Cały numer jest centrowany na tablicy.
    var x = _textLeft + (availableWidth - completeWidth) / 2;

    // Pierwsza część numeru.
    _paintTextRun(
      canvas,
      prefixPainter,
      x,
      97,
      scaleX,
    );

    x += prefixWidth * scaleX;

    // Pole na hologram.
    if (hasGap) {
      _sticker(
        canvas,
        x + _stickerSlot / 2,
      );

      x += _stickerSlot;
    }

    // Druga część numeru.
    if (suffixPainter != null) {
      _paintTextRun(
        canvas,
        suffixPainter,
        x,
        97,
        scaleX,
      );
    }
  }

  /// Rysuje zmierzony fragment tekstu.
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

    painter.paint(
      canvas,
      Offset(0, -baselineOffset),
    );

    canvas.restore();
  }

  /// Rysuje tekst pomocniczy, np. oznaczenie PL.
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
      Offset(
        centerX - painter.width / 2,
        baseline - baselineOffset,
      ),
    );
  }

  /// Rysuje pięcioramienną gwiazdę.
  void _star(Canvas canvas, Offset center, double radius) {
    final path = Path();

    for (var i = 0; i < 10; i++) {
      final angle = -pi / 2 + i * pi / 5;

      final point = center +
          Offset(cos(angle), sin(angle)) *
              (i.isEven ? radius : radius * 0.382);

      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      path..close(),
      Paint()..color = _gold,
    );
  }

  /// Rysuje hologram na tablicy.
  void _sticker(Canvas canvas, double centerX) {
    final sticker = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, 57),
        width: 22,
        height: 30,
      ),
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

    canvas.drawRRect(
      sticker,
      Paint()..shader = shader,
    );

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
