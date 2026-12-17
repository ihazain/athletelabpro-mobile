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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/core/helpers.dart' show makePageUri;
import 'package:wger/core/misc.dart';
import 'package:wger/core/network/auth_notifier.dart';
import 'package:wger/core/wide_screen_wrapper.dart';
import 'package:wger/core/widgets/dashboard/status.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

import 'log_overview.dart';

class AboutPage extends ConsumerWidget {
  static String routeName = '/AboutPage';

  const AboutPage({super.key});

  Widget _buildSectionSpacer() => const SizedBox(height: 28.0);

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _link(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool external = true,
  }) {
    return ListTile(
      key: key,
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Icon(external ? Icons.arrow_outward : Icons.chevron_right),
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
    );
  }

  String _mailto(String subject, String body) {
    return Uri(
      scheme: 'mailto',
      path: CONTACT_EMAIL,
      query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
    ).toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider).value;
    final i18n = AppLocalizations.of(context);
    final today = DateTime.now();
    final serverUrl = authState?.serverUrl ?? DEFAULT_SERVER_PROD;
    final appVersion = authState?.applicationVersion?.version ?? 'N/A';
    final serverVersion = authState?.serverVersion ?? 'N/A';
    final versions = 'App: $appVersion\nServer: $serverVersion';

    return Scaffold(
      appBar: AppBar(title: Text(i18n.aboutPageTitle)),
      body: WidescreenWrapper(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/logo.png',
                    width: 60,
                    semanticLabel: '$BRAND_NAME logo',
                  ),
                  const SizedBox(width: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        BRAND_NAME,
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
                      ),
                      Text(versions, style: Theme.of(context).textTheme.bodySmall),
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          '\u{a9} ${today.year} $BRAND_COMPANY',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              _buildSectionSpacer(),
              Text(i18n.aboutAppText),

              _buildSectionSpacer(),
              _buildSectionHeader(context, i18n.aboutContactTitle),
              _link(
                context,
                icon: Icons.forum_outlined,
                title: i18n.aboutRequestTitle,
                subtitle: i18n.aboutRequestSubtitle,
                onTap: () => launchURL(makePageUri(serverUrl, REQUEST_PATH).toString(), context),
              ),
              _link(
                context,
                icon: Icons.mail_outline,
                title: i18n.aboutEmailTitle,
                subtitle: CONTACT_EMAIL,
                onTap: () => launchURL(
                  _mailto('$BRAND_NAME: Support', '\n\n---\n$versions'),
                  context,
                ),
              ),
              _link(
                context,
                icon: Icons.public,
                title: i18n.aboutCompanyTitle,
                subtitle: 'zrlab.pro',
                onTap: () => launchURL(COMPANY_URL, context),
              ),

              _buildSectionSpacer(),
              _buildSectionHeader(context, i18n.athleteStatus),
              _link(
                context,
                key: const ValueKey('about-status-method'),
                icon: Icons.insights_outlined,
                title: i18n.statusMethod,
                external: false,
                onTap: () => showStatusMethod(context),
              ),

              _buildSectionSpacer(),
              _buildSectionHeader(context, i18n.aboutSourceTitle),
              Text(i18n.aboutSourceText),
              _link(
                context,
                icon: Icons.code,
                title: i18n.aboutSourceRequest,
                subtitle: CONTACT_EMAIL,
                onTap: () => launchURL(
                  _mailto('$BRAND_NAME: Source code request', versions),
                  context,
                ),
              ),

              _buildSectionSpacer(),
              _buildSectionHeader(context, i18n.aboutLegalTitle),
              _link(
                context,
                icon: Icons.gavel_outlined,
                title: i18n.aboutTermsTitle,
                onTap: () => launchURL(
                  makePageUri(serverUrl, TERMS_OF_SERVICE_PATH).toString(),
                  context,
                ),
              ),
              _link(
                context,
                icon: Icons.privacy_tip_outlined,
                title: i18n.aboutPrivacyTitle,
                onTap: () => launchURL(
                  makePageUri(serverUrl, PRIVACY_POLICY_PATH).toString(),
                  context,
                ),
              ),
              _link(
                context,
                icon: Icons.article_outlined,
                title: i18n.aboutViewLicensesTitle,
                external: false,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: '$BRAND_NAME (based on wger, AGPL-3.0)',
                  applicationVersion: 'App: $appVersion / Server: $serverVersion',
                  applicationLegalese:
                      '\u{a9} ${today.year} $BRAND_COMPANY\n'
                      '\u{a9} wger contributors',
                ),
              ),
              _link(
                context,
                icon: Icons.bug_report_outlined,
                title: i18n.applicationLogs,
                external: false,
                onTap: () => Navigator.of(context).pushNamed(LogOverviewPage.routeName),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
