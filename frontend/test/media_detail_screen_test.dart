import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/media_test_helpers.dart';

void main() {
  setUpMediaTests();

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
      expect(find.byKey(const Key('media-location-map')), findsNothing);
    });

    testWidgets(
      'media location map is shown read-only when coordinates exist',
      (tester) async {
        await open(tester, '/media/contents/42');

        final map = find.byKey(const Key('media-location-map'));
        await tester.ensureVisible(map);
        expect(map, findsOneWidget);
        expect(find.byKey(const Key('media-location-marker')), findsOneWidget);
        expect(
          find.text('Lokalizacja przypisana do tego medium.'),
          findsOneWidget,
        );
        expect(find.textContaining('Dotknij mapy'), findsNothing);

        final markerBeforeTap = tester.getRect(
          find.byKey(const Key('media-location-marker')),
        );
        await tester.tapAt(tester.getCenter(map) + const Offset(50, -30));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const Key('media-location-marker'))),
          markerBeforeTap,
        );
      },
    );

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
        stubItem(mediaResponse(analysisStatus: status));
        await open(tester, '/media/contents/42');
        expect(find.textContaining(text), findsOneWidget);
      });
    }

    testWidgets(
      'completed processing state does not show message about ongoing analysis',
      (tester) async {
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
