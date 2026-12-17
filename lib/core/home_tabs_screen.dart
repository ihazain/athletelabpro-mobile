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

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/body_nutrition_screen.dart';
import 'package:wger/core/dashboard.dart';
import 'package:wger/core/home_tab.dart';
import 'package:wger/core/material.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/core/widgets/glass_nav_bar.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/features/account/providers/timezone_sync.dart';
import 'package:wger/features/calendar/screens/calendar_screen.dart';
import 'package:wger/features/calendar/widgets/upcoming_events.dart';
import 'package:wger/features/health/providers/health_sync.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/features/nutrition/widgets/drink_sheet.dart';
import 'package:wger/features/nutrition/widgets/fuel_calculator.dart';
import 'package:wger/features/routines/screens/training_screen.dart';
import 'package:wger/features/teams/coach_chat_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class HomeTabsScreen extends ConsumerStatefulWidget {
  const HomeTabsScreen({super.key});

  static const routeName = '/dashboard2';

  @override
  ConsumerState<HomeTabsScreen> createState() => _HomeTabsScreenState();
}

class _HomeTabsScreenState extends ConsumerState<HomeTabsScreen>
    with SingleTickerProviderStateMixin {
  bool _isWideScreen = false;

  @override
  void initState() {
    super.initState();

    // Pull any new readings from Apple Health / Health Connect once the app is
    // open. A no-op unless the user enabled it in the settings, and unless the
    // last sync is long enough ago.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(healthSyncProvider.notifier).syncIfDue();

      // Report the device timezone to the profile, so the server calculates
      // streaks and trophies in the user's own zone. A no-op when unchanged.
      ref.read(timezoneSyncProvider).reportIfNeeded();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final size = MediaQuery.sizeOf(context);
    _isWideScreen = size.width > MATERIAL_XS_BREAKPOINT;
  }

  void _onItemTapped(int index) {
    ref.read(homeTabProvider.notifier).show(HomeTab.values[index]);
  }

  /// The tabs in the bar; the others open from the + beside it
  static const barTabs = [HomeTab.home, HomeTab.training, HomeTab.journal];

  /// The places behind the +: the other tabs and the chat with the coaches
  final _moreKey = GlobalKey();

  /// The further pages rise as a list out of the + button, like the menu of the web app;
  /// the + turns into a cross that closes it
  void _showMore(
    BuildContext context,
    List<GlassNavItem> items,
    HomeTab current, {
    required bool unread,
  }) {
    final i18n = AppLocalizations.of(context);
    final box = _moreKey.currentContext?.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(context);
    final origin = box == null
        ? Rect.fromLTWH(screen.width - 72, screen.height - 96, 56, 56)
        : box.localToGlobal(Offset.zero) & box.size;

    final entries = <(Key, Widget, String, VoidCallback, bool)>[
      for (final tab in HomeTab.values)
        if (!barTabs.contains(tab))
          (
            ValueKey('nav-more-${tab.name}'),
            FaIcon(items[tab.index].icon, size: 17),
            items[tab.index].label,
            () => _onItemTapped(tab.index),
            tab == current,
          ),
      (
        const ValueKey('nav-more-coaches'),
        Badge(
          isLabelVisible: unread,
          smallSize: 8,
          child: const Icon(Icons.forum_outlined, size: 19),
        ),
        i18n.coachChatTitle,
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CoachChatScreen()),
        ),
        false,
      ),
      (
        const ValueKey('nav-more-drink'),
        const Icon(Icons.local_drink_rounded, size: 20),
        i18n.drinkAdd,
        () => showDrinkSheet(context),
        false,
      ),
      (
        const ValueKey('nav-more-fuel'),
        const Icon(Icons.bolt_rounded, size: 20),
        i18n.fuelTitle,
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const FuelCalculatorScreen()),
        ),
        false,
      ),
    ];

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: i18n.navMore,
      barrierColor: Colors.black.withValues(alpha: 0.12),
      transitionDuration: const Duration(milliseconds: 420),
      // The entries are drawn without blur so the rise stays smooth
      pageBuilder: (menu, animation, _) {
        void close() => Navigator.of(menu).pop();
        return Stack(
          children: [
            Positioned(
              right: screen.width - origin.right,
              bottom: screen.height - origin.top + 12,
              child: Column(
                key: const ValueKey('nav-more-menu'),
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (index, (key, icon, label, onTap, on)) in entries.indexed)
                    _RisingEntry(
                      animation: animation,
                      // The entry nearest the button comes first
                      order: entries.length - 1 - index,
                      count: entries.length,
                      child: _MoreEntry(
                        key: key,
                        icon: icon,
                        label: label,
                        selected: on,
                        onTap: () {
                          close();
                          onTap();
                        },
                      ),
                    ),
                ],
              ),
            ),
            Positioned.fromRect(
              rect: origin,
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) => Transform.rotate(
                  angle: Curves.easeOutBack.transform(animation.value) * math.pi / 4,
                  child: GlassNavButton(
                    key: const ValueKey('glass-nav-more-close'),
                    icon: Icons.add_rounded,
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onTap: close,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// In the order of [HomeTab]
  final _screenList = [
    const DashboardScreen(),
    const CalendarScreen(),
    const TrainingScreen(),
    const BodyNutritionScreen(),
    const JournalScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final selectedIndex = ref.watch(homeTabProvider).index;
    // The icons of the web sidebar (Font Awesome), so app and web read alike
    final icons = {
      HomeTab.home: FontAwesomeIcons.house,
      HomeTab.calendar: FontAwesomeIcons.calendarDays,
      HomeTab.training: FontAwesomeIcons.dumbbell,
      HomeTab.bodyNutrition: FontAwesomeIcons.weightScale,
      HomeTab.journal: FontAwesomeIcons.bookOpen,
    };
    final labels = {
      HomeTab.home: i18n.todayInFocus,
      HomeTab.calendar: i18n.calendar,
      HomeTab.training: i18n.labelBottomNavWorkout,
      HomeTab.bodyNutrition: i18n.bodyAndNutrition,
      HomeTab.journal: i18n.journal,
    };
    GlassNavItem item(HomeTab tab) =>
        GlassNavItem(icons[tab]!, labels[tab]!, prominent: tab == HomeTab.home);
    final items = [for (final tab in HomeTab.values) item(tab)];
    final current = HomeTab.values[selectedIndex];

    /// Navigation bar for narrow screens: the daily three in the pill, the rest behind
    /// the round + beside it
    Widget getNavigationBar() {
      final chat = ref.watch(coachChatProvider).value;
      final seen = ref.watch(coachNotesSeenProvider).value;
      final unread = chat != null && seen != null && unreadCoachNotes(chat, seen).isNotEmpty;
      return GlassNavBar(
        items: [for (final tab in barTabs) item(tab)],
        selectedIndex: barTabs.indexOf(current),
        onSelected: (index) => _onItemTapped(barTabs[index].index),
        trailing: KeyedSubtree(
          key: _moreKey,
          child: GlassNavButton(
            key: const ValueKey('glass-nav-more'),
            icon: Icons.add_rounded,
            tooltip: i18n.navMore,
            selected: !barTabs.contains(current),
            badge: unread,
            onTap: () => _showMore(context, items, current, unread: unread),
          ),
        ),
      );
    }

    /// Navigation rail for wide screens
    Widget getNavigationRail() {
      return NavigationRail(
        selectedIndex: selectedIndex,
        onDestinationSelected: _onItemTapped,
        labelType: NavigationRailLabelType.all,
        scrollable: true,
        destinations: [
          for (final item in items)
            NavigationRailDestination(
              icon: FaIcon(item.icon, size: 20),
              label: Text(item.label),
            ),
        ],
      );
    }

    // The bar floats: the tabs scroll behind it and pad their end by its height
    return Scaffold(
      extendBody: !_isWideScreen,
      body: Row(
        children: [
          if (_isWideScreen) getNavigationRail(),
          Expanded(
            child: Builder(
              // The floating bar counts as the bottom edge for the tabs' own buttons too:
              // a FAB keeps clear of the view padding, the lists of the padding
              builder: (context) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(
                    viewPadding: media.viewPadding.copyWith(
                      bottom: math.max(media.viewPadding.bottom, media.padding.bottom),
                    ),
                  ),
                  child: CalendarReminders(child: _screenList.elementAt(selectedIndex)),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isWideScreen ? null : getNavigationBar(),
    );
  }
}

/// One entry of the + menu: rises from below and fades in, one after the other
class _RisingEntry extends StatelessWidget {
  final Animation<double> animation;
  final int order;
  final int count;
  final Widget child;

  const _RisingEntry({
    required this.animation,
    required this.order,
    required this.count,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final start = (order * 0.08).clamp(0.0, 0.4);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Interval(start, (start + 0.6).clamp(0.0, 1.0), curve: Curves.easeOutQuint),
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(curved),
        child: ScaleTransition(
          alignment: Alignment.bottomRight,
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: Padding(padding: const EdgeInsets.only(top: 10), child: child),
        ),
      ),
    );
  }
}

/// A glass pill with the page's name and icon
class _MoreEntry extends StatelessWidget {
  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MoreEntry({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final foreground = selected ? pillSelectedColor(scheme) : scheme.onSurface;
    // The pill is its own Material: the press highlight stays inside the stadium shape
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
            blurRadius: 24,
            spreadRadius: -8,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: selected
            ? pillThumbColor(scheme)
            : (isDark ? scheme.surfaceContainerHighest : Colors.white),
        shape: StadiumBorder(
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 18, 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 12),
                IconTheme(
                  data: IconThemeData(color: foreground),
                  child: SizedBox(width: 22, child: Center(child: icon)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
