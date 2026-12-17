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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/core/error_dialogs.dart';
import 'package:wger/core/errors.dart';
import 'package:wger/core/exceptions/http_exception.dart';
import 'package:wger/core/exceptions/mfa_required_exception.dart';
import 'package:wger/core/network/auth_notifier.dart';
import 'package:wger/core/network/auth_state.dart';
import 'package:wger/core/widgets/server_config_warning_dialog.dart';
import 'package:wger/features/auth/screens/mfa_challenge_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/theme/theme.dart';

import 'confirm_password_field.dart';
import 'email_field.dart';
import 'password_field.dart';
import 'refresh_token_field.dart';
import 'username_field.dart';

enum AuthMode {
  register,
  login,
}

class AuthCard extends ConsumerStatefulWidget {
  const AuthCard();

  @override
  _AuthCardState createState() => _AuthCardState();
}

class _AuthCardState extends ConsumerState<AuthCard> {
  WgerHttpException? _httpError;
  final GlobalKey<FormState> _formKey = GlobalKey();

  final AuthMode _authMode = AuthMode.login;

  bool _showNetworkError = false;
  // Live validation is suppressed until the user taps submit at least once,
  // so an untouched form shows no error messages.
  bool _autoValidate = false;
  final bool _useUsernameAndPassword = true;
  var _isLoading = false;

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _password2Controller = TextEditingController();
  final _emailController = TextEditingController();
  // Always the Athlete Lab Pro server: no server choice on the login screen.
  final _serverUrlController = TextEditingController(text: DEFAULT_SERVER_PROD);
  final _refreshTokenController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _password2Controller.dispose();
    _emailController.dispose();
    _serverUrlController.dispose();
    _refreshTokenController.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    // From the first submit attempt on, validators run live as the user fixes
    // each field — but not before.
    setState(() {
      _autoValidate = true;
    });
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    var serverUrl = _serverUrlController.text.trim();
    if (serverUrl.endsWith('/')) {
      serverUrl = serverUrl.substring(0, serverUrl.length - 1);
    }

    try {
      final authNotifier = ref.read(authProvider.notifier);
      // Login existing user
      late LoginActions res;
      if (_authMode == AuthMode.login) {
        res = await authNotifier.login(
          _usernameController.text,
          _passwordController.text,
          serverUrl,
          _refreshTokenController.text,
        );

        // Register new user
      } else {
        res = await authNotifier.register(
          username: _usernameController.text,
          password: _passwordController.text,
          email: _emailController.text,
          serverUrl: serverUrl,
          locale: Localizations.localeOf(context).languageCode,
        );
      }

      // The "update required" screens are handled reactively by main.dart's
      // _getHomeScreen, which swaps the home screen on the auth status.
      if (context.mounted && res == LoginActions.proceed) {
        final showWarning = ref.read(authProvider).value?.serverConfigWarning ?? false;
        if (showWarning && context.mounted) {
          showServerConfigWarning(context);
          ref.read(authProvider.notifier).clearServerConfigWarning();
        }
      }
    } on MfaRequiredException catch (e) {
      if (context.mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MfaChallengeScreen(
              sessionToken: e.sessionToken,
              serverUrl: serverUrl,
              availableFactors: e.availableFactors,
            ),
          ),
        );
      }
    } on WgerHttpException catch (error) {
      if (context.mounted) {
        setState(() {
          _httpError = error;
          _showNetworkError = false;
        });
      }
    } catch (error) {
      // Login is inherently online, but surface an unreachable server as a
      // friendly message instead of crashing to the red error screen.
      if (isNetworkError(error) && context.mounted) {
        setState(() {
          _showNetworkError = true;
          _httpError = null;
        });
      } else {
        rethrow;
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final deviceSize = MediaQuery.sizeOf(context);

    // Involuntary logout (expired/revoked tokens): tell the user why they
    // are looking at the login form. The transient snackbar shown at the
    // moment of the logout is easy to miss, this hint persists until the
    // next login.
    final sessionExpired = ref.watch(
      authProvider.select((s) => s.value?.sessionExpired ?? false),
    );

    Widget errorMessage = const SizedBox.shrink();
    if (_httpError != null) {
      errorMessage = FormHttpErrorsWidget(_httpError!);
    } else if (_showNetworkError) {
      errorMessage = Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          i18n.errorCouldNotConnectToServer,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24.0),
      ),
      elevation: 12.0,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      child: Container(
        width: deviceSize.width * 0.9,
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
        child: Form(
          key: _formKey,
          autovalidateMode: _autoValidate
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: SingleChildScrollView(
            child: AutofillGroup(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Text(
                      i18n.login,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  if (sessionExpired && _authMode == AuthMode.login)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        i18n.sessionExpired,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.primary),
                      ),
                    ),
                  errorMessage,
                  if (_useUsernameAndPassword) UsernameField(controller: _usernameController),
                  if (_authMode == AuthMode.register) EmailField(controller: _emailController),
                  const SizedBox(height: 16),
                  if (_useUsernameAndPassword)
                    PasswordField(
                      controller: _passwordController,
                      enforceMinLength: _authMode == AuthMode.register,
                    ),

                  if (_authMode == AuthMode.register)
                    ConfirmPasswordField(
                      controller: _password2Controller,
                      passwordController: _passwordController,
                    ),

                  if (_authMode == AuthMode.login && !_useUsernameAndPassword)
                    RefreshTokenField(controller: _refreshTokenController),

                  const SizedBox(height: 24),
                  // Bespoke submit:  the shared FormSubmitButton only surfaces
                  // WgerHttpException and has no style override, so it is
                  // intentionally not used here.
                  //
                  // Never gated on the network status: the login attempt is
                  // the better probe and a wrong status would lock the user
                  // out of the app. A failure lands in the error message
                  // above.
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      key: const Key('actionButton'),
                      onPressed: () {
                        if (!_isLoading) {
                          _submit(context);
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: wgerPrimaryColor,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        elevation: 3,
                        shadowColor: wgerPrimaryColor.withValues(alpha: 0.55),
                      ),
                      child: _isLoading
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _authMode == AuthMode.register
                                      ? i18n.register
                                      : (_useUsernameAndPassword
                                            ? i18n.login
                                            : i18n.signInWithToken),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward, size: 20),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
