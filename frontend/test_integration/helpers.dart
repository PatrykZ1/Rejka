import 'dart:convert';
import 'dart:io';

import 'package:boundingbox/api/api_account.dart';
import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/app/router.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

const password = 'pass123!test';

// JPEG file in base64
final jpegBytes = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABALDA4MChAODQ4SERATGCgaGBYWGDEjJR0oOjM9PDkzODdASFxOQERXRTc4UG1RV19iZ2hnPk1xeXBkeFxlZ2P/2wBDARESEhgVGC8aGi9jQjhCY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2P/wAARCAAIAAgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDpKKKKAP/Z',
);

final _secureStorage = <String, String>{};

void _mockSecureStorage() {
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments as Map?;
        switch (call.method) {
          case 'write':
            _secureStorage[args?['key']] = args?['value'];
            return null;
          case 'read':
            return _secureStorage[args?['key']];
          case 'delete':
            _secureStorage.remove(args?['key']);
            return null;
          default:
            return null;
        }
      });
}

void _mockPathProvider() {
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getApplicationCacheDirectory') {
          return Directory.systemTemp.path;
        }
        throw MissingPluginException(
          'No test implementation for path_provider.${call.method}',
        );
      });
}

void setUpIntegration() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // setup backend url based on variable passed as argument
  backendUrl = const String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://api:8080',
  );

  setUpAll(() => initializeDateFormatting('pl_PL'));

  setUp(() async {
    HttpOverrides.global = null;
    _secureStorage.clear();
    _mockSecureStorage();
    _mockPathProvider();
    await ApiCore().removeTokens();
  });
}

String _visibleTexts() => find
    .byType(Text)
    .evaluate()
    .map((e) => (e.widget as Text).data ?? '')
    .where((t) => t.isNotEmpty)
    .join(' | ');

Future<void> waitUntil(
  WidgetTester tester,
  bool Function() ok, {
  int seconds = 20,
  String what = 'warunek',
}) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (ok()) return;
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
  }
  throw TestFailure(
    'Timeout (${seconds}s) waiting for: $what\nTexts on screen: ${_visibleTexts()}',
  );
}

Future<void> waitFor(WidgetTester tester, Finder finder) => waitUntil(
  tester,
  () => finder.evaluate().isNotEmpty,
  what: finder.describeMatch(Plurality.one),
);

Future<void> waitGone(WidgetTester tester, Finder finder) => waitUntil(
  tester,
  () => finder.evaluate().isEmpty,
  what: 'disappearance ${finder.describeMatch(Plurality.one)}',
);

// Handles async callbacks and throws real exceptions immediately
Future<T> real<T>(WidgetTester tester, Future<T> Function() body) async {
  Object? error;
  StackTrace? stack;
  final result = await tester.runAsync<T?>(() async {
    try {
      return await body();
    } catch (e, s) {
      error = e;
      stack = s;
      return null;
    }
  });
  if (error != null) Error.throwWithStackTrace(error!, stack!);
  return result as T;
}

String newEmail() => 'it_${DateTime.now().microsecondsSinceEpoch}@example.com';

// Creates fresh account and logs in
Future<String> freshUser(WidgetTester tester) async {
  final email = newEmail();
  await real(tester, () async {
    await ApiAccount().register(
      username: 'Tester',
      email: email,
      password: password,
    );
    await ApiAccount().login(email: email, password: password);
  });
  return email;
}

Future<void> uploadSample(String name, {String comment = ''}) async {
  final dir = Directory.systemTemp.createTempSync('it');
  final file = File('${dir.path}/$name')..writeAsBytesSync(jpegBytes);
  await ApiMedia().mediaUpload(
    MediaUploadRequest(filePath: file.path, comment: comment),
  );
}

Future<void> seedMedia(WidgetTester tester, List<String> names) async {
  await real(tester, () async {
    for (final n in names) {
      await uploadSample(n);
    }
  });
}

// Wait for backend to finish photo analysis
Future<void> waitForAnalysis(WidgetTester tester, int mediaId) async {
  await real(tester, () async {
    for (var i = 0; i < 60; i++) {
      final m = await ApiMedia().getMediaItem(mediaId);
      if (m != null &&
          m.analysisStatus != AnalysisStatus.pending &&
          m.analysisStatus != AnalysisStatus.processing) {
        return;
      }
      await Future.delayed(const Duration(milliseconds: 500));
    }
  });
}

void useBigScreen(WidgetTester tester, {double height = 2000}) {
  tester.view.physicalSize = Size(800, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

// Clear visible snack bars
void clearSnackBars(WidgetTester tester) {
  ScaffoldMessenger.of(
    tester.element(find.byType(Scaffold).first),
  ).clearSnackBars();
}

// Clean up timers
void itest(
  String name,
  Future<void> Function(WidgetTester tester) body, {
  Timeout? timeout,
}) {
  testWidgets(name, timeout: timeout, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump(const Duration(seconds: 20));
      }
    }
  });
}

// Starts the whole app (real router) on the given location.
// The widget tree is rebuilt from scratch first, because `router` is global and
// would otherwise keep screens (and the data they already loaded) from earlier steps.
Future<void> startApp(WidgetTester tester, String location) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  router.go(location);
  await tester.pump();
}

// Media id taken from the route of the currently opened details screen
int openedMediaId(WidgetTester tester) => int.parse(
  GoRouterState.of(
    tester.element(find.byType(MediaDetailScreen)),
  ).pathParameters['mediaId']!,
);

// On the media list: opens the file with the given name and returns its id
Future<int> openMedia(WidgetTester tester, String fileName) async {
  await waitFor(tester, find.text(fileName));
  await tester.tap(find.text(fileName));
  await waitFor(tester, find.text('Edytuj dane pliku'));
  return openedMediaId(tester);
}

// Reads the media straight from the backend (null if it does not exist or is not accessible)
Future<MediaItemResponse?> fetchMedia(WidgetTester tester, int id) async {
  return await tester.runAsync<MediaItemResponse?>(() async {
    try {
      return await ApiMedia().getMediaItem(id);
    } catch (_) {
      return null;
    }
  });
}
