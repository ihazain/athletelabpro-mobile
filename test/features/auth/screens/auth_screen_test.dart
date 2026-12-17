/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
 *
 * wger Workout Manager is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Affero General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Affero General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/http.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/network/secure_token_storage.dart';
import 'package:wger/core/shared_preferences.dart';
import 'package:wger/features/auth/screens/auth_screen.dart';
import 'package:wger/features/auth/screens/mfa_challenge_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../helpers/fake_auth_environment.dart';
import '../../../helpers/fake_connectivity.dart';
import 'auth_screen_test.mocks.dart';

/// A [NetworkStatus] that is offline without going through any probe.
class _OfflineNetworkStatus extends NetworkStatus {
  @override
  bool build() => false;
}

@GenerateMocks([http.Client, SecureTokenStorage])
void main() {
  // The screen itself no longer gates on the network status, but the auth
  // flow still reaches networkStatusProvider, so keep the connectivity
  // platform stubbed instead of relying on the notifier never being built.
  installFakeConnectivity();
  // Installs the prefs/PackageInfo fakes and clears the store between tests,
  // so values a test writes (e.g. PREFS_LAST_SERVER) don't leak into the next.
  installFakeAuthEnvironment();

  late MockClient mockClient;
  late MockSecureTokenStorage mockSecureStorage;

  final Uri tHeadlessLogin = Uri(
    scheme: 'https',
    host: 'lab.zrlab.pro',
    path: '/allauth/app/v1/auth/login',
  );
  final Uri tHeadlessSignup = Uri(
    scheme: 'https',
    host: 'lab.zrlab.pro',
    path: '/allauth/app/v1/auth/signup',
  );

  /// Headless envelope carrying a sham JWT. The signature segment is not
  /// validated client-side, so any three-dot string works.
  Map<String, dynamic> headlessAuthOk() => {
    'status': 200,
    'data': {},
    'meta': {
      'access_token': 'header.payload.signature',
      'refresh_token': 'refresh-token-${DateTime.now().microsecondsSinceEpoch}',
    },
  };

  Widget getWidget({List<Override> overrides = const []}) {
    return ProviderScope(
      overrides: [
        authHttpClientProvider.overrideWithValue(mockClient),
        secureTokenStorageProvider.overrideWithValue(mockSecureStorage),
        ...overrides,
      ],
      child: const MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: AuthScreen(),
      ),
    );
  }

  setUp(() async {
    // The default server was used last
    await PreferenceHelper.asyncPref.setString(
      PREFS_LAST_SERVER,
      json.encode({'serverUrl': DEFAULT_SERVER_PROD}),
    );
    mockClient = MockClient();
    mockSecureStorage = MockSecureTokenStorage();
    when(mockSecureStorage.deleteRefreshToken()).thenAnswer((_) async {});
    when(mockSecureStorage.readRefreshToken()).thenAnswer((_) async => null);
    when(mockSecureStorage.writeRefreshToken(any)).thenAnswer((_) async {});

    // Default: online. The offline test overrides this.
    reachabilityCheck = (_, _, _) async => (reachable: true, reason: 'test');

    // Happy-path stubs for the headless login / signup endpoints; tests
    // that exercise error responses override these as needed.
    when(
      mockClient.post(
        tHeadlessLogin,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).thenAnswer((_) => Future(() => Response(json.encode(headlessAuthOk()), 200)));
    when(
      mockClient.post(
        tHeadlessSignup,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).thenAnswer((_) => Future(() => Response(json.encode(headlessAuthOk()), 200)));

    // Default gating GETs report a server new enough for this app, so the
    // pre-flight server-version check lets the login POST proceed
    when(mockClient.get(any)).thenAnswer((_) => Future(() => Response('"99.99.99"', 200)));
    when(
      mockClient.get(any, headers: anyNamed('headers')),
    ).thenAnswer((_) => Future(() => Response('"99.99.99"', 200)));
  });

  group('Login mode', () {
    testWidgets('Login smoke test', (WidgetTester tester) async {
      // Act
      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Assert
      expect(find.text(BRAND_NAME), findsOneWidget);

      // Only the login form: no registration, no server choice, no other sign-in options
      expect(find.textContaining('New to wger?'), findsNothing);
      expect(find.textContaining('Other sign-in options'), findsNothing);

      expect(find.byKey(const Key('inputUsername')), findsOneWidget);
      expect(find.byKey(const Key('inputEmail')), findsNothing);
      expect(find.byKey(const Key('inputPassword')), findsOneWidget);
      expect(find.byKey(const Key('inputServer')), findsNothing);
      expect(find.byKey(const Key('inputPassword2')), findsNothing);
      expect(find.byKey(const Key('actionButton')), findsOneWidget);
      expect(find.byKey(const Key('toggleActionButton')), findsNothing);
      expect(find.byKey(const Key('advancedButton')), findsNothing);
    });

    testWidgets('Username and password start empty', (WidgetTester tester) async {
      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      for (final key in ['inputUsername', 'inputPassword']) {
        final field = tester.widget<TextField>(
          find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField)),
        );
        expect(field.controller!.text, isEmpty, reason: key);
      }
    });

    testWidgets('Login goes to the Athlete Lab Pro server, also after a custom one', (
      WidgetTester tester,
    ) async {
      await PreferenceHelper.asyncPref.setString(
        PREFS_LAST_SERVER,
        json.encode({'serverUrl': 'https://my.server'}),
      );

      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      verify(
        mockClient.post(tHeadlessLogin, headers: anyNamed('headers'), body: anyNamed('body')),
      );
    });

    testWidgets('Login - with username & password - happy path', (WidgetTester tester) async {
      // Arrange
      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Act
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      // Assert
      expect(find.byKey(const ValueKey('inputRefreshToken')), findsNothing);
      expect(find.textContaining('An Error Occurred'), findsNothing);
      verify(mockClient.get(any));
      verify(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: json.encode({'username': 'testuser', 'password': '123456789'}),
        ),
      );
    });

    testWidgets('Login - short password is accepted (no min-length block)', (
      WidgetTester tester,
    ) async {
      // Regression (bug #1): the login form must not enforce a minimum
      // password length, otherwise existing accounts with shorter passwords
      // are locked out.
      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Act
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), 'short');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      // Assert: the form submitted instead of blocking on a length validator.
      expect(find.text('The password is too short'), findsNothing);
      verify(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: json.encode({'username': 'testuser', 'password': 'short'}),
        ),
      );
    });

    testWidgets('Login - a 2FA challenge opens the code screen', (WidgetTester tester) async {
      // The notifier turning the 401 into an MfaRequiredException is covered in
      // auth_notifier_login_test; this is the seam, i.e. that the card catches
      // it and hands the session token and the offered factors on.
      when(
        mockClient.post(tHeadlessLogin, headers: anyNamed('headers'), body: anyNamed('body')),
      ).thenAnswer(
        (_) async => Response(
          json.encode({
            'status': 401,
            'data': {
              'flows': [
                {
                  'id': 'mfa_authenticate',
                  'is_pending': true,
                  'types': ['totp', 'recovery_codes'],
                },
              ],
            },
            'meta': {'session_token': 'flow-handle-xyz', 'is_authenticated': false},
          }),
          401,
        ),
      );

      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      final screen = tester.widget<MfaChallengeScreen>(find.byType(MfaChallengeScreen));
      expect(screen.sessionToken, 'flow-handle-xyz');
      expect(screen.availableFactors, ['totp', 'recovery_codes']);
      expect(find.textContaining('An Error Occurred'), findsNothing);
    });

    testWidgets('Login - wrong username & password', (WidgetTester tester) async {
      // Arrange
      await tester.binding.setSurfaceSize(const Size(1080, 1920));
      tester.view.devicePixelRatio = 1.0;
      final response = {
        'non_field_errors': ['Username or password unknown'],
      };
      when(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: anyNamed('body'),
        ),
      ).thenAnswer((_) => Future(() => Response(json.encode(response), 400)));

      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Act
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      // Assert
      expect(find.textContaining('Non field errors'), findsOne);
      expect(find.textContaining('Username or password unknown'), findsOne);
      verify(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: json.encode({'username': 'testuser', 'password': '123456789'}),
        ),
      );
    });

    testWidgets('Login - server unreachable shows a friendly message', (
      WidgetTester tester,
    ) async {
      // Arrange
      await tester.binding.setSurfaceSize(const Size(1080, 1920));
      tester.view.devicePixelRatio = 1.0;
      // Regression (bug #2): a network error during login must surface as a
      // message, not crash through to the red error screen.
      when(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: anyNamed('body'),
        ),
      ).thenThrow(http.ClientException('SocketException: Connection refused'));

      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Act
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text("Couldn't connect to server"), findsOneWidget);
      expect(tester.takeException(), isNull);
      verify(
        mockClient.post(
          tHeadlessLogin,
          headers: anyNamed('headers'),
          body: json.encode({'username': 'testuser', 'password': '123456789'}),
        ),
      );
    });

    testWidgets('Login stays possible while the status says offline', (WidgetTester tester) async {
      // A wrong offline status must not lock the user out of the app: the
      // login attempt itself is the better probe.
      await tester.binding.setSurfaceSize(const Size(1080, 1920));
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      when(
        mockClient.post(tHeadlessLogin, headers: anyNamed('headers'), body: anyNamed('body')),
      ).thenThrow(http.ClientException('SocketException: Connection refused'));
      await tester.pumpWidget(
        getWidget(overrides: [networkStatusProvider.overrideWith(_OfflineNetworkStatus.new)]),
      );
      await tester.pumpAndSettle();

      final button = tester.widget<FilledButton>(find.byKey(const Key('actionButton')));
      expect(button.onPressed, isNotNull);

      // And a genuinely unreachable server says so instead of staying silent.
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't connect to server"), findsOneWidget);
    });

    testWidgets('Login - server misconfiguration shows a warning dialog', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1080, 1920));
      tester.view.devicePixelRatio = 1.0;
      // The config check only runs once login fully reaches loggedIn, so the
      // version and PowerSync probes must all report a healthy server.
      when(
        mockClient.get(Uri.parse('https://lab.zrlab.pro/api/v2/version/')),
      ).thenAnswer((_) => Future(() => Response('"99.99.99"', 200)));
      when(
        mockClient.get(Uri.parse('https://lab.zrlab.pro/api/v2/min-app-version/')),
      ).thenAnswer((_) => Future(() => Response('"0.0.1"', 200)));
      when(
        mockClient.get(
          Uri.parse('https://lab.zrlab.pro/api/v2/powersync-token'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer(
        (_) => Future(
          () => Response(
            json.encode({'token': 'ps-jwt', 'powersync_url': 'https://ps.example/'}),
            200,
          ),
        ),
      );
      when(
        mockClient.get(Uri.parse('https://ps.example/probes/liveness')),
      ).thenAnswer((_) => Future(() => Response('OK', 200)));
      // _serverConfigSane fetches the exercise list; a `next` URL on a
      // different host than the server flags a reverse-proxy misconfiguration.
      when(
        mockClient.get(
          Uri.parse('https://lab.zrlab.pro/api/v2/exercise/?limit=1'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer(
        (_) => Future(
          () => Response(
            json.encode({'next': 'https://internal.host/api/v2/exercise/?limit=1&offset=1'}),
            200,
          ),
        ),
      );

      await tester.pumpWidget(getWidget());
      await tester.pumpAndSettle();

      // Act
      await tester.enterText(find.byKey(const Key('inputUsername')), 'testuser');
      await tester.enterText(find.byKey(const Key('inputPassword')), '123456789');
      await tester.ensureVisible(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('actionButton')));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Server Configuration Issue'), findsOneWidget);
    });
  });
}
