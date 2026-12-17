/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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

import 'package:material_ui/material_ui.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/features/auth/widgets/auth_card.dart';
import 'package:wger/features/auth/widgets/drawn_logo.dart';
import 'package:wger/theme/brand_overlay.dart';
import 'package:wger/theme/theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen();

  static const routeName = '/auth';

  /// The intro runs once per app start, not again after a logout
  static bool introPlayed = false;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  // Lines draw in, then the logo glides up and the form fades in
  static const _intro = Duration(milliseconds: 2300);
  static const _drawEnd = 0.62;
  static const _moveStart = 0.58;

  late final AnimationController _controller = AnimationController(vsync: this, duration: _intro);

  static const _logoSize = 126.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) {
      return;
    }
    if (AuthScreen.introPlayed || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      AuthScreen.introPlayed = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _phase(double t, double start, double end, Curve curve) =>
      curve.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final deviceSize = MediaQuery.sizeOf(context);

    // Brand blue over the whole screen with the website's soft light and film grain,
    // independent of the theme and of dynamic colors, like the app icon.
    final vmax = deviceSize.longestSide / 100;
    final logoTop = 0.15 * deviceSize.height;
    // Where the logo is drawn: the middle of the screen
    final introShift = (deviceSize.height - _logoSize) / 2 - logoTop;

    return Scaffold(
      backgroundColor: wgerPrimaryButtonColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          BrandGlow(
            color: wgerPrimaryColorLight,
            opacity: 0.55,
            size: 80 * vmax,
            top: -30 * vmax,
            left: -30 * vmax,
          ),
          BrandGlow(
            color: const Color(0xff1e3a8a),
            opacity: 0.6,
            size: 75 * vmax,
            bottom: -28 * vmax,
            right: -30 * vmax,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(BrandOverlay.grainDark),
                repeat: ImageRepeat.repeat,
                alignment: Alignment.topLeft,
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              final draw = _phase(t, 0, _drawEnd, Curves.linear);
              final move = _phase(t, _moveStart, 1, Curves.easeInOutCubic);
              // Only once the logo has nearly left the place of the form
              final reveal = _phase(t, _moveStart + 0.26, 1, Curves.easeOutCubic);
              return SingleChildScrollView(
                child: SizedBox(
                  height: deviceSize.height,
                  width: deviceSize.width,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(height: logoTop),
                      Transform.translate(
                        offset: Offset(0, introShift * (1 - move)),
                        child: Transform.scale(
                          scale: 1.25 - 0.25 * move,
                          child: DrawnLogo(progress: draw, size: _logoSize),
                        ),
                      ),
                      // The form fades in and rises while the logo takes its place
                      Expanded(
                        child: IgnorePointer(
                          ignoring: reveal < 1,
                          child: Opacity(
                            opacity: reveal,
                            child: Transform.translate(
                              offset: Offset(0, 28 * (1 - reveal)),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: Column(
              children: [
                Padding(
                  // Closer to the card than to the logo
                  padding: const EdgeInsets.fromLTRB(24, 30, 24, 14),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      BRAND_NAME,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                const Flexible(child: AuthCard()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
