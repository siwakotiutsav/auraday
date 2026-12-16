import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import 'oauth_loopback.dart';

enum GoogleAuthStatus { success, needsSetup, externalFlowLaunched, cancelled, error }

class GoogleAccessVerification {
  final bool calendarVerified;
  final bool tasksVerified;
  final bool driveSyncVerified;
  final String summary;

  const GoogleAccessVerification({
    this.calendarVerified = false,
    this.tasksVerified = false,
    this.driveSyncVerified = false,
    this.summary = '',
  });
}

class GoogleAuthResult {
  final GoogleAuthStatus status;
  final UserProfile? profile;
  final GoogleAccessVerification? verification;
  final String? friendlyMessage;

  const GoogleAuthResult({
    required this.status,
    this.profile,
    this.verification,
    this.friendlyMessage,
  });

  bool get isSuccess => status == GoogleAuthStatus.success && profile != null;
}

class GoogleCloudSyncService {
  static const String cloudFileName = 'auraday_cloud_state.json';
  static const MethodChannel _mobileOAuthChannel =
      MethodChannel('com.auraday/oauth_callback');

  /// Non-sensitive core scopes (Profile + private appDataFolder backup).
  static const String coreScopes =
      'openid email profile https://www.googleapis.com/auth/drive.appdata';

  /// Full productivity integration scopes (Profile + Drive AppData + Calendar + Tasks).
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

  static String resolveClientId(String userProvidedClientId) {
    if (userProvidedClientId.trim().isNotEmpty) {
      return userProvidedClientId.trim();
    }
    return AppConfig.platformGoogleClientId.trim();
  }

  /// Signs in with Google (Gmail) using OAuth 2.0 PKCE across Windows, macOS,
  /// Linux, Android, iOS, and Web. Gracefully detects missing Client IDs and
  /// returns a friendly setup state instead of a raw error.
  static Future<GoogleAuthResult> signInWithGoogle({
    required String clientId,
    String clientSecret = '',
    bool allowBundledFallback = true,
    bool coreScopesOnly = false,
  }) async {
    final effectiveClientId = clientId.trim().isNotEmpty
        ? clientId.trim()
        : (allowBundledFallback ? AppConfig.platformGoogleClientId.trim() : '');
    final effectiveSecret = clientSecret.trim().isNotEmpty
        ? clientSecret.trim()
        : AppConfig.googleClientSecret;
    final requestedScopes = coreScopesOnly ? coreScopes : scopes;

    if (effectiveClientId.isEmpty) {
      return GoogleAuthResult(
        status: GoogleAuthStatus.needsSetup,
        friendlyMessage:
            'Google Sign-In is temporarily unavailable in this build on ${AppConfig.currentPlatformName}. '
            'Please download the latest official Koshira release from GitHub to sign in with Google.',
      );
    }

    final verifier = _generateCodeVerifier();
    final challenge = _codeChallenge(verifier);
    final oauthState = _generateCodeVerifier().substring(0, 24);
    String redirectUri = AppConfig.platformGoogleRedirectUri;

    if (supportsDesktopLoopback) {
      final response = await runDesktopLoopbackOAuth(
        buildAuthUri: (loopbackUri) {
          redirectUri = loopbackUri;
          return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
            'client_id': effectiveClientId,
            'redirect_uri': loopbackUri,
            'response_type': 'code',
            'scope': requestedScopes,
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            'access_type': 'offline',
            'include_granted_scopes': 'true',
            'prompt': 'consent',
            'state': oauthState,
          });
        },
        launchBrowser: (uri) =>
            launchUrl(uri, mode: LaunchMode.externalApplication),
      );

      if (response.launchFailed) {
        return GoogleAuthResult(
          status: GoogleAuthStatus.error,
          friendlyMessage:
              'Could not open your default browser to sign in with Google on ${AppConfig.currentPlatformName}.',
        );
      }

      if (response.timedOut) {
        return const GoogleAuthResult(
          status: GoogleAuthStatus.cancelled,
          friendlyMessage: 'Google sign-in timed out. Please try again.',
        );
      }

