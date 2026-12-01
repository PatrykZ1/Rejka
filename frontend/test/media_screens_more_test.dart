import 'dart:async';

import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/utils/registration_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/media_test_helpers.dart';

void main() {
  late MockApiMedia api;
  var editArgs = <Symbol, dynamic>{};

  MediaItemResponse withStatus(AnalysisStatus status) => MediaItemResponse(
    id: 42,
    userId: 7,
    url: 'https://example.invalid/camera.jpg',
    fileName: 'camera.jpg',
    latitude: 52.1,
    longitude: 21,
    recordedAt: null,
    uploadedAt: DateTime(2025, 1, 2),
    comment: 'c',
    registrations: const [],
    ratings: const [],
    analysisStatus: status,
  );

  callEdit() => api.editMedia(
    42,
    fileName: any(named: 'fileName'),
    latitude: any(named: 'latitude'),
    longitude: any(named: 'longitude'),
    recordedAt: any(named: 'recordedAt'),
    comment: any(named: 'comment'),
    registrations: any(named: 'registrations'),
    ratings: any(named: 'ratings'),
  );

  void stubEdit([Future<void> Function()? result]) {
    when(callEdit).thenAnswer((i) {
      editArgs = i.namedArguments;
      return result?.call() ?? Future<void>.value();
    });
  }

  void stubItem(MediaItemResponse item) =>
      when(() => api.getMediaItem(item.id)).thenAnswer((_) async => item);

  List<String> ratingsSent() => [
    for (final r in editArgs[#ratings] as List<RegistrationRating>)
      '${r.registration}:${r.rating}',
  ];

  Future<void> open(WidgetTester tester, [String? location]) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createMediaRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    if (location != null) {
      router.push(location);
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> addPlate(WidgetTester tester, String plate) async {
    await tester.tap(find.byIcon(Icons.add_circle));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      plate,
    );
    await tapText(tester, 'OK');
  }

  setUpAll(() async {
    await initializeDateFormatting('pl_PL');
    registerFallbackValue(FakeMediaFilter());
    registerFallbackValue(<RegistrationRating>[]);
  });

  setUp(() {
    api = MockApiMedia();
    ApiMedia.mockInstance = api;
    editArgs = {};
    stubMediaPages(api, {
      1: mediaPage([mediaResponse()]),
    });
    stubItem(mediaResponse());
  });

  tearDown(() => ApiMedia.mockInstance = null);

  group('Registration validator', () {
    for (final p in [
      'WA12345',
      'WA00001',
      'WA1234',
      'W123',
      'WGM12AC',
      'W1ABC',
    ]) {
      test('accepts $p', () => expect(isValidRegistration(p), isTrue));
    }
    for (final p in [
      '',
      'ABC',
      'QA12345',
      'WA00000',
      'WA0000',
      'WA1234B',
      'wa12345',
      'WA 12345',
    ]) {
      test('rejects "$p"', () => expect(isValidRegistration(p), isFalse));
    }
  });

  group('Edit file name', () {
    for (final name in ['', '   ']) {
      testWidgets('empty name ("$name") is not accepted and shows error', (
        tester,
      ) async {
        stubEdit();
        await open(tester, '/media/edit/42');
        await tester.enterText(field('Nazwa pliku'), name);
        await tapText(tester, 'Zapisz zmiany');

        expect(find.text('Nazwa pliku nie może być pusta.'), findsOneWidget);
        verifyNever(callEdit);
        expect(find.text('Edycja danych pliku'), findsOneWidget);
      });
    }

    testWidgets('unchanged file name is saved unchanged', (tester) async {
      stubItem(mediaResponse(fileName: 'my.photo.jpg'));
      stubEdit();
      await open(tester, '/media/edit/42');
      expect(find.text('my.photo'), findsOneWidget);

      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#fileName], 'my.photo.jpg');
      expect(editArgs[#comment], 'Original comment');
      expect(editArgs[#registrations], ['BIA1234']);
      expect(editArgs[#ratings], isEmpty);
    });

    testWidgets('file name and comment are trimmed', (tester) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await tester.enterText(field('Nazwa pliku'), '  holiday  ');
      await tester.enterText(field('Komentarz'), '  hi  ');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#fileName], 'holiday.jpg');
      expect(editArgs[#comment], 'hi');
    });

    testWidgets(
      'file name without extension does not get any extension nor dot at the end',
      (tester) async {
        stubItem(mediaResponse(fileName: 'noext'));
        stubEdit();
        await open(tester, '/media/edit/42');
        await tester.enterText(field('Nazwa pliku'), 'renamed');
        await tapText(tester, 'Zapisz zmiany');

        expect(editArgs[#fileName], 'renamed');
      },
    );
  });

  group('Edit location and date', () {
    testWidgets('comma is accepted', (tester) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await tester.enterText(field('Szerokość'), '50,5');
      await tester.enterText(field('Długość'), '19,25');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#latitude], 50.5);
      expect(editArgs[#longitude], 19.25);
    });

    testWidgets('file without location or date results in null values in API', (
      tester,
    ) async {
      stubItem(mediaResponse(latitude: null, longitude: null));
      stubEdit();
      await open(tester, '/media/edit/42');
      expect(find.text('Brak podanej daty.'), findsOneWidget);
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#latitude], isNull);
      expect(editArgs[#longitude], isNull);
      expect(editArgs[#recordedAt], isNull);
    });

    testWidgets('recordedAt changes when date is chosen', (tester) async {
      stubItem(mediaResponse(recordedAt: DateTime(2025, 3, 4, 5, 6)));
      stubEdit();
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Nagrano dnia');
      await tapText(tester, '15');
      await tapText(tester, 'OK');
      await tapText(tester, 'OK');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#recordedAt], DateTime(2025, 3, 15, 5, 6));
    });

    testWidgets('new date is rejected when canceled choosing hour', (
      tester,
    ) async {
      stubItem(mediaResponse(recordedAt: DateTime(2025, 3, 4, 5, 6)));
      stubEdit();
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Nagrano dnia');
      await tapText(tester, '15');
      await tapText(tester, 'OK');
      await tapText(tester, 'Cancel');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#recordedAt], DateTime(2025, 3, 4, 5, 6));
    });
  });

  group('Edit registrations', () {
    testWidgets('registration number is normalized', (tester) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await addPlate(tester, 'wa 123-45');

      expect(find.text('WA12345'), findsOneWidget);
      await tapText(tester, 'Zapisz zmiany');
      expect(editArgs[#registrations], ['BIA1234', 'WA12345']);
    });

    for (final plate in ['ABC', 'QA12345', 'WA00000', 'WA1234B']) {
      testWidgets('invalid number $plate is rejected', (tester) async {
        await open(tester, '/media/edit/42');
        await addPlate(tester, plate);

        expect(
          find.text('Nieprawidłowy numer rejestracyjny: $plate'),
          findsOneWidget,
        );
        expect(find.text(plate), findsNothing);
      });
    }

    testWidgets('registration duplicate is ignored', (tester) async {
      await open(tester, '/media/edit/42');
      await addPlate(tester, 'bia-1234');

      expect(find.text('BIA1234'), findsOneWidget);
      expect(find.textContaining('Nieprawidłowy'), findsNothing);
    });

    testWidgets('empty registration and cancellation do not add anything', (
      tester,
    ) async {
      await open(tester, '/media/edit/42');
      await addPlate(tester, '   ');
      await tester.tap(find.byIcon(Icons.add_circle));
      await tester.pumpAndSettle();
      await tapText(tester, 'Anuluj');

      expect(find.byIcon(Icons.remove_circle), findsOneWidget);
      expect(find.textContaining('Nieprawidłowy'), findsNothing);
    });

    testWidgets('Enter enters number', (tester) async {
      await open(tester, '/media/edit/42');
      await tester.tap(find.byIcon(Icons.add_circle));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'wa1234',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('WA1234'), findsOneWidget);
    });

    testWidgets('registration removal removes rating as well', (tester) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Oceń');
      await tapText(tester, 'OK');
      expect(find.widgetWithText(ActionChip, '1'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.remove_circle));
      await tester.pumpAndSettle();
      expect(find.text('Brak rejestracji.'), findsOneWidget);

      await tapText(tester, 'Zapisz zmiany');
      expect(editArgs[#registrations], isEmpty);
      expect(editArgs[#ratings], isEmpty);
    });
  });

  group('Edit ratings', () {
    testWidgets('"Anuluj" button does not change anything', (tester) async {
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Oceń');
      expect(find.text('Ocena dla BIA1234'), findsOneWidget);
      expect(find.text('Usuń ocenę'), findsNothing);
      await tapText(tester, 'Anuluj');
      expect(find.text('Oceń'), findsOneWidget);
    });

    testWidgets('"OK" button sets rating to 1', (tester) async {
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Oceń');
      await tapText(tester, 'OK');
      expect(find.widgetWithText(ActionChip, '1'), findsOneWidget);
    });

    testWidgets('"Usuń ocenę" button clears rating', (tester) async {
      stubItem(
        mediaResponse(
          ratings: [
            RegistrationRatingResponse(registration: 'BIA1234', rating: 5),
          ],
        ),
      );
      await open(tester, '/media/edit/42');
      await tester.tap(find.byType(ActionChip));
      await tester.pumpAndSettle();
      await tapText(tester, 'Usuń ocenę');
      await tester.pumpAndSettle();
      expect(find.text('Oceń'), findsOneWidget);
    });

    for (final r in [1, 7, 10]) {
      testWidgets('existing rating of $r is unchanged by rating picker', (
        tester,
      ) async {
        stubItem(
          mediaResponse(
            ratings: [
              RegistrationRatingResponse(registration: 'BIA1234', rating: r),
            ],
          ),
        );
        stubEdit();
        await open(tester, '/media/edit/42');
        await tester.tap(find.byType(ActionChip));
        await tester.pumpAndSettle();
        await tapText(tester, 'OK');
        await tapText(tester, 'Zapisz zmiany');

        expect(ratingsSent(), ['BIA1234:$r']);
      });
    }
  });

  group('Save edit', () {
    testWidgets('Error message when API errors out', (tester) async {
      stubEdit(() async => throw StateError('boom'));
      await open(tester, '/media/edit/42');
      await tapText(tester, 'Zapisz zmiany');

      expect(find.text('Wystąpił błąd przy edycji pliku.'), findsOneWidget);
      expect(find.text('Edycja danych pliku'), findsOneWidget);

      await tapText(tester, 'Zapisz zmiany');
      verify(callEdit).called(2);
    });

    testWidgets('during saving the edit save button is locked', (tester) async {
      final done = Completer<void>();
      stubEdit(() => done.future);
      await open(tester, '/media/edit/42');

      await tester.tap(find.text('Zapisz zmiany'));
      await tester.pump();
      await tester.tap(find.text('Zapisz zmiany'));
      await tester.pump();
      verify(callEdit).called(1);

      done.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('edit cancellation rejects all changes and does not call API', (
      tester,
    ) async {
      await open(tester, '/media/edit/42');
      await tester.enterText(field('Nazwa pliku'), 'changed');
      await tapText(tester, 'Odrzuć zmiany');

      verifyNever(callEdit);
      expect(find.text('Edycja danych pliku'), findsNothing);
    });

    testWidgets(
      'missing media file returns error message and reload results in success',
      (tester) async {
        var calls = 0;
        when(
          () => api.getMediaItem(42),
        ).thenAnswer((_) async => ++calls == 1 ? null : mediaResponse());
        await open(tester, '/media/edit/42');

        expect(find.text('Błąd przy wczytywaniu danych.'), findsOneWidget);
        expect(find.text('Zapisz zmiany'), findsNothing);

        await tapText(tester, 'Spróbuj ponownie');
        expect(find.text('Edycja danych pliku'), findsOneWidget);
        expect(find.text('Zapisz zmiany'), findsOneWidget);
      },
    );

    testWidgets('save button is hidden when keyboard is open', (tester) async {
      await open(tester, '/media/edit/42');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.text('Zapisz zmiany'), findsNothing);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('Zapisz zmiany'), findsOneWidget);
    });
  });

  group('Details', () {
    testWidgets('empty fields show information about being empty', (
      tester,
    ) async {
      stubItem(
        mediaResponse(
          comment: '',
          registrations: const [],
          latitude: null,
          longitude: null,
        ),
      );
      await open(tester, '/media/contents/42');

      expect(find.text('Brak komentarza.'), findsOneWidget);
      expect(find.text('Brak podanej daty.'), findsOneWidget);
      expect(find.text('Brak położenia.'), findsOneWidget);
      expect(find.text('Brak wykrytych rejestracji.'), findsOneWidget);
    });

    testWidgets('registration rating or "Brak oceny."', (tester) async {
      stubItem(
        mediaResponse(
          registrations: const ['AAA', 'BBB'],
          ratings: [RegistrationRatingResponse(registration: 'AAA', rating: 7)],
        ),
      );
      await open(tester, '/media/contents/42');

      expect(find.widgetWithText(Chip, '7'), findsOneWidget);
      expect(find.text('Brak oceny.'), findsOneWidget);
    });

    for (final (status, text) in [
      (AnalysisStatus.failed, 'Wystąpił błąd przy odczycie rejestracji'),
      (AnalysisStatus.pending, 'Odczyt rejestracji w toku'),
      (AnalysisStatus.processing, 'Odczyt rejestracji w toku'),
    ]) {
      testWidgets('$status processing state shows message', (tester) async {
        stubItem(withStatus(status));
        await open(tester, '/media/contents/42');
        expect(find.textContaining(text), findsOneWidget);
      });
    }

    testWidgets(
      'completed processing state does not show message about ongoing analysis',
      (tester) async {
        stubItem(withStatus(AnalysisStatus.completed));
        await open(tester, '/media/contents/42');
        expect(find.textContaining('Odczyt rejestracji w toku'), findsNothing);
        expect(find.textContaining('Wystąpił błąd'), findsNothing);
      },
    );

    testWidgets('registration press opens new screen', (tester) async {
      await open(tester, '/media/contents/42');
      await tapText(tester, 'BIA1234');

      expect(find.byType(MediaDetailScreen), findsNothing);
      expect(find.text('BIA1234'), findsOneWidget);
    });

    testWidgets('download error is handled and retry works', (tester) async {
      var calls = 0;
      when(() => api.getMediaItem(42)).thenAnswer((_) async {
        if (++calls == 1) throw StateError('x');
        return mediaResponse(fileName: 'retried.jpg');
      });
      await open(tester, '/media/contents/42');
      expect(find.text('Błąd przy wczytywaniu danych.'), findsOneWidget);

      await tapText(tester, 'Spróbuj ponownie');
      expect(find.text('retried.jpg'), findsOneWidget);
    });

    testWidgets('latitude and longitude should not display "null"', (
      tester,
    ) async {
      stubItem(mediaResponse(latitude: null, longitude: null));
      await open(tester, '/media/contents/42');
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets('message is displayed when API returns null', (tester) async {
      when(() => api.getMediaItem(42)).thenAnswer((_) async => null);
      await open(tester, '/media/contents/42');
      expect(find.text('Nie znaleziono szukanego pliku.'), findsOneWidget);
    });

    testWidgets('details load again after file edition', (tester) async {
      var current = mediaResponse();
      when(() => api.getMediaItem(42)).thenAnswer((_) async => current);
      stubEdit(() async {
        current = mediaResponse(fileName: 'renamed.jpg');
      });
      await open(tester, '/media/contents/42');
      expect(find.text('camera.jpg'), findsOneWidget);

      await tapText(tester, 'Edytuj dane pliku');
      await tapText(tester, 'Zapisz zmiany');

      expect(find.text('renamed.jpg'), findsOneWidget);
    });

    testWidgets('message on removal error', (tester) async {
      when(() => api.deleteMedia(42)).thenThrow(StateError('x'));
      await open(tester, '/media/contents/42');
      await tapText(tester, 'Usuń plik');

      expect(find.text('Błąd usuwania pliku.'), findsOneWidget);
      expect(find.text('Zarządzanie plikiem'), findsOneWidget);
      verify(() => api.deleteMedia(42)).called(1);
    });
  });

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
}
