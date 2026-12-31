import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';

const _repo = 'https://github.com/RetroPeter/CouchOwl';

/// Über: Herkunft, Unterstützung, Lizenz, Zweckbestimmung, Datenschutz und Impressum,
/// im gleichen Aufbau wie bei den anderen Programmen von RetroPeter. Alles mittig.
class AboutPanel extends StatelessWidget {
  const AboutPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final session = context.app.session;
    final heading = Theme.of(context).textTheme.titleMedium;
    final body = TextStyle(
      height: 1.5,
      color: skin.text.withValues(alpha: .85),
    );
    final notes = [
      (l.aboutNote1Title, l.aboutNote1Text),
      (l.aboutNote2Title, l.aboutNote2Text),
      (l.aboutNote3Title, l.aboutNote3Text),
      (l.aboutNote4Title, l.aboutNote4Text),
      (l.aboutNote5Title, l.aboutNote5Text),
      (l.aboutNote6Title, l.aboutNote6Text),
    ];
    const divider = Divider(height: 40);
    return DefaultTextStyle.merge(
      textAlign: TextAlign.center,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              const SizedBox(height: 8),
              const BrandLogo(height: 64),
              const SizedBox(height: 12),
              Text(
                [
                  l.appVersion(appVersion),
                  l.serverVersion(session.system?.version ?? l.unknownValue),
                ].join(' · '),
                style: TextStyle(color: skin.muted),
              ),
              const SizedBox(height: 4),
              SelectableText(
                session.origin,
                style: TextStyle(fontSize: 13, color: skin.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text('© 2026 Peter Schäfer (RetroPeter)'),
              _Links([('www.RetroPeter.de', 'https://www.retropeter.de')]),
              divider,
              Text(l.aboutCoffee(appName), style: body),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFDD00),
                  foregroundColor: Colors.black,
                ),
                onPressed: () =>
                    _open('https://www.buymeacoffee.com/RetroPeter'),
                icon: const Icon(Icons.coffee_outlined),
                label: const Text('Buy me a coffee'),
              ),
              divider,
              Text(l.aboutLicence, style: body),
              _Links([
                (l.aboutSource, _repo),
                (l.aboutReport, '$_repo/issues'),
              ]),
              TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: appName,
                  applicationVersion: appVersion,
                ),
                child: Text(l.aboutLicenses),
              ),
              const SizedBox(height: 8),
              // Die Quellen verlangen, dass man sie nennt
              Text(
                l.aboutAttribution,
                style: TextStyle(fontSize: 13, height: 1.5, color: skin.muted),
              ),
              divider,
              Text(l.aboutNotesTitle, style: heading),
              const SizedBox(height: 12),
              for (final (title, text) in notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text.rich(
                    TextSpan(
                      style: body,
                      children: [
                        TextSpan(
                          text: '$title ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: text),
                      ],
                    ),
                  ),
                ),
              divider,
              Text(l.privacyTitle, style: heading),
              const SizedBox(height: 12),
              for (final text in [
                if (kIsWeb) l.privacyWeb else ...[l.privacy1, l.privacy2],
                l.privacy3,
                l.privacy4,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(text, style: body),
                ),
              divider,
              Text(l.imprintTitle, style: heading),
              const SizedBox(height: 12),
              Text(
                '${l.imprintProvider}:\n\nPeter Schäfer\nMartin-Luther-Straße 6\n'
                '72108 Rottenburg am Neckar\n${l.imprintCountry}',
                style: body,
              ),
              _Links([
                (
                  l.localeName == 'de' ? '0171 1406028' : '+49 171 1406028',
                  'tel:+491711406028',
                ),
                ('info@retropeter.de', 'mailto:info@retropeter.de'),
              ]),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _Links extends StatelessWidget {
  const _Links(this.links);

  final List<(String, String)> links;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    children: [
      for (final (label, url) in links)
        TextButton(onPressed: () => _open(url), child: Text(label)),
    ],
  );
}

Future<void> _open(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
