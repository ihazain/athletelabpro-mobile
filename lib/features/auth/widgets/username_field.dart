/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2026 wger Team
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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/features/auth/widgets/auth_field_style.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class UsernameField extends StatelessWidget {
  final TextEditingController controller;

  const UsernameField({required this.controller, super.key});

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      key: const Key('inputUsername'),
      decoration: authInputDecoration(context),
      autofillHints: const [AutofillHints.username],
      controller: controller,
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.emailAddress,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return AppLocalizations.of(context).invalidUsername;
        }
        if (!RegExp(r'^[\w.@+-]+$').hasMatch(value)) {
          return AppLocalizations.of(context).usernameValidChars;
        }
        return null;
      },
      inputFormatters: [
        FilteringTextInputFormatter.deny(RegExp(r'\s')),
      ],
    );
    return AuthLabelledField(label: AppLocalizations.of(context).username, child: field);
  }
}
