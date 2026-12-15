import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/google_setup_dialog.dart';

/// Cross-Platform Calendar Setup Wizard: ICS import, Google/Outlook connect,
/// live sync validation, custom calendar colors, and troubleshooting assistant.
class CalendarWizardScreen extends StatefulWidget {
  const CalendarWizardScreen({super.key});

  @override
  State<CalendarWizardScreen> createState() => _CalendarWizardScreenState();
}

class _CalendarWizardScreenState extends State<CalendarWizardScreen> {
  final _icsController = TextEditingController();
  String? _diagnosticMessage;

  static const _sampleIcs = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
SUMMARY:Koshira Imported Study Group
DTSTART:20261215T150000
DTEND:20261215T163000
LOCATION:Library Room 204
DESCRIPTION:Imported via Koshira Calendar Wizard (.ics)
END:VEVENT
END:VCALENDAR''';

  static const _colorSwatches = [
    0xFF10B981,
    0xFF3B82F6,
    0xFF9333EA,
    0xFFEC4899,
    0xFFF59E0B,
    0xFF06B6D4,
  ];

  @override
  void dispose() {
    _icsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final colors = provider.calendarColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar Setup Wizard')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 1. Connect Google & Outlook
          Text('1. Connect Cloud Calendars',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.event_available_rounded,
                      color: Color(colors.googleColor)),
                  title: const Text('Google Calendar & Tasks'),
                  subtitle: Text(
                    provider.oauth.googleConnected
                        ? 'Connected (${provider.oauth.googleEmail})'
                        : 'One-click Google Sign-In · Data stays in your Google account',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => handleGoogleSignInWithFriendlyPrompt(context),
                    child: Text(
                      provider.oauth.googleConnected ? 'Reconnect' : 'Connect',
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.mail_outline_rounded,
                      color: Color(colors.outlookColor)),
                  title: const Text('Microsoft Outlook Calendar'),
                  subtitle: Text(
                    provider.oauth.outlookConnected
                        ? 'Connected (${provider.oauth.outlookEmail})'
                        : 'Optional · Connect your Microsoft Outlook account in Sync Settings',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () async {
                      final ok = await provider.connectOutlookAccount();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Outlook Calendar connected!'
                                  : 'Open Sync Settings to link Microsoft Outlook or import an .ics file below.',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Connect'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. Import Existing Calendar (.ics)
          Text('2. Import Existing Calendar (.ics)',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste any RFC 5545 .ics calendar export (Apple Calendar, Google, Outlook, Canvas/University) to import events immediately.',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _icsController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'BEGIN:VCALENDAR ...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _icsController.text = _sampleIcs),
                        icon: const Icon(Icons.code_rounded, size: 18),
                        label: const Text('Load Sample .ics'),
                      ),
                      FilledButton.icon(
                        onPressed: () async {
                          final imported = await provider.importIcsCalendar(
                            _icsController.text,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  imported > 0
                                      ? 'Imported $imported calendar event(s)!'
                                      : 'No valid VEVENT blocks found in .ics text.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.file_download_done_rounded, size: 18),
                        label: const Text('Import .ics Events'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 3. Calendar Color Management
          Text('3. Calendar Color Management',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ColorPickerRow(
                    label: 'Google Calendar Color',
                    selectedValue: colors.googleColor,
                    swatches: _colorSwatches,
                    onPick: (c) => provider
                        .updateCalendarColors(colors.copyWith(googleColor: c)),
                  ),
                  const Divider(),
                  _ColorPickerRow(
                    label: 'Outlook Calendar Color',
                    selectedValue: colors.outlookColor,
                    swatches: _colorSwatches,
                    onPick: (c) => provider
                        .updateCalendarColors(colors.copyWith(outlookColor: c)),
                  ),
                  const Divider(),
                  _ColorPickerRow(
                    label: 'Koshira Local Color',
                    selectedValue: colors.localColor,
                    swatches: _colorSwatches,
                    onPick: (c) => provider
                        .updateCalendarColors(colors.copyWith(localColor: c)),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 4. Sync Validation & Troubleshooting Assistant
          Text('4. Sync Validation & Troubleshooting',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      await provider.syncCalendars();
                      final v = await provider.verifyGoogleConnectionNow();
                      setState(() {
                        _diagnosticMessage = v != null
                            ? '${v.summary} · Total loaded events: ${provider.events.length}'
                            : '${provider.syncStatusMessage} · Total loaded events: ${provider.events.length}';
                      });
                    },
                    icon: const Icon(Icons.health_and_safety_rounded),
                    label: const Text('Run Live Sync Validation'),
                  ),
                  if (_diagnosticMessage != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(_diagnosticMessage!),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Troubleshooting Assistant'),
                    children: [
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.help_outline_rounded),
                        title: Text('Browser sign-in did not return to Koshira'),
                        subtitle: Text(
                          'Complete authentication in your default browser and make sure Koshira is allowed through local firewall prompts, then tap Connect again.',
                        ),
                      ),
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.help_outline_rounded),
                        title: Text('Google Calendar or Tasks not showing yet'),
                        subtitle: Text(
                          'Ensure Calendar and Tasks access were approved during Google Sign-In, then tap Validate Sync Now above.',
                        ),
                      ),
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.help_outline_rounded),
                        title: Text('Events appear in the wrong timezone'),
                        subtitle: Text(
                          'Koshira converts UTC ISO timestamps to your local OS timezone automatically—verify your system clock timezone.',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  final String label;
  final int selectedValue;
  final List<int> swatches;
  final ValueChanged<int> onPick;

  const _ColorPickerRow({
    required this.label,
    required this.selectedValue,
    required this.swatches,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Wrap(
          spacing: 6,
          children: swatches.map((c) {
            final selected = c == selectedValue;
            return GestureDetector(
              onTap: () => onPick(c),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(c),
                  border: selected
                      ? Border.all(color: Colors.white, width: 2.5)
                      : null,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
