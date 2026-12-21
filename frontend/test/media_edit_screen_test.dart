import 'dart:async';

import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/media_test_helpers.dart';

void main() {
  setUpMediaTests();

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
      expect(editArgs[#removedRegistrations], isEmpty);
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
    testWidgets('map selection sends a complete coordinate pair', (
      tester,
    ) async {
      stubItem(mediaResponse(latitude: null, longitude: null));
      stubEdit();
      await open(tester, '/media/edit/42');

      final map = find.byKey(const Key('media-location-map'));
      await tester.ensureVisible(map);
      await tester.tapAt(tester.getCenter(map));
      await tester.pumpAndSettle();
      expect(
        find.text('© OpenStreetMap contributors · ODbL 1.0'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(field('Szerokość')).controller!.text,
        isNotEmpty,
      );
      expect(find.byKey(const Key('media-location-marker')), findsOneWidget);

      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#latitude], closeTo(52.1, 0.1));
      expect(editArgs[#longitude], closeTo(19.4, 0.1));
    });

    testWidgets('existing coordinates are shown as a map pin', (tester) async {
      await open(tester, '/media/edit/42');

      expect(find.byKey(const Key('media-location-marker')), findsOneWidget);
    });

    testWidgets('map attribution is visible without an info shortcut', (
      tester,
    ) async {
      await open(tester, '/media/edit/42');

      expect(find.byTooltip('Licencje mapy i aplikacji'), findsNothing);
      expect(
        find.text('© OpenStreetMap contributors · ODbL 1.0'),
        findsOneWidget,
      );
    });

    testWidgets('off-center selection stays pinned while zooming', (
      tester,
    ) async {
      stubItem(mediaResponse(latitude: null, longitude: null));
      stubEdit();
      await open(tester, '/media/edit/42');

      final map = find.byKey(const Key('media-location-map'));
      await tester.ensureVisible(map);
      final mapCenter = tester.getCenter(map);
      final tapPoint = mapCenter + const Offset(50, -30);
      await tester.tapAt(tapPoint);
      await tester.pumpAndSettle();

      final marker = find.byKey(const Key('media-location-marker'));
      Offset markerTip() => tester.getTopLeft(marker) + const Offset(24, 48);
      expect(markerTip().dx, closeTo(tapPoint.dx, 1));
      expect(markerTip().dy, closeTo(tapPoint.dy, 1));

      await tester.tap(find.byTooltip('Przybliż mapę'));
      await tester.pumpAndSettle();
      expect(markerTip().dx, closeTo(tapPoint.dx, 1));
      expect(markerTip().dy, closeTo(tapPoint.dy, 1));

      await tester.tap(find.byTooltip('Oddal mapę'));
      await tester.pumpAndSettle();
      expect(markerTip().dx, closeTo(tapPoint.dx, 1));
      expect(markerTip().dy, closeTo(tapPoint.dy, 1));
    });

    testWidgets('comma is accepted', (tester) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await tester.enterText(field('Szerokość'), '50,5');
      await tester.enterText(field('Długość'), '19,25');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#latitude], 50.5);
      expect(editArgs[#longitude], 19.25);
    });

    testWidgets('incomplete coordinates are not sent to the API', (
      tester,
    ) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await tester.enterText(field('Długość'), '');
      await tapText(tester, 'Zapisz zmiany');

      expect(
        find.textContaining('Podaj poprawną parę współrzędnych'),
        findsOneWidget,
      );
      verifyNever(callEdit);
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

    testWidgets('new registration without a rating is sent to save', (
      tester,
    ) async {
      stubEdit();
      await open(tester, '/media/edit/42');
      await addPlate(tester, 'wa12345');
      await tapText(tester, 'Zapisz zmiany');

      expect(editArgs[#registrations], ['BIA1234', 'WA12345']);
      expect(editArgs[#removedRegistrations], isEmpty);
      expect(editArgs[#ratings], isEmpty);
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
      expect(editArgs[#removedRegistrations], ['BIA1234']);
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

    await tester.ensureVisible(find.text('Edytuj dane pliku'));
    await tester.tap(find.text('Edytuj dane pliku'));
    await tester.pumpAndSettle();

    await tester.enterText(field('Nazwa pliku'), 'family');
    await tester.scrollUntilVisible(
      field('Komentarz'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field('Komentarz'), 'New comment');
    await tester.scrollUntilVisible(
      find.text('Oceń'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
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
}
