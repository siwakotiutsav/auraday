import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/google_cloud_sync_service.dart';
import '../state/aura_provider.dart';

/// One-click "Sign In with Google" flow using Koshira's embedded OAuth
/// configuration. Users are never asked to enter a Client ID or technical keys.
Future<void> handleGoogleSignInWithFriendlyPrompt(BuildContext context) async {
  final provider = context.read<AuraProvider>();
  final result = await provider.signInWithGmailDetailed();
  if (!context.mounted) return;

  if (result.isSuccess) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Signed in with Google! Syncing Google Calendar, Google Tasks & Drive backups.',
        ),
      ),
    );
    return;
  }

  final message = result.status == GoogleAuthStatus.cancelled
      ? 'Google sign-in was cancelled. You can sign in anytime or keep using Koshira locally.'
      : 'Could not complete Google sign-in right now. Check your internet connection and try again.';

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}
