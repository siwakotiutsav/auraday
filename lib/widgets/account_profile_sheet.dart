import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class AccountAvatarButton extends StatelessWidget {
  final bool onHeroBackground;

  const AccountAvatarButton({super.key, this.onHeroBackground = false});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final profile = provider.userProfile;
    final aura = context.aura;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => showAccountProfileSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: onHeroBackground
              ? Colors.white.withValues(alpha: 0.18)
              : aura.primaryAccent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: onHeroBackground
                ? Colors.white.withValues(alpha: 0.35)
                : aura.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: aura.primaryAccent,
                  backgroundImage: profile.photoUrl.isNotEmpty
                      ? NetworkImage(profile.photoUrl)
                      : null,
                  child: profile.photoUrl.isEmpty
                      ? Text(
                          profile.isSignedIn ? profile.initials : 'G',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: profile.isSignedIn
                          ? const Color(0xFF10B981)
                          : const Color(0xFF94A3B8),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            Text(
              profile.isSignedIn ? profile.firstName : 'Sign in',
              style: TextStyle(
                color: onHeroBackground ? Colors.white : null,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showAccountProfileSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const _AccountProfileSheet(),
  );
}

class _AccountProfileSheet extends StatelessWidget {
  const _AccountProfileSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final profile = provider.userProfile;
    final aura = context.aura;

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: aura.primaryAccent.withValues(alpha: 0.2),
                backgroundImage: profile.photoUrl.isNotEmpty
                    ? NetworkImage(profile.photoUrl)
                    : null,
                child: profile.photoUrl.isEmpty
                    ? Text(
                        profile.isSignedIn ? profile.initials : '?',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: aura.primaryAccent,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.isSignedIn
                          ? profile.displayName
                          : 'Offline Guest Mode',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      profile.isSignedIn
                          ? profile.email
                          : 'Sign in with Gmail to sync across all your devices',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: aura.primaryAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: aura.glassBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      profile.isSignedIn
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_rounded,
                      size: 18,
                      color: profile.isSignedIn
                          ? aura.googleBadge
                          : aura.secondaryAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.cloudSyncStatus,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (profile.lastCloudSyncAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Last cloud sync: ${DateFormat('MMM d · h:mm a').format(profile.lastCloudSyncAt!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Syncs: Tasks, Subtasks, Custom Lists, Smart Alarms, Habit Streaks, Voice Briefing & Purple Theme via private Google Drive.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (profile.isSignedIn) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: provider.autoCloudSync,
              onChanged: provider.setAutoCloudSync,
              title: const Text('Auto-Sync Changes Across Devices'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: provider.isCloudSyncing
                        ? null
                        : () => provider.syncCloudNow(silent: false),
                    icon: provider.isCloudSyncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sync Now'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await provider.signOutGmail();
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Sign Out'),
                ),
              ],
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: provider.isCloudSyncing
                    ? null
                    : () async {
                        final err = await provider.signInWithGmail();
                        if (context.mounted) {
                          if (err != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err)),
                            );
                          } else {
                            Navigator.pop(context);
                          }
                        }
                      },
                icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                label: const Text('Continue with Google (Gmail)'),
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
