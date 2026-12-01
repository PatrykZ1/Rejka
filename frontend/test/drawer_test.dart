import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/screens/home_screen.dart';
import 'package:boundingbox/widgets/drawer.dart';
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
  });

  setUp(() {
    api = MockApiMedia();
    ApiMedia.mockInstance = api;
    stubMediaPages(api, {
      1: mediaPage([mediaResponse(fileName: 'from-drawer.jpg')]),
    });
  });

  tearDown(() {
    ApiMedia.mockInstance = null;
  });

  testWidgets('Drawer opens the media list and loads its mocked content', (
    tester,
  ) async {
    final testRouter = createMediaRouter(initialLocation: '/');
    addTearDown(testRouter.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byType(AppDrawer), findsOneWidget);
    await tester.tap(find.text('Twoje media'));
    await tester.pumpAndSettle();

    expect(find.text('from-drawer.jpg'), findsOneWidget);
    verify(
      () => api.getPagedMedia(
        page: 1,
        pageSize: 10,
        filter: any(named: 'filter'),
      ),
    ).called(1);
  });

  testWidgets('Drawer can navigate back to the home screen', (tester) async {
    final testRouter = createMediaRouter(initialLocation: '/media/contents');
    addTearDown(testRouter.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byType(AppDrawer), findsOneWidget);
    await tester.tap(find.text('Strona główna'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
