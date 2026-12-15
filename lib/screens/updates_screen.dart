import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../services/update_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Settings -> Updates screen: cross-platform Application Update Manager
/// supporting GitHub Releases (Windows/Linux/Android/macOS/iOS), Web
/// deployment refresh detection, frequencies, Skip Version, Remind Me Later,
/// Release Notes, and in-app Changelog.
class UpdatesScreen extends StatefulWidget {
  const UpdatesScreen({super.key});

  @override
  State<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends State<UpdatesScreen> {
  bool _downloading = false;
  double _downloadProgress = 0.0;
  String? _statusNote;

  Future<void> _handleCheckNow(AuraProvider provider) async {
    setState(() => _statusNote = null);
    final info = await provider.checkForAppUpdates(manual: true);
    if (!mounted) return;
    if (info == null) {
      setState(
        () => _statusNote =
            'Could not reach GitHub Releases right now. Check your internet connection and try again.',
      );
      return;
    }
    if (info.hasUpdate) {
      setState(
        () => _statusNote = 'Update available: v${info.latestVersion}',
      );
    } else {
      setState(
        () => _statusNote = 'AuraDay v${AppConfig.appVersion} is up to date.',
      );
    }
  }

  Future<void> _handleUpdateNow(AppUpdateInfo? info) async {
    final effectiveUrl = info?.releaseUrl.isNotEmpty == true
        ? info!.releaseUrl
        : 'https://github.com/${AppConfig.githubRepo}/releases/latest';

    // 1. Web: Detect new deployment & prompt user to refresh
    if (kIsWeb) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Refresh AuraDay Web'),
          content: Text(
            info?.hasUpdate == true
                ? 'A newer deployment (v${info!.latestVersion}) is live on GitHub Pages. Refresh now to load the latest version?'
                : 'Reload AuraDay Web and clear cached assets to ensure you are running the latest deployment?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh Now'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await UpdateService.reloadWebApp();
      }
      return;
    }

    // 2. Desktop Windows & Linux: Download matching GitHub Release package
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    final isLinux = defaultTargetPlatform == TargetPlatform.linux;

    if ((isWindows || isLinux) &&
        info != null &&
        info.assetDownloadUrl.isNotEmpty) {
      setState(() {
        _downloading = true;
        _downloadProgress = 0.0;
        _statusNote = 'Downloading ${info.assetFileName}...';
      });
      final savedPath = await UpdateService.downloadPlatformPackage(
        info: info,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (!mounted) return;
      setState(() => _downloading = false);

      if (savedPath == null) {
        setState(
          () => _statusNote =
              'Direct download did not complete. Opening GitHub Release page instead.',
        );
        await launchUrl(
          Uri.parse(effectiveUrl),
          mode: LaunchMode.externalApplication,
        );
        return;
      }

      if (isWindows) {
        // Prompt user before launching Windows installer
        final install = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Install AuraDay Update?'),
            content: Text(
              'Downloaded ${info.assetFileName} to:\n$savedPath\n\nLaunch the Windows installer now? AuraDay will guide you through updating in Program Files.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Not Now'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.install_desktop_rounded, size: 18),
                label: const Text('Run Installer'),
              ),
            ],
          ),
        );
        if (install == true) {
          await UpdateService.launchInstaller(savedPath);
        }
        return;
      }

      if (isLinux) {
        final cmd = 'tar -xzf "$savedPath" && ./auraday';
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Linux Update Downloaded'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Saved package to:\n$savedPath'),
                const SizedBox(height: 12),
                const Text(
                  'Install workflow:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                SelectableText(cmd),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: cmd));
                  Navigator.pop(ctx);
                },
                child: const Text('Copy Command'),
              ),
              FilledButton(
                onPressed: () async {
                  await UpdateService.launchInstaller(savedPath);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Open Folder'),
              ),
            ],
          ),
        );
        return;
      }
    }

    // 3. Android, macOS, iOS (or fallback): Open direct asset or GitHub Release page
    final target = (info != null && info.assetDownloadUrl.isNotEmpty)
        ? info.assetDownloadUrl
        : effectiveUrl;
    await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final prefs = provider.updatePrefs;
    final info = provider.availableUpdate;
    final hasUpdate = info?.hasUpdate == true;
    final latestLabel = info != null
        ? 'v${info.latestVersion}'
        : (prefs.lastKnownLatestVersion.isNotEmpty
            ? 'v${prefs.lastKnownLatestVersion}'
            : 'Not checked yet');
    final lastCheckedLabel = prefs.lastCheckedAt != null
        ? DateFormat('MMM d, yyyy · h:mm a').format(prefs.lastCheckedAt!)
        : 'Never';

    return Scaffold(
      appBar: AppBar(title: const Text('Application Updates')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
        children: [
          // Version & Status Summary Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/icon/auraday_icon.png',
                        width: 48,
                        height: 48,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasUpdate
                                ? 'Update Available: v${info!.latestVersion}'
                                : 'AuraDay Update Manager',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kIsWeb
                                ? 'Web PWA · GitHub Pages Auto-Deploy'
                                : 'Primary Source: GitHub Releases (${AppConfig.currentPlatformName})',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _MetaPill(
                      label: 'Current Version',
                      value: 'v${AppConfig.appVersion}',
                    ),
                    _MetaPill(
                      label: 'Latest Version',
                      value: latestLabel,
                    ),
                    _MetaPill(
                      label: 'Last Checked',
                      value: lastCheckedLabel,
                    ),
                    _MetaPill(
                      label: 'Update Channel',
                      value: prefs.channel.label,
                    ),
                  ],
                ),
                if (prefs.skippedVersion.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.skip_next_rounded,
                          size: 16, color: Colors.white70),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Skipped version: v${prefs.skippedVersion}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: provider.clearSkippedVersion,
                        child: const Text(
                          'Reset',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_downloading) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _downloadProgress > 0 ? _downloadProgress : null,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation(Colors.white),
                  ),
                ],
                if (_statusNote != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _statusNote!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Required Action Buttons: Check Now, Update Now, Remind Me Later, Skip Version
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF2E1065),
                      ),
                      onPressed: provider.isCheckingForUpdates || _downloading
                          ? null
                          : () => _handleCheckNow(provider),
                      icon: provider.isCheckingForUpdates
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Check Now'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _downloading
                          ? null
                          : () => _handleUpdateNow(info),
                      icon: Icon(
                        kIsWeb
                            ? Icons.browser_updated_rounded
                            : Icons.system_update_alt_rounded,
                        size: 18,
                      ),
                      label: Text(kIsWeb ? 'Update Now' : 'Update Now'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () async {
                        await provider.remindUpdateLater();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'We will remind you about updates in 24 hours.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.snooze_rounded, size: 18),
                      label: const Text('Remind Me Later'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: (info?.latestVersion.isNotEmpty == true)
                          ? () async {
                              await provider
                                  .skipUpdateVersion(info!.latestVersion);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Skipped v${info.latestVersion}. You will be notified on the next release.',
                                    ),
                                  ),
                                );
                              }
                            }
                          : null,
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text('Skip Version'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Update Preferences Card (Frequency, Channel, Disable Automatic Checks)
          Text('Update Preferences',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: prefs.autoCheckEnabled &&
                        prefs.frequency != UpdateCheckFrequency.manualOnly,
                    onChanged: provider.setUpdateAutoCheckEnabled,
                    title: const Text('Automatic Update Checks'),
                    subtitle: const Text(
                      'Turn off to disable automatic background update checks completely.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<UpdateCheckFrequency>(
                    isExpanded: true,
                    initialValue: prefs.frequency,
                    decoration: const InputDecoration(
                      labelText: 'Update Frequency',
                      isDense: true,
                    ),
                    items: UpdateCheckFrequency.values
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(
                              f.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) provider.setUpdateFrequency(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<UpdateChannel>(
                    isExpanded: true,
                    initialValue: prefs.channel,
                    decoration: const InputDecoration(
                      labelText: 'Update Channel',
                      isDense: true,
                    ),
                    items: UpdateChannel.values
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              c.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) provider.setUpdateChannel(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Supported Update Sources: GitHub Releases (Active) · GitHub Pages Web Refresh (Active) · Future store support ready for Microsoft Store, Google Play, and Apple App Store.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          // Latest Release Notes (from GitHub Releases / Web Deployment)
          if (info != null && info.releaseNotes.trim().isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('Release Notes (v${info.latestVersion})',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  info.releaseNotes,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),

          // In-App Changelog Viewer
          Row(
            children: [
              Expanded(
                child: Text(
                  'Changelog',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(
                    'https://github.com/${AppConfig.githubRepo}/blob/main/CHANGELOG.md',
                  ),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Full Changelog'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...UpdateService.builtInChangelog.map(
            (entry) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: aura.primaryAccent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'v${entry.version}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: aura.primaryAccent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          entry.date,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...entry.highlights.map(
                      (h) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• '),
                            Expanded(child: Text(h)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;
  final String value;

  const _MetaPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
