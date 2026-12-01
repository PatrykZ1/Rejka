import 'dart:io';

import 'package:boundingbox/app/router.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../test/helpers/media_test_helpers.dart'
    show addPlate, createMediaRouter, field;
import 'helpers.dart';

void main() {
  setUpIntegration();

  itest(
    'home -> drawer -> media list -> media details -> media edit -> media deletion',
    timeout: const Timeout(Duration(minutes: 2)),
    (tester) async {
      useBigScreen(tester);
      await freshUser(tester);
      await seedMedia(tester, ['journey.jpg']);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      router.go('/');
      await waitFor(tester, find.byIcon(Icons.menu));

      // menu -> media list
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Twoje media'));
      await waitFor(tester, find.text('journey.jpg'));

      // media list -> media details
      await tester.tap(find.text('journey.jpg'));
      await waitFor(tester, find.text('Edytuj dane pliku'));
      final id = int.parse(
        GoRouterState.of(
          tester.element(find.byType(MediaDetailScreen)),
        ).pathParameters['mediaId']!,
      );
      await waitForAnalysis(tester, id);

      // media detail -> media edit
      await tester.tap(find.text('Edytuj dane pliku'));
      await waitFor(tester, field('Nazwa pliku'));
      await tester.enterText(field('Nazwa pliku'), 'renamed');
      await tester.enterText(field('Komentarz'), 'edit');
      await addPlate(tester, 'wa 123-45');
      await tester.tap(find.text('Oceń'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zapisz zmiany'));

      await waitFor(tester, find.text('renamed.jpg'));
      expect(find.text('WA12345'), findsWidgets);
      expect(find.widgetWithText(Chip, '1'), findsWidgets);
      expect(find.text('edit'), findsWidgets);

      // media deletion -> empty media list
      await tester.tap(find.text('Usuń plik'));
      await waitFor(tester, find.textContaining('Brak wgranych mediów'));
    },
  );

  itest(
    'media list pagination: 11 files paginate to 2 pages',
    timeout: const Timeout(Duration(minutes: 2)),
    (tester) async {
      useBigScreen(tester);
      await freshUser(tester);
      await seedMedia(tester, [for (var i = 1; i <= 11; i++) 'p$i.jpg']);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      router.go('/media/contents');
      await waitFor(tester, find.text('Strona 1 z 2'));

      await tester.tap(find.byTooltip('Ostatnia strona'));
      await waitFor(tester, find.text('Strona 2 z 2'));

      await tester.tap(find.byTooltip('Pierwsza strona'));
      await waitFor(tester, find.text('Strona 1 z 2'));
    },
  );

  itest('file uploads to the backend', (tester) async {
    useBigScreen(tester);
    await freshUser(tester);

    final dir = Directory.systemTemp.createTempSync('it-upload');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/picked.jpg')..writeAsBytesSync(jpegBytes);

    final testRouter = createMediaRouter(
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
    addTearDown(testRouter.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
    await tester.tap(find.text('Open upload'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wybierz plik'));
    await tester.pumpAndSettle();
    expect(find.text('Wybrany plik: picked.jpg'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Upload comment');
    await tester.tap(find.text('Wyślij'));
    await waitFor(tester, find.text('Wgrano plik picked.jpg.'));

    testRouter.go('/media/contents');
    await waitFor(tester, find.text('picked.jpg'));
  });
}
