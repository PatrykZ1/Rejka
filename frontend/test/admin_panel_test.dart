// import 'package:boundingbox/api/api_admin.dart';
// import 'package:boundingbox/api/models/response/media_item_response.dart';
// import 'package:boundingbox/api/models/response/paginated_media_response.dart';
// import 'package:boundingbox/api/models/response/registration_rating_response.dart';
// import 'package:boundingbox/models/admin_data.dart';
// import 'package:boundingbox/models/analysis_status.dart';
// import 'package:boundingbox/models/media_filter.dart';
// import 'package:boundingbox/screens/admin_media_tab.dart';
// import 'package:boundingbox/screens/admin_stats_screen.dart';
// import 'package:boundingbox/screens/admin_user_list_screen.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:mocktail/mocktail.dart';
//
// class MockApiAdmin extends Mock implements ApiAdmin {}
//
// void main() {
//   late MockApiAdmin api;
//
//   setUp(() {
//     api = MockApiAdmin();
//     ApiAdmin.mockInstance = api;
//   });
//
//   tearDown(() {
//     ApiAdmin.mockInstance = null;
//   });
//
//   testWidgets('statistics tab renders totals from the exported CSV', (
//     tester,
//   ) async {
//     when(() => api.getStats()).thenAnswer((_) async => _statsExport());
//     await tester.pumpWidget(
//       const MaterialApp(home: Scaffold(body: AdminStatsTab())),
//     );
//     await tester.pumpAndSettle();
//
//     expect(find.text('Kondycja systemu'), findsOneWidget);
//     expect(find.text('Administratorzy'), findsOneWidget);
//     await tester.drag(find.byType(ListView), const Offset(0, -1200));
//     await tester.pumpAndSettle();
//     expect(find.text('Kopiuj link do eksportu CSV'), findsOneWidget);
//     verify(() => api.getStats()).called(1);
//   });
//
//   testWidgets('user details can update state through the admin API', (
//     tester,
//   ) async {
//     when(
//       () => api.getUsers(
//         page: 1,
//         pageSize: 20,
//         sorting: 'USERNAME',
//         sortingDescending: false,
//         searchUsername: null,
//         email: null,
//         state: null,
//         createdFrom: null,
//         createdTo: null,
//       ),
//     ).thenAnswer((_) async => _usersPage());
//     when(() => api.getUser(12)).thenAnswer((_) async => _user());
//     when(() => api.updateUserState(12, 'BLOCKED')).thenAnswer((_) async {});
//
//     await tester.pumpWidget(
//       const MaterialApp(home: Scaffold(body: AdminUsersTab())),
//     );
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('test-user'));
//     await tester.pumpAndSettle();
//
//     expect(find.text('Szczegóły użytkownika'), findsOneWidget);
//     expect(find.text('Utworzono: 02.01.2025'), findsNWidgets(2));
//     await tester.tap(find.text('Zmień stan konta'));
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('Zablokowany').last);
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('Zapisz zmianę'));
//     await tester.pumpAndSettle();
//
//     verify(() => api.getUser(12)).called(1);
//     verify(() => api.updateUserState(12, 'BLOCKED')).called(1);
//   });
//
//   testWidgets('media detail loads the specific media admin endpoint', (
//     tester,
//   ) async {
//     when(
//       () => api.getPagedMedia(
//         page: 1,
//         pageSize: 20,
//         filter: MediaFilter(sorting: 'TITLE', sortingDescending: false),
//       ),
//     ).thenAnswer((_) async => _mediaPage());
//     when(() => api.getMediaItem(34)).thenAnswer((_) async => _media());
//     when(() => api.deleteMedia(34)).thenAnswer((_) async {});
//
//     await tester.pumpWidget(
//       const MaterialApp(home: Scaffold(body: AdminMediaTab())),
//     );
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('camera.mp4'));
//     await tester.pumpAndSettle();
//
//     expect(find.text('Szczegóły medium'), findsOneWidget);
//     expect(find.textContaining('właściciel: #5'), findsOneWidget);
//     verify(() => api.getMediaItem(34)).called(1);
//     await tester.tap(find.text('Zamknij'));
//     await tester.pumpAndSettle();
//     await tester.tap(find.byTooltip('Usuń medium'));
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('Usuń'));
//     await tester.pumpAndSettle();
//     verify(() => api.deleteMedia(34)).called(1);
//   });
// }
//
// AdminStatsExport _statsExport() => AdminStatsExport(
//   fileUrl: 'https://example.invalid/stats.csv',
//   values: {
//     'generatedAtUtc': '2025-01-02T03:04:05Z',
//     'users.total': '8',
//     'users.active': '5',
//     'users.admin': '1',
//     'users.blocked': '1',
//     'users.deleted': '1',
//     'media.total': '12',
//     'media.deleted': '2',
//     'media.notRequested': '1',
//     'media.pending': '2',
//     'media.processing': '1',
//     'media.completed': '5',
//     'media.failed': '1',
//     'registrations.total': '19',
//     'ratings.total': '13',
//   },
// );
//
// AdminUser _user() => AdminUser(
//   id: 12,
//   username: 'test-user',
//   email: 'test@example.com',
//   state: 'ACTIVE',
//   createdAt: DateTime.utc(2025, 1, 2),
// );
//
// AdminUserPage _usersPage() => AdminUserPage(
//   items: [_user()],
//   totalCount: 1,
//   currentPage: 1,
//   totalPages: 1,
// );
//
// MediaItemResponse _media() => MediaItemResponse(
//   id: 34,
//   userId: 5,
//   fileName: 'camera.mp4',
//   comment: 'test clip',
//   registrations: const ['BIA1234'],
//   ratings: [RegistrationRatingResponse(registration: 'BIA1234', rating: 8)],
//   analysisStatus: AnalysisStatus.completed,
//   uploadedAt: DateTime.utc(2025, 1, 2),
//   url: 'https://example.invalid/camera.mp4',
// );
//
// PaginatedMediaResponse _mediaPage() =>
//     PaginatedMediaResponse(items: [_media()], total: 1, page: 1, totalPages: 1);
