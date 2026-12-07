import 'dart:io';

import 'package:boundingbox/api/api_account.dart';
import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/app/router.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../test/helpers/media_test_helpers.dart'
    show addPlate, createMediaRouter, field;
import 'helpers.dart';

void main() {
  setUpIntegration();

  itest('map tile cache can resolve the test cache directory', (tester) async {
    final cacheDirectory = await const MethodChannel(
      'plugins.flutter.io/path_provider',
    ).invokeMethod<String>('getApplicationCacheDirectory');

    expect(cacheDirectory, Directory.systemTemp.path);
  });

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

  itest(
    'edit is saved on the server and the form is filled again from it',
    timeout: const Timeout(Duration(minutes: 2)),
    (tester) async {
      useBigScreen(tester);
      await freshUser(tester);
      await seedMedia(tester, ['edit.jpg']);

      await startApp(tester, '/media/contents');
      final id = await openMedia(tester, 'edit.jpg');
      await waitForAnalysis(tester, id);

      await tester.tap(find.text('Edytuj dane pliku'));
      await waitFor(tester, field('Nazwa pliku'));
      await tester.enterText(field('Nazwa pliku'), '  passat  ');
      await tester.enterText(
        field('Komentarz'),
        '  mój passat robi we wsi szum  ',
      );
      await tester.enterText(field('Szerokość'), '21');
      await tester.enterText(field('Długość'), '37');
      await addPlate(tester, 'p1 werko');
      await tester.tap(find.text('Oceń').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zapisz zmiany'));
      await waitFor(tester, find.text('passat.jpg'));

      // what the backend really stored
      final saved = (await fetchMedia(tester, id))!;
      expect(saved.fileName, 'passat.jpg');
      expect(saved.comment, 'mój passat robi we wsi szum');
      expect(saved.latitude, closeTo(21, 1e-2));
      expect(saved.longitude, closeTo(37, 1e-2));
      expect(saved.registrations, containsAll(['P1WERKO']));
      expect(saved.ratings.map((r) => r.rating).toList(), [1]);

      // the form is filled from the server data
      await tester.tap(find.text('Edytuj dane pliku'));
      await waitFor(tester, field('Nazwa pliku'));
      expect(find.text('passat.jpg'), findsWidgets);
      expect(find.text('mój passat robi we wsi szum'), findsWidgets);
      expect(find.text('P1WERKO'), findsWidgets);
    },
  );

  itest(
    'another user cannot see, open or delete my files',
    timeout: const Timeout(Duration(minutes: 2)),
    (tester) async {
      useBigScreen(tester);
      final owner = await freshUser(tester);
      await seedMedia(tester, ['private.jpg']);
      await startApp(tester, '/media/contents');
      final id = await openMedia(tester, 'private.jpg');

      // a different user logs in (tokens are replaced)
      await freshUser(tester);

      // the list of the other user is empty
      await startApp(tester, '/media/contents');
      await waitFor(tester, find.textContaining('Brak wgranych mediów'));
      expect(find.text('private.jpg'), findsNothing);

      // opening the file by its id shows an error instead of the file
      await startApp(tester, '/media/contents/$id');
      await waitUntil(
        tester,
        () =>
            find
                .text('Nie znaleziono szukanego pliku.')
                .evaluate()
                .isNotEmpty ||
            find.text('Błąd przy wczytywaniu danych.').evaluate().isNotEmpty,
        what: 'error message instead of the foreign file',
      );
      expect(find.text('private.jpg'), findsNothing);
      expect(find.text('Edytuj dane pliku'), findsNothing);

      // deleting it through the API must not work
      await tester.runAsync(() async {
        try {
          await ApiMedia().deleteMedia(id);
        } catch (_) {}
      });

      // the owner still has the file
      await real(
        tester,
        () => ApiAccount().login(email: owner, password: password),
      );
      expect((await fetchMedia(tester, id))?.fileName, 'private.jpg');
    },
  );
}
