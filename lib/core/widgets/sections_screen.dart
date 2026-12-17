/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2026 - 2026 wger Team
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
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/core/widgets/view_switch.dart';

/// A tab of several sections: the title with the pill switch under it, a swipe or the
/// switch changes the section. All stay alive, so each keeps its scroll position.
class SectionsScreen extends StatefulWidget {
  final String title;
  final List<PillSegment> sections;
  final List<Widget> children;

  /// The menu of the whole tab, next to the title
  final List<Widget> actions;

  const SectionsScreen({
    super.key,
    required this.title,
    required this.sections,
    required this.children,
    this.actions = const [],
  });

  @override
  State<SectionsScreen> createState() => _SectionsScreenState();
}

class _SectionsScreenState extends State<SectionsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: widget.sections.length, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: widget.actions,
        bottom: ViewSwitch(controller: _tabs, sections: widget.sections),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [for (final child in widget.children) _KeepAlive(child)],
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  final Widget child;

  const _KeepAlive(this.child);

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
