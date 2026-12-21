import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_edit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/media_test_helpers.dart';

void main() {
  late MockApiMedia api;

  setUpAll(() async {
    await initializeDateFormatting('pl_PL');
    registerFallbackValue(FakeMediaFilter());
    registerFallbackValue(<RegistrationRating>[]);
  });

  setUp(() {
    api = MockApiMedia();
    ApiMedia.mockInstance = api;
  });

  tearDown(() {
    ApiMedia.mockInstance = null;
  });

  testWidgets('Media list pagination loads the next page on button tap', (
    tester,
  ) async {
    stubMediaPages(api, {
      1: mediaPage([mediaResponse(fileName: 'first-page.jpg')], totalPages: 2),
      2: mediaPage(
        [mediaResponse(id: 43, fileName: 'second-page.jpg')],
        currentPage: 2,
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

  testWidgets('Media detail edit saves changed metadata and ratings', (
    tester,
  ) async {
    final recordedAt = DateTime(2025, 3, 4, 5, 6);
    Map<Symbol, dynamic>? editedArguments;
    stubMediaPages(api, {
      1: mediaPage([mediaResponse(recordedAt: recordedAt)]),
    });
    when(
      () => api.getMediaItem(42),
    ).thenAnswer((_) async => mediaResponse(recordedAt: recordedAt));
    when(
      () => api.editMedia(
        42,
        fileName: any(named: 'fileName'),
        latitude: any(named: 'latitude'),
        longitude: any(named: 'longitude'),
        recordedAt: any(named: 'recordedAt'),
        comment: any(named: 'comment'),
        registrations: any(named: 'registrations'),
        removedRegistrations: any(named: 'removedRegistrations'),
        ratings: any(named: 'ratings'),
      ),
    ).thenAnswer((invocation) async {
      editedArguments = invocation.namedArguments;
    });
    final router = createMediaRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('camera.jpg'));
    await tester.pumpAndSettle();

    final detailScroll = find.descendant(
      of: find.byType(MediaDetailScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Edytuj dane pliku'),
      500,
      scrollable: detailScroll,
    );
    await tester.tap(find.text('Edytuj dane pliku'));
    await tester.pumpAndSettle();

    final editList = find.descendant(
      of: find.byType(MediaEditScreen),
      matching: find.byType(ListView),
    );
    await tester.enterText(field('Nazwa pliku'), 'family');
    final listBounds = tester.getRect(editList);
    final scrollStart = Offset(listBounds.left + 4, listBounds.center.dy);
    for (
      var attempt = 0;
      attempt < 8 && field('Komentarz').evaluate().isEmpty;
      attempt++
    ) {
      await tester.dragFrom(scrollStart, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(field('Komentarz'), findsOneWidget);
    await tester.ensureVisible(field('Komentarz'));
    await tester.enterText(field('Komentarz'), 'New comment');
    for (
      var attempt = 0;
      attempt < 8 && find.text('Oceń').evaluate().isEmpty;
      attempt++
    ) {
      await tester.dragFrom(scrollStart, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(find.text('Oceń'), findsOneWidget);
    await tester.tap(find.text('Oceń'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapisz zmiany'));
    await tester.pumpAndSettle();

    verify(
      () => api.editMedia(
        42,
        fileName: any(named: 'fileName'),
        latitude: any(named: 'latitude'),
        longitude: any(named: 'longitude'),
        recordedAt: any(named: 'recordedAt'),
        comment: any(named: 'comment'),
        registrations: any(named: 'registrations'),
        removedRegistrations: any(named: 'removedRegistrations'),
        ratings: any(named: 'ratings'),
      ),
    ).called(1);
    final args = editedArguments!;
    expect(args[#fileName], 'family.jpg');
    expect(args[#latitude], 52.1);
    expect(args[#longitude], 21);
    expect(args[#recordedAt], recordedAt);
    expect(args[#comment], 'New comment');
    expect(args[#registrations], ['BIA1234']);
    final capturedRatings = args[#ratings] as List<RegistrationRating>;
    expect(
      capturedRatings
          .map((rating) => (rating.registration, rating.rating))
          .toList(),
      [('BIA1234', 1)],
    );
    expect(find.text('Edytuj dane pliku'), findsOneWidget);
  });

  testWidgets('Deleting media calls the API and returns to the list', (
    tester,
  ) async {
    stubMediaPages(api, {
      1: mediaPage([mediaResponse()]),
    });
    when(() => api.getMediaItem(42)).thenAnswer((_) async => mediaResponse());
    when(() => api.deleteMedia(42)).thenAnswer((_) async {});
    final router = createMediaRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('camera.jpg'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Usuń plik'));
    await tester.tap(find.text('Usuń plik'));
    await tester.pumpAndSettle();

    verify(() => api.deleteMedia(42)).called(1);
    expect(find.text('camera.jpg'), findsOneWidget);
  });
}
