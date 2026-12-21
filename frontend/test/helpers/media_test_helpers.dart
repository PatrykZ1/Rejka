import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/screens/home_screen.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_edit_screen.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide Fake;
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

class MockApiMedia extends Mock implements ApiMedia {}

class FakeMediaFilter extends Fake implements MediaFilter {}

MediaItemResponse mediaResponse({
  int id = 42,
  String fileName = 'camera.jpg',
  String? url,
  double? latitude = 52.1,
  double? longitude = 21,
  DateTime? recordedAt,
  String comment = 'Original comment',
  List<String> registrations = const ['BIA1234'],
  List<RegistrationRatingResponse> ratings = const [],
  AnalysisStatus analysisStatus = AnalysisStatus.completed,
}) {
  return MediaItemResponse(
    id: id,
    userId: 7,
    url: url ?? 'https://example.invalid/$fileName',
    fileName: fileName,
    latitude: latitude,
    longitude: longitude,
    recordedAt: recordedAt,
    uploadedAt: DateTime(2025, 1, 2),
    comment: comment,
    registrations: registrations,
    ratings: ratings,
    analysisStatus: analysisStatus,
  );
}

PaginatedMediaResponse mediaPage(
  List<MediaItemResponse> items, {
  int currentPage = 1,
  int totalPages = 1,
}) {
  return PaginatedMediaResponse(
    items: items,
    totalCount: items.length,
    currentPage: currentPage,
    totalPages: totalPages,
  );
}

void stubMediaPages(MockApiMedia api, Map<int, PaginatedMediaResponse> pages) {
  when(
    () => api.getPagedMedia(
      page: any(named: 'page'),
      pageSize: any(named: 'pageSize'),
      filter: any(named: 'filter'),
    ),
  ).thenAnswer((invocation) async {
    final page = invocation.namedArguments[#page] as int;
    return pages[page];
  });
}

GoRouter createMediaRouter({
  String initialLocation = '/media/contents',
  WidgetBuilder? homeBuilder,
  MediaFilePicker? filePicker,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            homeBuilder?.call(context) ?? const HomeScreen(),
      ),
      GoRoute(
        path: '/media/contents',
        builder: (context, state) =>
            MediaListScreen(admin: false, drawer: AppDrawer()),
      ),
      GoRoute(
        path: '/media/contents/:mediaId',
        builder: (context, state) => MediaDetailScreen(
          mediaId: int.parse(state.pathParameters['mediaId']!),
          admin: false,
        ),
      ),
      GoRoute(
        path: '/media/edit/:mediaId',
        builder: (context, state) => MediaEditScreen(
          mediaId: int.parse(state.pathParameters['mediaId']!),
          api: ApiMedia(),
        ),
      ),
      GoRoute(
        path: '/media/upload',
        builder: (context, state) => MediaUploadScreen(filePicker: filePicker),
      ),
      GoRoute(
        path: '/registration/contents/:registrationId',
        builder: (context, state) =>
            Scaffold(body: Text(state.pathParameters['registrationId']!)),
      ),
    ],
  );
}

late MockApiMedia api;

var editArgs = <Symbol, dynamic>{};

void setUpMediaTests() {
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
}

void stubItem(MediaItemResponse item) =>
    when(() => api.getMediaItem(item.id)).thenAnswer((_) async => item);

dynamic callEdit() => api.editMedia(
  42,
  fileName: any(named: 'fileName'),
  latitude: any(named: 'latitude'),
  longitude: any(named: 'longitude'),
  recordedAt: any(named: 'recordedAt'),
  comment: any(named: 'comment'),
  registrations: any(named: 'registrations'),
  removedRegistrations: any(named: 'removedRegistrations'),
  ratings: any(named: 'ratings'),
);

void stubEdit([Future<void> Function()? result]) {
  when(callEdit).thenAnswer((i) {
    editArgs = i.namedArguments;
    return result?.call() ?? Future<void>.value();
  });
}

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
