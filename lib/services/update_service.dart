import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class AppUpdateInfo {
  final String latestVersion;
  final String releaseUrl;
  final String releaseNotes;
  final bool hasUpdate;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
    required this.hasUpdate,
  });
}

/// Checks GitHub Releases for newer AuraDay builds so desktop & mobile users
/// get automatic update notifications pointing straight to their platform installer.
class UpdateService {
  static Future<AppUpdateInfo?> checkForUpdate({
    String currentVersion = AppConfig.appVersion,
  }) async {
    try {
      final uri = Uri.https(
        'api.github.com',
        '/repos/${AppConfig.githubRepo}/releases/latest',
      );
      final resp = await http.get(
        uri,
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^v'), '');
      final htmlUrl = data['html_url'] as String? ??
          'https://github.com/${AppConfig.githubRepo}/releases/latest';
      final body = data['body'] as String? ?? '';
      if (tag.isEmpty) return null;
      return AppUpdateInfo(
        latestVersion: tag,
        releaseUrl: htmlUrl,
        releaseNotes: body,
        hasUpdate: _isNewer(tag, currentVersion),
      );
    } catch (_) {
      return null;
    }
  }

  static bool _isNewer(String latest, String current) {
    final l = latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final c = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = l.length > c.length ? l.length : c.length;
    for (int i = 0; i < len; i++) {
      final lv = i < l.length ? l[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (lv > cv) return true;
      if (lv < cv) return false;
    }
    return false;
  }
}
