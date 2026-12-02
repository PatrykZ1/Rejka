import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/app/router.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  setUpIntegration();

  Future<void> start(WidgetTester tester, String location) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.go(location);
    await tester.pump();
  }

  Future<void> waitForHome(WidgetTester tester) async {
    await waitFor(tester, find.byIcon(Icons.menu));
    await waitUntil(
      tester,
          () => find.text(applicationName).evaluate().length == 2,
      what: 'home (2x $applicationName)',
    );
  }

  Future<void> fillAndSubmit(WidgetTester tester, List<String> values) async {
    await tester.pumpAndSettle();
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextFormField).at(i), values[i]);
    }
    await tester.tap(find.byType(ElevatedButton));
  }

  itest('account registration -> log in -> log out', (tester) async {
    final email = newEmail();

    await start(tester, '/register');
    await waitFor(tester, find.text('Załóż konto'));
    await fillAndSubmit(tester, ['Tester', email, password]);
    await waitFor(tester, find.text('Zarejestrowano konto.'));
    clearSnackBars(tester);
    await waitFor(tester, find.text('Zaloguj się'));

    await fillAndSubmit(tester, [email, password]);
    await waitFor(tester, find.text('Zalogowano pomyślnie'));
    await waitForHome(tester);

    clearSnackBars(tester);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wyloguj się'));
    await waitFor(tester, find.text('Wylogowano pomyślnie.'));
    await waitFor(tester, find.text('Zaloguj się'));
  });

  itest('bad password does not log in', (tester) async {
    final email = await freshUser(tester);
    await ApiCore().removeTokens();

    await start(tester, '/login');
    await waitFor(tester, find.text('Zaloguj się'));
    await fillAndSubmit(tester, [email, 'bad_password_911']);
    await waitFor(tester, find.byType(SnackBar));

    expect(find.text('Zalogowano pomyślnie'), findsNothing);
    expect(find.text('Zaloguj się'), findsWidgets);
  });

  itest('without token router redirects to login screen', (tester) async {
    await start(tester, '/');
    await waitFor(tester, find.text('Zaloguj się'));
  });

  itest('with token login page redirects to home page', (tester) async {
    await freshUser(tester);
    await start(tester, '/login');
    await waitForHome(tester);
  });

  itest('registering the same email twice is rejected', (tester) async {
    final email = await freshUser(tester);
    await ApiCore().removeTokens();

    await start(tester, '/register');
    await waitFor(tester, find.text('Załóż konto'));
    await fillAndSubmit(tester, ['Other', email, password]);
    await waitFor(tester, find.byType(SnackBar));

    expect(find.text('Zarejestrowano konto.'), findsNothing);
    expect(find.text('Załóż konto'), findsWidgets);
  });

  itest('after logout protected pages redirect to login screen', (
      tester,
      ) async {
    await freshUser(tester);
    await start(tester, '/');
    await waitForHome(tester);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wyloguj się'));
    await waitFor(tester, find.text('Wylogowano pomyślnie.'));
    await waitFor(tester, find.text('Zaloguj się'));

    router.go('/media/contents');
    await tester.pumpAndSettle();
    expect(find.text('Zaloguj się'), findsWidgets);
    expect(find.byType(MediaListScreen), findsNothing);
  });
}