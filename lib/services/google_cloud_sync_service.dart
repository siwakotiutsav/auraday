import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import 'oauth_loopback.dart';

class GoogleAuthResult {
  final UserProfile? profile;
  final String? errorMessage;
  final bool launchedExternalFlow;

  const GoogleAuthResult({
    this.profile,
    this.errorMessage,
    this.launchedExternalFlow = false,
  });
}

class GoogleCloudSyncService {
  static const String cloudFileName = 'auraday_cloud_state.json';

  static const String scopes =
      'openid email profile '
      'https://www.googleapis.com/auth/drive.appdata '
      'https://www.googleapis.com/auth/calendar.readonly '
      'https://www.googleapis.com/auth/tasks.readonly';

  static String _generateCodeVerifier() {
    final rand = Random.secure();
    final bytes = List<int>.generate(48, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String _codeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Signs the user in with their Google (Gmail) account using OAuth 2.0 PKCE.
  /// Requests Gmail profile, Google Drive private `appDataFolder` for multi-device
  /// sync, and Google Calendar/Tasks read access in a single sign-in.
  static Future<GoogleAuthResult> signInWithGoogle({
    required String clientId,
    String clientSecret = '',
  }) async {
    final effectiveClientId =
        clientId.trim().isNotEmpty ? clientId.trim() : AppConfig.googleClientId;
    final effectiveSecret = clientSecret.trim().isNotEmpty
        ? clientSecret.trim()
        : AppConfig.googleClientSecret;

    if (effectiveClientId.isEmpty) {
      return const GoogleAuthResult(
        errorMessage:
            'Google Sign-In Client ID is not configured in this build yet. '
            'Add GOOGLE_CLIENT_ID in Sync Settings or GitHub Secrets.',
      );
    }

    final verifier = _generateCodeVerifier();
    final challenge = _codeChallenge(verifier);
    String redirectUri = 'com.auraday.app:/oauthredirect';

    if (supportsDesktopLoopback) {
      final code = await runDesktopLoopbackOAuth(
        buildAuthUri: (loopbackUri) {
          redirectUri = loopbackUri;
          return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
            'client_id': effectiveClientId,
            'redirect_uri': loopbackUri,
            'response_type': 'code',
            'scope': scopes,
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            'access_type': 'offline',
            'prompt': 'consent',
          });
        },
        launchBrowser: (uri) =>
            launchUrl(uri, mode: LaunchMode.externalApplication),
      );

      if (code == null || code.isEmpty) {
        return const GoogleAuthResult(
          errorMessage: 'Sign-in was cancelled or timed out in the browser.',
        );
      }

      return _exchangeAuthCode(
        clientId: effectiveClientId,
        clientSecret: effectiveSecret,
        code: code,
        codeVerifier: verifier,
        redirectUri: redirectUri,
      );
    } else {
      // Mobile / Web external browser PKCE flow
      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': effectiveClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': scopes,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent',
      });
      final ok = await launchUrl(authUri, mode: LaunchMode.externalApplication);
      return GoogleAuthResult(
        launchedExternalFlow: ok,
        errorMessage: ok
            ? null
            : 'Could not launch browser for Google Sign-In on this device.',
      );
    }
  }

  static Future<GoogleAuthResult> _exchangeAuthCode({
    required String clientId,
    required String clientSecret,
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async {
    try {
      final body = <String, String>{
        'client_id': clientId,
        'code': code,
        'code_verifier': codeVerifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri,
      };
      if (clientSecret.isNotEmpty) {
        body['client_secret'] = clientSecret;
      }

      final tokenResp = await http
          .post(Uri.https('oauth2.googleapis.com', '/token'), body: body)
          .timeout(const Duration(seconds: 15));

      if (tokenResp.statusCode != 200) {
        return GoogleAuthResult(
          errorMessage: 'Google token exchange failed (${tokenResp.statusCode}).',
        );
      }

      final tokenJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
      final accessToken = tokenJson['access_token'] as String? ?? '';
      final refreshToken = tokenJson['refresh_token'] as String? ?? '';
      final expiresIn = (tokenJson['expires_in'] as num?)?.toInt() ?? 3600;
      if (accessToken.isEmpty) {
        return const GoogleAuthResult(
          errorMessage: 'Google did not return an access token.',
        );
      }

      final profileResp = await http.get(
        Uri.https('www.googleapis.com', '/oauth2/v3/userinfo'),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 10));

      String id = '';
      String name = 'AuraDay User';
      String email = '';
      String photo = '';
      if (profileResp.statusCode == 200) {
        final info = jsonDecode(profileResp.body) as Map<String, dynamic>;
        id = info['sub'] as String? ?? '';
        name = info['name'] as String? ?? name;
        email = info['email'] as String? ?? '';
        photo = info['picture'] as String? ?? '';
      }

      return GoogleAuthResult(
        profile: UserProfile(
          id: id,
          displayName: name,
          email: email,
          photoUrl: photo,
          provider: 'google',
          accessToken: accessToken,
          refreshToken: refreshToken,
          tokenExpiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
        ),
      );
    } catch (e) {
      return GoogleAuthResult(errorMessage: 'Sign-in error: $e');
    }
  }

  /// Refreshes an expired Google access token silently using the stored refresh token.
  static Future<UserProfile?> refreshAccessToken({
    required UserProfile profile,
    required String clientId,
    String clientSecret = '',
  }) async {
    if (profile.refreshToken.isEmpty) return null;
    final effectiveClientId =
        clientId.trim().isNotEmpty ? clientId.trim() : AppConfig.googleClientId;
    final effectiveSecret = clientSecret.trim().isNotEmpty
        ? clientSecret.trim()
        : AppConfig.googleClientSecret;
    if (effectiveClientId.isEmpty) return null;

    try {
      final body = <String, String>{
        'client_id': effectiveClientId,
        'refresh_token': profile.refreshToken,
        'grant_type': 'refresh_token',
      };
      if (effectiveSecret.isNotEmpty) {
        body['client_secret'] = effectiveSecret;
      }

      final resp = await http
          .post(Uri.https('oauth2.googleapis.com', '/token'), body: body)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final nextToken = data['access_token'] as String? ?? '';
      final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
      if (nextToken.isEmpty) return null;

      return profile.copyWith(
        accessToken: nextToken,
        tokenExpiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      );
    } catch (_) {
      return null;
    }
  }

  /// Finds the private cloud sync file ID inside Google Drive's `appDataFolder`.
  static Future<String?> _findCloudFileId(String accessToken) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'q': "name = '$cloudFileName' and trashed = false",
      'fields': 'files(id, modifiedTime)',
      'pageSize': '1',
    });
    final resp = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    ).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) return null;
    final files =
        (jsonDecode(resp.body) as Map<String, dynamic>)['files'] as List<dynamic>? ??
            [];
    if (files.isEmpty) return null;
    return (files.first as Map<String, dynamic>)['id'] as String?;
  }

  /// Downloads the user's cloud snapshot from their private Google Drive `appDataFolder`.
  static Future<CloudSyncSnapshot?> pullCloudSnapshot(
    String accessToken,
  ) async {
    try {
      final fileId = await _findCloudFileId(accessToken);
      if (fileId == null) return null;

      final uri = Uri.https(
        'www.googleapis.com',
        '/drive/v3/files/$fileId',
        {'alt': 'media'},
      );
      final resp = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode != 200 || resp.body.trim().isEmpty) return null;
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      return CloudSyncSnapshot.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  /// Uploads (creates or updates) the user's snapshot inside Google Drive `appDataFolder`.
  static Future<bool> pushCloudSnapshot({
    required String accessToken,
    required CloudSyncSnapshot snapshot,
  }) async {
    try {
      final payload = jsonEncode(snapshot.toJson());
      final existingFileId = await _findCloudFileId(accessToken);

      if (existingFileId != null) {
        final patchUri = Uri.https(
          'www.googleapis.com',
          '/upload/drive/v3/files/$existingFileId',
          {'uploadType': 'media'},
        );
        final resp = await http.patch(
          patchUri,
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: payload,
        ).timeout(const Duration(seconds: 15));
        return resp.statusCode == 200;
      }

      // Initial multipart upload into hidden appDataFolder
      const boundary = 'auraday_cloud_sync_boundary_v1';
      final metadata = jsonEncode({
        'name': cloudFileName,
        'parents': ['appDataFolder'],
        'mimeType': 'application/json',
      });
      final multipartBody = '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metadata\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$payload\r\n'
          '--$boundary--';

      final createUri = Uri.https(
        'www.googleapis.com',
        '/upload/drive/v3/files',
        {'uploadType': 'multipart'},
      );
      final resp = await http.post(
        createUri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        body: multipartBody,
      ).timeout(const Duration(seconds: 15));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Merges a local snapshot with a remote cloud snapshot without losing data from
  /// either device (union by ID, preferring remote when remote is newer).
  static CloudSyncSnapshot mergeSnapshots({
    required CloudSyncSnapshot local,
    required CloudSyncSnapshot remote,
  }) {
    final remoteIsNewer = remote.updatedAt.isAfter(local.updatedAt);

    final listMap = <String, TodoListModel>{
      for (final l in (remoteIsNewer ? local.lists : remote.lists)) l.id: l,
      for (final l in (remoteIsNewer ? remote.lists : local.lists)) l.id: l,
    };

    final todoMap = <String, TodoItem>{
      for (final t in (remoteIsNewer ? local.todos : remote.todos)) t.id: t,
      for (final t in (remoteIsNewer ? remote.todos : local.todos)) t.id: t,
    };

    final eventMap = <String, CalendarEvent>{
      for (final e in (remoteIsNewer ? local.localEvents : remote.localEvents))
        e.id: e,
      for (final e in (remoteIsNewer ? remote.localEvents : local.localEvents))
        e.id: e,
    };

    final alarmMap = <String, AlarmModel>{
      for (final a in (remoteIsNewer ? local.alarms : remote.alarms)) a.id: a,
      for (final a in (remoteIsNewer ? remote.alarms : local.alarms)) a.id: a,
    };

    final habitMap = <String, HabitItem>{};
    for (final h in local.habits) {
      habitMap[h.id] = h;
    }
    for (final h in remote.habits) {
      final existing = habitMap[h.id];
      if (existing == null) {
        habitMap[h.id] = h;
      } else {
        // Union all completed habit dates across both devices so streaks never drop!
        final unionDates = {...existing.completedDates, ...h.completedDates}.toList()
          ..sort();
        habitMap[h.id] = HabitItem(
          id: h.id,
          title: remoteIsNewer ? h.title : existing.title,
          iconName: remoteIsNewer ? h.iconName : existing.iconName,
          completedDates: unionDates,
        );
      }
    }

    return CloudSyncSnapshot(
      updatedAt: DateTime.now(),
      lists: listMap.values.toList(),
      todos: todoMap.values.toList(),
      localEvents: eventMap.values.toList(),
      alarms: alarmMap.values.toList(),
      habits: habitMap.values.toList(),
      briefingConfig:
          remoteIsNewer ? remote.briefingConfig : local.briefingConfig,
      prefs: remoteIsNewer ? remote.prefs : local.prefs,
      weatherLocation:
          remoteIsNewer ? remote.weatherLocation : local.weatherLocation,
    );
  }
}
