import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Test: does the test container even see API (raw HttpClient)
void main() {
  test('test container sees API', () async {
    HttpOverrides.global = null;
    const url = String.fromEnvironment(
      'API_URL',
      defaultValue: 'http://api:8080',
    );
    final res = await (await HttpClient().getUrl(Uri.parse('$url/'))).close();
    //print('API odpowiada: HTTP ${res.statusCode}');
    expect(res.statusCode, lessThan(500));
  });
}
