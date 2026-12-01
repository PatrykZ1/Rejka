import 'dart:async';

import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/media_test_helpers.dart';

void main() {
  setUpMediaTests();

  group('List', () {
    testWidgets('after file removal list updated without removed file', (
        tester,
        ) async {
      when(() => api.deleteMedia(42)).thenAnswer((_) async {});
      await open(tester);
      await tapText(tester, 'camera.jpg');

      stubMediaPages(api, {1: mediaPage([])});
      await tapText(tester, 'Usuń plik');

      expect(find.textContaining('Brak wgranych mediów'), findsOneWidget);
      expect(find.byTooltip('Następna strona'), findsNothing);
    });

    testWidgets('pagination buttons are locked on the first and last pages', (
        tester,
        ) async {
      stubMediaPages(api, {
        1: mediaPage([mediaResponse()], totalPages: 2),
        2: mediaPage(
          [mediaResponse(id: 43, fileName: 'second.jpg')],
          page: 2,
          totalPages: 2,
        ),
      });
      await open(tester);

      List<bool> enabled() => [
        for (final i in [
          Icons.first_page,
          Icons.chevron_left,
          Icons.chevron_right,
          Icons.last_page,
        ])
          tester
              .widget<IconButton>(find.widgetWithIcon(IconButton, i))
              .onPressed !=
              null,
      ];

      expect(find.text('Strona 1 z 2'), findsOneWidget);
      expect(enabled(), [false, false, true, true]);

      await tester.tap(find.byTooltip('Ostatnia strona'));
      await tester.pumpAndSettle();
      expect(find.text('Strona 2 z 2'), findsOneWidget);
      expect(enabled(), [true, true, false, false]);
    });

    testWidgets('paginated jumps call API with appropriate page number', (
        tester,
        ) async {
      stubMediaPages(api, {
        for (var p = 1; p <= 3; p++)
          p: mediaPage(
            [mediaResponse(id: p, fileName: 'p$p.jpg')],
            page: p,
            totalPages: 3,
          ),
      });
      await open(tester);

      for (final (tooltip, file) in [
        ('Ostatnia strona', 'p3.jpg'),
        ('Poprzednia strona', 'p2.jpg'),
        ('Pierwsza strona', 'p1.jpg'),
      ]) {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        expect(find.text(file), findsOneWidget);
      }
      verify(
            () => api.getPagedMedia(
          page: 3,
          pageSize: 10,
          filter: any(named: 'filter'),
        ),
      ).called(1);
    });

    testWidgets('pull-to-refresh should work with short list', (tester) async {
      await open(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 800));
      await tester.pumpAndSettle();
      verify(
            () => api.getPagedMedia(
          page: 1,
          pageSize: 10,
          filter: any(named: 'filter'),
        ),
      ).called(2);
    });

    testWidgets('empty list shows message instead of unusable pagination bar', (
        tester,
        ) async {
      stubMediaPages(api, {1: mediaPage([])});
      await open(tester);

      expect(find.textContaining('Brak wgranych mediów'), findsOneWidget);
      expect(find.byTooltip('Następna strona'), findsNothing);
    });

    testWidgets('error on page 2 retries load with page 2', (tester) async {
      final failing = Completer<PaginatedMediaResponse?>();
      var page2Calls = 0;
      when(
            () => api.getPagedMedia(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          filter: any(named: 'filter'),
        ),
      ).thenAnswer((i) {
        final page = i.namedArguments[#page] as int;
        if (page == 2 && ++page2Calls == 1) return failing.future;
        return Future.value(
          mediaPage(
            [mediaResponse(id: page, fileName: 'p$page.jpg')],
            page: page,
            totalPages: 2,
          ),
        );
      });
      await open(tester);

      await tester.tap(find.byTooltip('Następna strona'));
      await tester.pump();
      failing.completeError(StateError('x'));
      await tester.pumpAndSettle();
      expect(find.text('Spróbuj ponownie'), findsOneWidget);

      await tapText(tester, 'Spróbuj ponownie');
      expect(find.text('p2.jpg'), findsOneWidget);
      expect(find.text('Strona 2 z 2'), findsOneWidget);
    });
  });

  testWidgets('Media list pagination loads the next page on button tap', (
      tester,
      ) async {
    stubMediaPages(api, {
      1: mediaPage([mediaResponse(fileName: 'first-page.jpg')], totalPages: 2),
      2: mediaPage(
        [mediaResponse(id: 43, fileName: 'second-page.jpg')],
        page: 2,
        totalPages: 2,
      ),
    });
    final router = createMediaRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('first-page.jpg'), findsOneWidget);

    await tester.tap(find.byTooltip('Następna strona'));
    await tester.pumpAndSettle();

    expect(find.text('second-page.jpg'), findsOneWidget);
    verify(
          () => api.getPagedMedia(
        page: 2,
        pageSize: 10,
        filter: any(named: 'filter'),
      ),
    ).called(1);
  });

  testWidgets('Media list retry button reloads after an API error', (
      tester,
      ) async {
    var attempts = 0;
    when(
          () => api.getPagedMedia(
        page: any(named: 'page'),
        pageSize: any(named: 'pageSize'),
        filter: any(named: 'filter'),
      ),
    ).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) {
        throw StateError('temporary failure');
      }
      return mediaPage([mediaResponse(fileName: 'retried.jpg')]);
    });
    final router = createMediaRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Spróbuj ponownie'), findsOneWidget);

    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pumpAndSettle();

    expect(find.text('retried.jpg'), findsOneWidget);
    expect(attempts, 2);
  });
}