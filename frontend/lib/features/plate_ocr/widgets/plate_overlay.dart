import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/tracked_plate.dart';

class PlateOverlay extends StatelessWidget {
  const PlateOverlay({
    super.key,
    required this.tracks,
    required this.detectionBoxes,
    required this.imageSize,
  });

  final List<TrackedPlate> tracks;
  final List<Rect> detectionBoxes;
  final Size imageSize;

  static const double _labelHeight = 28;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewSize = Size(constraints.maxWidth, constraints.maxHeight);
        final w = viewSize.width;
        final h = viewSize.height;
        return Stack(
          children: [
            for (final box in detectionBoxes)
              Positioned.fromRect(
                rect: _mapBox(box, viewSize),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white70, width: 2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            for (final track in tracks)
              _buildLabel(track, _mapBox(track.box, viewSize), w, h),
          ],
        );
      },
    );
  }

  Rect _mapBox(Rect box, Size viewSize) {
    final scale = math.max(
      viewSize.width / imageSize.width,
      viewSize.height / imageSize.height,
    );
    final renderedWidth = imageSize.width * scale;
    final renderedHeight = imageSize.height * scale;
    final offsetX = (viewSize.width - renderedWidth) / 2;
    final offsetY = (viewSize.height - renderedHeight) / 2;

    return Rect.fromLTRB(
      offsetX + box.left * renderedWidth,
      offsetY + box.top * renderedHeight,
      offsetX + box.right * renderedWidth,
      offsetY + box.bottom * renderedHeight,
    );
  }

  Widget _buildLabel(TrackedPlate track, Rect box, double w, double h) {
    return Positioned(
      left: box.left.clamp(0.0, w - 24),
      right: 0,
      top: (box.top - _labelHeight).clamp(0.0, h - _labelHeight),
      height: _labelHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: _PlateLabel(track: track),
      ),
    );
  }
}

class _PlateLabel extends StatelessWidget {
  const _PlateLabel({required this.track});

  final TrackedPlate track;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderRadius = BorderRadius.circular(6);
    final borderColor = track.selected
        ? scheme.primary
        : Colors.white.withValues(alpha: 0.65);

    return Semantics(
      button: track.hasText,
      label: track.hasText ? 'Skopiuj rejestrację ${track.text}' : null,
      child: Material(
        color: Colors.black.withValues(alpha: 0.88),
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: track.hasText ? () => _copyPlate(context, track.text) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: track.ocrInFlight
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.hasText ? track.text : 'SCAN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          fontFamily: track.hasText ? 'monospace' : null,
                        ),
                      ),
                      if (track.hasText) ...[
                        const SizedBox(width: 6),
                        const Tooltip(
                          message: 'Kliknij, aby skopiować',
                          child: Icon(
                            Icons.copy_rounded,
                            color: Colors.white70,
                            size: 14,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _copyPlate(BuildContext context, String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Copying a recognized plate failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Nie udało się skopiować numeru rejestracyjnego.'),
          ),
        );
      return;
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Skopiowano rejestrację $text do schowka.')),
      );
  }
}
