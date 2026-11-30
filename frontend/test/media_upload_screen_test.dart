import 'dart:io';

import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;

import 'helpers/media_test_helpers.dart';

class FakeMediaUploadRequest extends Fake implements MediaUploadRequest {}

void main() {
  late MockApiMedia api;

  setUpAll(() {
    registerFallbackValue(FakeMediaUploadRequest());
  });

  setUp(() {
    api = MockApiMedia();
    ApiMedia.mockInstance = api;
  });

  tearDown(() {
    ApiMedia.mockInstance = null;
  });

  testWidgets('Selecting a file and submitting uploads it through the API', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('rejka-upload-test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File(p.join(directory.path, 'picked.jpg'))
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
    when(() => api.mediaUpload(any())).thenAnswer((_) async {});

    final router = createMediaRouter(
      initialLocation: '/',
      filePicker: () async =>
          MediaFileSelection(name: 'picked.jpg', path: file.path),
      homeBuilder: (context) => Scaffold(
        body: ElevatedButton(
          onPressed: () => context.push('/media/upload'),
          child: const Text('Open upload'),
        ),
      ),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Open upload'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wybierz plik'));
    await tester.pumpAndSettle();

    expect(find.text('Wybrany plik: picked.jpg'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Upload comment');
    await tester.tap(find.text('Wyślij'));
    await tester.pumpAndSettle();

    final request =
        verify(() => api.mediaUpload(captureAny())).captured.single
            as MediaUploadRequest;
    expect(request.filePath, file.path);
    expect(request.comment, 'Upload comment');
    expect(find.text('Open upload'), findsOneWidget);
    expect(find.text('Wgrano plik picked.jpg.'), findsOneWidget);
  });
}