      if (response.error != null && response.error!.isNotEmpty) {
        return _mapOAuthRedirectError(response.error!, response.errorDescription);
      }

      if (response.code == null || response.code!.isEmpty) {
        return const GoogleAuthResult(
          status: GoogleAuthStatus.cancelled,
          friendlyMessage: 'Google sign-in was cancelled in your browser.',
        );
      }

      if (response.state != null &&
          response.state!.isNotEmpty &&
          response.state != oauthState) {
        return const GoogleAuthResult(
          status: GoogleAuthStatus.error,
          friendlyMessage:
              'Google sign-in session verification failed. Please try signing in again.',
        );
      }

      return _exchangeAuthCode(
        clientId: effectiveClientId,
        clientSecret: effectiveSecret,
        code: response.code!,
        codeVerifier: verifier,
        redirectUri: redirectUri,
      );
    } else {
      // Mobile (Android & iOS) native OAuth 2.0 PKCE with custom reversed-client-ID redirect
      final completer = Completer<Uri?>();
      _mobileOAuthChannel.setMethodCallHandler((call) async {
        if (call.method == 'onOAuthRedirect' && call.arguments is String) {
          final uri = Uri.tryParse(call.arguments as String);
          if (!completer.isCompleted) {
            completer.complete(uri);
          }
        }
      });

      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': effectiveClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': requestedScopes,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'include_granted_scopes': 'true',
        'prompt': 'consent',
        'state': oauthState,
      });

      final ok = await launchUrl(authUri, mode: LaunchMode.externalApplication);
      if (!ok) {
        _mobileOAuthChannel.setMethodCallHandler(null);
        return GoogleAuthResult(
          status: GoogleAuthStatus.error,
          friendlyMessage:
              'Could not launch browser for Google Sign-In on ${AppConfig.currentPlatformName}.',
        );
      }

      try {
        final callbackUri =
            await completer.future.timeout(const Duration(minutes: 3));
        _mobileOAuthChannel.setMethodCallHandler(null);

        final error = callbackUri?.queryParameters['error'];
        final errorDesc = callbackUri?.queryParameters['error_description'];
        if (error != null && error.isNotEmpty) {
          return _mapOAuthRedirectError(error, errorDesc);
        }

        final code = callbackUri?.queryParameters['code'];
        if (code == null || code.isEmpty) {
          return const GoogleAuthResult(
            status: GoogleAuthStatus.cancelled,
            friendlyMessage: 'Google sign-in was cancelled.',
          );
        }

        final returnedState = callbackUri?.queryParameters['state'];
        if (returnedState != null &&
            returnedState.isNotEmpty &&
            returnedState != oauthState) {
          return const GoogleAuthResult(
            status: GoogleAuthStatus.error,
            friendlyMessage:
                'Google sign-in session verification failed. Please try again.',
          );
        }

        // Android & iOS native OAuth clients use PKCE without a client_secret.
        return await _exchangeAuthCode(
          clientId: effectiveClientId,
          clientSecret: '',
          code: code,
          codeVerifier: verifier,
          redirectUri: redirectUri,
        );
      } on TimeoutException {
        _mobileOAuthChannel.setMethodCallHandler(null);
        return const GoogleAuthResult(
          status: GoogleAuthStatus.cancelled,
          friendlyMessage: 'Google sign-in timed out. Please try again.',
        );
      }
    }
  }

  static GoogleAuthResult _mapOAuthRedirectError(
    String error,
    String? errorDescription,
  ) {
    final normalized = error.toLowerCase();
    if (normalized == 'access_denied') {
      return const GoogleAuthResult(
        status: GoogleAuthStatus.cancelled,
        friendlyMessage:
            'Google returned Access Denied. Make sure you approve the requested permissions '
            'and that your Google account is allowed on the app OAuth consent screen (Published or added as a Test User).',
      );
    }
    final detail = (errorDescription != null && errorDescription.isNotEmpty)
        ? ' ($errorDescription)'
        : '';
    return GoogleAuthResult(
      status: GoogleAuthStatus.error,
      friendlyMessage: 'Google sign-in failed: $error$detail. Please try again.',
    );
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
        String detail = 'HTTP ${tokenResp.statusCode}';
        try {
          final errJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
          final errCode = errJson['error'] as String? ?? '';
          final errDesc = errJson['error_description'] as String? ?? '';
          if (errDesc.isNotEmpty) {
            detail = '$errCode: $errDesc';
          } else if (errCode.isNotEmpty) {
            detail = errCode;
          }
        } catch (_) {}
        return GoogleAuthResult(
          status: GoogleAuthStatus.error,
          friendlyMessage:
              'Could not complete Google Sign-In ($detail). Please try again or download the latest official Koshira release.',
        );
      }

      final tokenJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
      final accessToken = tokenJson['access_token'] as String? ?? '';
      final refreshToken = tokenJson['refresh_token'] as String? ?? '';
      final expiresIn = (tokenJson['expires_in'] as num?)?.toInt() ?? 3600;
      if (accessToken.isEmpty) {
        return const GoogleAuthResult(
          status: GoogleAuthStatus.error,
          friendlyMessage: 'Google did not return an access token.',
        );
      }

      final profileResp = await http.get(
        Uri.https('www.googleapis.com', '/oauth2/v3/userinfo'),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 10));

      String id = '';
      String name = 'Koshira User';
      String email = '';
      String photo = '';
      if (profileResp.statusCode == 200) {
        final info = jsonDecode(profileResp.body) as Map<String, dynamic>;
        id = info['sub'] as String? ?? '';
        name = info['name'] as String? ?? name;
        email = info['email'] as String? ?? '';
        photo = info['picture'] as String? ?? '';
      }

      final verification = await verifyGoogleAccess(accessToken);

      return GoogleAuthResult(
        status: GoogleAuthStatus.success,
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
        verification: verification,
        friendlyMessage: verification.summary,
      );
    } catch (e) {
      return GoogleAuthResult(
        status: GoogleAuthStatus.error,
        friendlyMessage: 'Network error during Google sign-in: $e',
      );
    }
  }

  /// Verifies Google Calendar, Google Tasks, and Google Drive AppData permissions
  /// immediately after authentication so any missing Google Cloud API is caught clearly.
  static Future<GoogleAccessVerification> verifyGoogleAccess(
    String accessToken,
  ) async {
    bool calOk = false;
    bool tasksOk = false;
    bool driveOk = false;
    final headers = {'Authorization': 'Bearer $accessToken'};

    try {
      final r = await http
          .get(
            Uri.https('www.googleapis.com', '/calendar/v3/users/me/calendarList',
                {'maxResults': '1'}),
            headers: headers,
          )
          .timeout(const Duration(seconds: 8));
      calOk = r.statusCode == 200;
    } catch (_) {}

    try {
      final r = await http
          .get(
            Uri.https('tasks.googleapis.com', '/tasks/v1/users/@me/lists',
                {'maxResults': '1'}),
            headers: headers,
          )
          .timeout(const Duration(seconds: 8));
      tasksOk = r.statusCode == 200;
    } catch (_) {}

    try {
      final r = await http
          .get(
            Uri.https('www.googleapis.com', '/drive/v3/files', {
              'spaces': 'appDataFolder',
              'pageSize': '1',
            }),
            headers: headers,
          )
          .timeout(const Duration(seconds: 8));
      driveOk = r.statusCode == 200;
    } catch (_) {}

    final parts = <String>[
      'Calendar ${calOk ? '✓' : '✗'}',
      'Tasks ${tasksOk ? '✓' : '✗'}',
      'Cloud Sync ${driveOk ? '✓' : '✗'}',
    ];
    return GoogleAccessVerification(
      calendarVerified: calOk,
      tasksVerified: tasksOk,
      driveSyncVerified: driveOk,
      summary: 'Verified Google access: ${parts.join(' · ')}',
    );
  }

  static Future<UserProfile?> refreshAccessToken({
    required UserProfile profile,
    required String clientId,
    String clientSecret = '',
  }) async {
    if (profile.refreshToken.isEmpty) return null;
    final effectiveClientId = resolveClientId(clientId);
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
