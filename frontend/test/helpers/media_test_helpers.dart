import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:boundingbox/screens/home_screen.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_edit_screen.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
    analysisStatus: AnalysisStatus.completed,
  );
}

PaginatedMediaResponse mediaPage(
  List<MediaItemResponse> items, {
  int page = 1,
  int totalPages = 1,
}) {
  return PaginatedMediaResponse(
    items: items,
    page: page,
    total: items.length,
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
        builder: (context, state) => const MediaListScreen(),
      ),
      GoRoute(
        path: '/media/contents/:mediaId',
        builder: (context, state) => MediaDetailScreen(
          mediaId: int.parse(state.pathParameters['mediaId']!),
        ),
      ),
      GoRoute(
        path: '/media/edit/:mediaId',
        builder: (context, state) => MediaEditScreen(
          mediaId: int.parse(state.pathParameters['mediaId']!),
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
