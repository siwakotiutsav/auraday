import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../services/google_cloud_sync_service.dart';
import '../state/aura_provider.dart';

/// Shows a friendly, actionable Google OAuth configuration modal whenever a build
/// does not yet have a bundled Google OAuth Client ID for the active platform.
Future<void> handleGoogleSignInWithFriendlyPrompt(BuildContext context) async {
  final provider = context.read<AuraProvider>();
  final result = await provider.signInWithGmailDetailed();
  if (!context.mounted) return;

  if (result.status == GoogleAuthStatus.needsSetup) {
    final ctrl = TextEditingController(text: provider.oauth.googleClientId);
    final savedId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified_user_outlined),
            SizedBox(width: 8),
            Expanded(child: Text('Connect Google Sign-In')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This ${AppConfig.currentPlatformName} build doesn\'t include a bundled Google OAuth Client ID yet. '
                'You can paste your own free Google Cloud OAuth Client ID below to enable Gmail Sign-In, Google Calendar, Google Tasks, and multi-device Drive Sync right now—or keep using Koshira offline.',
              ),
              const SizedBox(height: 12),
              Text(
                'Expected redirect URI for ${AppConfig.currentPlatformName}:\n${AppConfig.platformGoogleRedirectUri}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Google OAuth Client ID',
                  hintText: 'xxxx.apps.googleusercontent.com',
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(
                    'https://github.com/siwakotiutsav/auraday/blob/main/docs/GOOGLE_OAUTH_ALL_PLATFORMS.md',
                  ),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('Open 3-Minute Google OAuth Guide'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Continue Offline'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save & Sign In'),
          ),
        ],
      ),
    );
    if (savedId != null && savedId.isNotEmpty && context.mounted) {
      await provider.updateOAuthConfig(googleClientId: savedId);
      final retry = await provider.signInWithGmailDetailed();
      if (context.mounted && retry.friendlyMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(retry.friendlyMessage!)),
        );
      }
    }
    return;
  }

  if (result.friendlyMessage != null && result.friendlyMessage!.isNotEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.friendlyMessage!)),
    );
  }
}
