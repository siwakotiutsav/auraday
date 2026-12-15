import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/account_profile_sheet.dart';
import '../widgets/google_setup_dialog.dart';
import 'product_tour_screen.dart';
import 'voice_studio_screen.dart';

class SettingsSyncScreen extends StatefulWidget {
  const SettingsSyncScreen({super.key});

  @override
  State<SettingsSyncScreen> createState() => _SettingsSyncScreenState();
}

class _SettingsSyncScreenState extends State<SettingsSyncScreen> {
  late TextEditingController _googleCtrl;
  late TextEditingController _outlookCtrl;
  bool _controllersInit = false;

  @override
  void dispose() {
    if (_controllersInit) {
      _googleCtrl.dispose();
      _outlookCtrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final oauth = provider.oauth;

    if (!_controllersInit) {
      _googleCtrl = TextEditingController(text: oauth.googleClientId);
      _outlookCtrl = TextEditingController(text: oauth.outlookClientId);
      _controllersInit = true;
    }

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Text(
            'Sync & Purple Theme Studio',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),

          // Gmail Account & Multi-Device Cloud Sync Card
          Text(
            'Gmail Profile & Multi-Device Cloud Sync',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor:
                            aura.primaryAccent.withValues(alpha: 0.2),
                        backgroundImage:
                            provider.userProfile.photoUrl.isNotEmpty
                                ? NetworkImage(provider.userProfile.photoUrl)
                                : null,
                        child: provider.userProfile.photoUrl.isEmpty
                            ? Text(
                                provider.userProfile.isSignedIn
                                    ? provider.userProfile.initials
                                    : 'G',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: aura.primaryAccent,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.userProfile.isSignedIn
                                  ? provider.userProfile.displayName
                                  : 'Not signed in with Gmail',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              provider.userProfile.isSignedIn
                                  ? provider.userProfile.email
                                  : provider.cloudSyncStatus,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => showAccountProfileSheet(context),
                        child: Text(
                          provider.userProfile.isSignedIn
                              ? 'Manage'
                              : 'Sign in',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Signs into your Gmail profile, backs up & syncs your tasks, subtasks, lists, alarms, habits, and theme privately in your own Google Drive across Android, iOS, Windows, macOS & Ubuntu.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Purple Theme Studio
          Text(
            'Purple Atmosphere & Appearance',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('System'),
                      ),
                    ],
                    selected: {provider.themeMode},
                    onSelectionChanged: (s) => provider.setThemeMode(s.first),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: provider.dynamicAtmosphere,
                    onChanged: provider.setDynamicAtmosphere,
                    title: const Text('Dynamic Time-of-Day Purple Theme'),
                    subtitle: Text(
                      'Active now: ${provider.activeAtmosphere.label} (${provider.activeAtmosphere.subtitle})',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AuraAtmosphere.values.map((atmo) {
                      final isSelected = provider.activeAtmosphere == atmo;
                      final sample = AuraTheme.paletteFor(
                        atmo,
                        Theme.of(context).brightness,
                      );
                      return ChoiceChip(
                        selected: isSelected,
                        avatar: CircleAvatar(
                          backgroundColor: sample.primaryAccent,
                          radius: 8,
                        ),
                        label: Text(atmo.label),
                        onSelected: (_) => provider.setManualAtmosphere(atmo),
                      );
                    }).toList(),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: provider.useFahrenheit,
                    onChanged: provider.setUseFahrenheit,
                    title: const Text('Use Fahrenheit (°F)'),
                    subtitle: Text(
                      provider.useFahrenheit
                          ? 'Showing weather & voice briefing in °F'
                          : 'Showing weather & voice briefing in °C',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Calendar & Task Integrations
          Text(
            'Outlook & Google Calendar Sync',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Google Calendar & Tasks (Zero-Config 1-Click Sign-In)
                  Row(
                    children: [
                      Icon(Icons.event_available_rounded,
                          color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Google Calendar & Google Tasks',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          oauth.googleConnected ? 'Connected' : 'Ready',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    oauth.googleConnected
                        ? 'Signed in as ${oauth.googleEmail} · Calendar, Tasks & Drive Sync active.'
                        : 'One-click Google Sign-In is pre-configured for ${AppConfig.currentPlatformName}.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            handleGoogleSignInWithFriendlyPrompt(context),
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: Text(
                          oauth.googleConnected
                              ? 'Reconnect Google'
                              : 'Sign in with Google',
                        ),
                      ),
                      if (oauth.googleConnected) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () =>
                              provider.disconnectAccount(TaskSource.google),
                          child: const Text('Disconnect'),
                        ),
                      ],
                    ],
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Advanced: Custom Google OAuth Override',
                      style: TextStyle(fontSize: 13),
                    ),
                    children: [
                      TextField(
                        controller: _googleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Custom Google OAuth Client ID (Optional)',
                          hintText: 'Leave blank to use built-in AuraDay OAuth',
                          isDense: true,
                        ),
                        onChanged: (v) =>
                            provider.updateOAuthConfig(googleClientId: v),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),

                  const Divider(height: 28),

                  // Microsoft Outlook & MS To Do
                  Row(
                    children: [
                      Icon(Icons.mail_outline_rounded,
                          color: aura.outlookBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Microsoft Outlook Calendar & To Do',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          oauth.outlookConnected ? 'Connected' : 'Not linked',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _outlookCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Microsoft Entra (Azure) Application Client ID',
                      hintText: '00000000-0000-0000-0000-000000000000',
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        provider.updateOAuthConfig(outlookClientId: v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: oauth.outlookClientId.trim().isEmpty
                            ? null
                            : () async {
                                final ok =
                                    await provider.connectOutlookAccount();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Outlook Calendar & To Do connected!'
                                            : 'Opened Microsoft OAuth flow (check browser)',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: const Text('Sign in with Microsoft'),
                      ),
                      if (oauth.outlookConnected) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () =>
                              provider.disconnectAccount(TaskSource.outlook),
                          child: const Text('Disconnect'),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Tip: On Windows, macOS, and Ubuntu, AuraDay uses OAuth 2.0 PKCE with an automatic local callback (http://127.0.0.1) so no client secret is required.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/icon/auraday_icon.png',
                      width: 44,
                      height: 44,
                    ),
                  ),
                  title: const Text('AuraDay v${AppConfig.appVersion}'),
                  subtitle: Text(
                    provider.availableUpdate?.hasUpdate == true
                        ? 'Update available: v${provider.availableUpdate!.latestVersion}'
                        : 'Cross-platform · GNU GPL v3.0 · Automatic updates enabled',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () async {
                      final info = await provider.checkForAppUpdates();
                      if (!context.mounted) return;
                      if (info != null && info.hasUpdate) {
                        await launchUrl(
                          Uri.parse(info.releaseUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('AuraDay is up to date!'),
                          ),
                        );
                      }
                    },
                    child: const Text('Check Updates'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_rounded),
                  title: Text(
                    'Voice & Privacy Studio (${provider.activeVoiceProfile.name})',
                  ),
                  subtitle: Text(
                    '${provider.voiceSettings.preferredEngine.label} · ${provider.voiceSettings.privacyMode.label}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const VoiceStudioScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.explore_rounded),
                  title: const Text('Restart Interactive Product Tour'),
                  subtitle: const Text(
                    'Replay the 7-slide guided walkthrough of AuraDay features',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProductTourScreen(isModal: true),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high_rounded),
                  title: const Text('Re-run 8-Step Setup Wizard'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: provider.reopenOnboardingWizard,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
