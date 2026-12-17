import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:washnlaundrycrm/providers/auth_provider.dart';
import 'package:washnlaundrycrm/screens/login_screen.dart';
import 'support_offline_http.dart';

Future<void> waitForInit(AuthProvider auth) {
  if (!auth.initializing) return Future.value();
  final done = Completer<void>();
  void listener() {
    if (!auth.initializing && !done.isCompleted) {
      auth.removeListener(listener);
      done.complete();
    }
  }

  auth.addListener(listener);
  return done.future;
}

Widget host(AuthProvider auth, Widget child) => ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(home: child),
    );

void main() {
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.implicitView!;
    view.physicalSize = const Size(1200, 1400);
    view.devicePixelRatio = 1.0;
    // AuthProvider always reads SharedPreferences now (to restore a
    // persisted Demo Mode session even when Google isn't configured) — an
    // in-memory fake so that read doesn't hit a real platform channel.
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.implicitView!;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  group('AuthProvider', () {
    test('an unconfigured build never calls into GoogleSignIn', () async {
      // No --dart-define=GOOGLE_CLIENT_ID in the test runner, which is the
      // state every CI run and every `flutter test` invocation is in — this
      // pins that router.dart's gate is safe to rely on without a live
      // Google backend.
      final auth = AuthProvider();
      await Future<void>.delayed(Duration.zero);

      expect(AuthProvider.isConfigured, isFalse);
      expect(auth.initializing, isFalse);
      expect(auth.isSignedIn, isFalse);
    });

    test('signInAsDemo signs in and persists across a fresh instance', () async {
      final auth = AuthProvider();
      await Future<void>.delayed(Duration.zero);

      await withFakeDemoServer(auth.signInAsDemo);

      expect(auth.isSignedIn, isTrue);
      expect(auth.demoShopSlug, 'demo-abc');
      expect(auth.userEmail, 'demo@washnlaundry.com');
      expect(auth.userName, 'Demo Owner');
      expect(auth.error, isNull);

      // A fresh instance picks up the persisted session and verifies its
      // demo token against /api/me/ on `_init()`, the same as a page reload.
      final calls = <String>[];
      late AuthProvider restored;
      await withFakeDemoServer(() async {
        restored = AuthProvider();
        await waitForInit(restored);
      }, calls: calls);
      expect(calls.any((c) => c.endsWith('/me/')), isTrue);
      expect(restored.isSignedIn, isTrue);
      expect(restored.isDemo, isTrue);
      expect(restored.role, 'owner');
      expect(restored.userEmail, 'demo@washnlaundry.com');
    });

    test('expired Demo Mode session signs out on restore when /api/me/ returns 401',
        () async {
      SharedPreferences.setMockInitialValues({
        'is_signed_in': true,
        'is_demo': true,
        'app_token': 'demo.expired',
        'demo_shop': 'demo-dead',
        'active_tenant_id': 'demo-dead',
        'user_email': 'demo@washnlaundry.com',
        'user_name': 'Demo Owner',
      });

      final calls = <String>[];
      late AuthProvider restored;
      await http.runWithClient(
        () async {
          restored = AuthProvider();
          await waitForInit(restored);
        },
        () => MockClient((request) async {
          calls.add(request.url.path);
          if (request.url.path.endsWith('/me/')) {
            return http.Response(
              jsonEncode({'detail': 'Invalid or expired Google sign-in.'}),
              401,
            );
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      expect(calls.any((c) => c.endsWith('/me/')), isTrue);
      expect(restored.isSignedIn, isFalse);
      expect(restored.isDemo, isFalse);
      expect(restored.role, isNull);
      expect(restored.demoShopSlug, isNull);
      expect(restored.error, 'Your session expired. Please sign in again.');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('is_signed_in'), isNull);
      expect(prefs.getBool('is_demo'), isNull);
      expect(prefs.getString('app_token'), isNull);
      expect(prefs.getString('demo_shop'), isNull);
      expect(prefs.getString('active_tenant_id'), isNull);
    });

    test('network error during Demo Mode restore keeps session and leaves role null',
        () async {
      SharedPreferences.setMockInitialValues({
        'is_signed_in': true,
        'is_demo': true,
        'app_token': 'demo.valid',
        'demo_shop': 'demo-abc',
        'active_tenant_id': 'demo-abc',
        'user_email': 'demo@washnlaundry.com',
        'user_name': 'Demo Owner',
      });

      late AuthProvider restored;
      await withOfflineHttp(() async {
        restored = AuthProvider();
        await waitForInit(restored);
      });

      expect(restored.isSignedIn, isTrue);
      expect(restored.isDemo, isTrue);
      expect(restored.role, isNull);
      expect(restored.roleError, isNotNull);
    });

    test('signOut clears both the in-memory and persisted session', () async {
      final auth = AuthProvider();
      await Future<void>.delayed(Duration.zero);
      await withFakeDemoServer(auth.signInAsDemo);
      expect(auth.isSignedIn, isTrue);

      final calls = <String>[];
      await withFakeDemoServer(auth.signOut, calls: calls);
      // Logging out of Demo Mode destroys the server-side sandbox.
      expect(calls.any((c) => c.endsWith('/demo/end/')), isTrue);

      expect(auth.isSignedIn, isFalse);
      expect(auth.userEmail, isNull);
      expect(auth.userName, isNull);

      final restored = AuthProvider();
      await Future<void>.delayed(Duration.zero);
      expect(restored.isSignedIn, isFalse);
    });
  });

  group('LoginScreen', () {
    testWidgets('shows the brand and a sign-in affordance', (tester) async {
      await tester.pumpWidget(host(AuthProvider(), const LoginScreen()));
      await tester.pumpAndSettle();

      // The wordmark is one RichText spanning both halves.
      expect(find.text('WashNLaundry', findRichText: true), findsOneWidget);
      expect(find.text('Sign in to manage your shop'), findsOneWidget);
      // No --dart-define=GOOGLE_CLIENT_ID in the test runner, so
      // AuthProvider.isConfigured is false — the Google button is omitted
      // rather than shown stuck (the web GIS button never finishes
      // "Getting ready" without a real client ID), leaving Demo Mode's
      // Email/Password form as the only sign-in affordance.
      expect(find.text('Sign in with Google'), findsNothing);
      expect(find.text('Email'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
    });

    testWidgets('matches the real page minus Apple, wired to Demo Mode', (tester) async {
      await tester.pumpWidget(host(AuthProvider(), const LoginScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign In'), findsWidgets); // tab label + primary button
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Continue with Apple'), findsNothing);
      expect(find.text('Try Demo Mode'), findsOneWidget);
    });

    testWidgets('the Sign In button validates instead of faking a Demo login',
        (tester) async {
      final auth = AuthProvider();
      await tester.pumpWidget(host(auth, const LoginScreen()));
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
      await tester.pump();

      expect(find.text('Enter your email and password.'), findsOneWidget);
      expect(auth.isSignedIn, isFalse);
    });

    testWidgets('the phone field takes digits only, at most 10', (tester) async {
      await tester.pumpWidget(host(AuthProvider(), const LoginScreen()));
      await tester.pump();
      await tester.tap(find.text('Create Account'));
      await tester.pump();

      final phone = find.byType(TextField).at(1); // email, phone, password
      await tester.enterText(phone, 'me@x.com 98-765+43210 99');
      await tester.pump();
      expect(tester.widget<TextField>(phone).controller!.text, '9876543210');
    });

    test('a valid mobile is exactly 10 digits starting 6-9', () {
      expect(LoginScreen.isValidMobile('9876543210'), isTrue);
      expect(LoginScreen.isValidMobile('6000000000'), isTrue);
      expect(LoginScreen.isValidMobile('5876543210'), isFalse); // bad first digit
      expect(LoginScreen.isValidMobile('987654321'), isFalse); // 9 digits
      expect(LoginScreen.isValidMobile('98765abc10'), isFalse);
      expect(LoginScreen.isValidMobile(''), isFalse);
    });

    test('Demo Mode is hidden on the customer site only', () {
      expect(LoginScreen.showDemoOn('app.washnlaundry.com'), isTrue);
      expect(LoginScreen.showDemoOn('localhost'), isTrue);
      expect(LoginScreen.showDemoOn(''), isTrue);
      expect(LoginScreen.showDemoOn('customer.washnlaundry.com'), isFalse);
      expect(LoginScreen.showDemoOn('Customer.WashNLaundry.com'), isFalse);
    });
  });
}
