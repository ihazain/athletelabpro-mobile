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

import 'package:material_ui/material_ui.dart';

/// Search fields as on the web: a pill with a soft fill and the search icon, no outline
/// until focused. The text stays as the hint, so the field looks the same empty or filled.
InputDecoration pillSearchDecoration(
  BuildContext context, {
  required String hint,
  Widget? suffixIcon,
  int? errorMaxLines,
}) {
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder pill([BorderSide side = BorderSide.none]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: side);
  return InputDecoration(
    hintText: hint,
    prefixIcon: const Icon(Icons.search),
    suffixIcon: suffixIcon,
    errorMaxLines: errorMaxLines,
    filled: true,
    fillColor: scheme.onSurface.withValues(alpha: 0.05),
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
    border: pill(),
    enabledBorder: pill(),
    focusedBorder: pill(BorderSide(color: scheme.primary, width: 1.5)),
    errorBorder: pill(BorderSide(color: scheme.error)),
    focusedErrorBorder: pill(BorderSide(color: scheme.error, width: 1.5)),
  );
}
