import 'package:boundingbox/features/plate_ocr/widgets/plate_result_card.dart';
import 'package:boundingbox/features/plate_ocr/widgets/plate_overlay.dart';
import 'package:boundingbox/features/plate_ocr/models/tracked_plate.dart';
import 'package:boundingbox/features/plate_ocr/services/plate_pipeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PlateOverlay places the OCR label above its detection box', (
    WidgetTester tester,
  ) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final track = TrackedPlate(
      id: 1,
      box: const Rect.fromLTWH(0.2, 0.3, 0.4, 0.15),
      confidence: 0.95,
      text: 'BI2137X',
      region: 'BI',
      serial: '',
      reading: false,
      lastSeen: DateTime.now(),
      ocrInFlight: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: 200,
              child: PlateOverlay(
                tracks: [track],
                detectionBoxes: [track.box],
                imageSize: const Size(200, 200),
              ),
            ),
          ),
        ),
      ),
    );

    final labelPosition = tester.getTopLeft(find.text('BI2137X'));
    expect(labelPosition.dy, lessThan(60));
    expect(find.byType(DecoratedBox), findsOneWidget);
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);

    await tester.tap(find.text('BI2137X'));
    await tester.pumpAndSettle();

    expect(copiedText, 'BI2137X');
    expect(
      find.text('Skopiowano rejestrację BI2137X do schowka.'),
      findsOneWidget,
    );
  });

  testWidgets('PlateResultCard renders plate text and handles clear action', (
    WidgetTester tester,
  ) async {
    bool cleared = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlateResultCard(
            plateText: 'BI2137X',
            region: 'BI',
            tracks: const [],
            pipelineState: PlatePipelineState.idle,
            onClear: () {
              cleared = true;
            },
          ),
        ),
      ),
    );

    expect(find.text('BI2137X'), findsOneWidget);
    expect(find.text('Region: BI - Tablica odczytana'), findsOneWidget);

    await tester.tap(find.byType(IconButton));
    await tester.pump();

    expect(cleared, isTrue);
  });
}
