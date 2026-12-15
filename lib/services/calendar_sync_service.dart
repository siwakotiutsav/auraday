import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import 'oauth_loopback.dart';

class SyncResult {
  final List<CalendarEvent> events;
  final List<TodoItem> scheduledTodos;
  final String message;

  const SyncResult({
    required this.events,
    required this.scheduledTodos,
    required this.message,
  });
}

class CalendarSyncService {
  static const _googleScopes =
      'https://www.googleapis.com/auth/calendar.readonly '
      'https://www.googleapis.com/auth/tasks.readonly '
      'email';

  static const _outlookScopes =
      'offline_access User.Read Calendars.Read Tasks.Read';

  static String _generateCodeVerifier() {
    final rand = Random.secure();
    final bytes = List<int>.generate(48, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String _codeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Runs OAuth 2.0 PKCE sign-in for Google Calendar & Tasks.
  /// Works natively via localhost loopback on Windows/macOS/Ubuntu, and opens
  /// browser auth flow on mobile.
  static Future<({String accessToken, String email})?> signInGoogle({
    required String clientId,
  }) async {
    if (clientId.trim().isEmpty) return null;
    final verifier = _generateCodeVerifier();
    final challenge = _codeChallenge(verifier);
    String capturedRedirect = 'com.auraday.app:/oauthredirect';

    if (supportsDesktopLoopback) {
      final code = await runDesktopLoopbackOAuth(
        buildAuthUri: (redirectUri) {
          capturedRedirect = redirectUri;
          return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
            'client_id': clientId.trim(),
            'redirect_uri': redirectUri,
            'response_type': 'code',
            'scope': _googleScopes,
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            'access_type': 'offline',
            'prompt': 'consent',
          });
        },
        launchBrowser: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
      );
      if (code == null) return null;

      final tokenResp = await http.post(
        Uri.https('oauth2.googleapis.com', '/token'),
        body: {
          'client_id': clientId.trim(),
          'code': code,
          'code_verifier': verifier,
          'grant_type': 'authorization_code',
          'redirect_uri': capturedRedirect,
        },
      );
      if (tokenResp.statusCode != 200) return null;
      final tokenJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
      final accessToken = tokenJson['access_token'] as String? ?? '';
      if (accessToken.isEmpty) return null;

      String email = 'Google Account';
      try {
        final me = await http.get(
          Uri.https('www.googleapis.com', '/oauth2/v2/userinfo'),
          headers: {'Authorization': 'Bearer $accessToken'},
        );
        if (me.statusCode == 200) {
          email = (jsonDecode(me.body) as Map<String, dynamic>)['email']
                  as String? ??
              email;
        }
      } catch (_) {}
      return (accessToken: accessToken, email: email);
    } else {
      final uri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': clientId.trim(),
        'redirect_uri': capturedRedirect,
        'response_type': 'code',
        'scope': _googleScopes,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      });
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return null;
    }
  }

  /// Runs OAuth 2.0 PKCE sign-in for Microsoft Outlook Calendar & MS To Do.
  static Future<({String accessToken, String email})?> signInOutlook({
    required String clientId,
  }) async {
    if (clientId.trim().isEmpty) return null;
    final verifier = _generateCodeVerifier();
    final challenge = _codeChallenge(verifier);
    String capturedRedirect = 'msauth://com.auraday.app/callback';

    if (supportsDesktopLoopback) {
      final code = await runDesktopLoopbackOAuth(
        buildAuthUri: (redirectUri) {
          capturedRedirect = redirectUri;
          return Uri.https(
            'login.microsoftonline.com',
            '/common/oauth2/v2.0/authorize',
            {
              'client_id': clientId.trim(),
              'redirect_uri': redirectUri,
              'response_type': 'code',
              'scope': _outlookScopes,
              'code_challenge': challenge,
              'code_challenge_method': 'S256',
            },
          );
        },
        launchBrowser: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
      );
      if (code == null) return null;

      final tokenResp = await http.post(
        Uri.https('login.microsoftonline.com', '/common/oauth2/v2.0/token'),
        body: {
          'client_id': clientId.trim(),
          'code': code,
          'code_verifier': verifier,
          'grant_type': 'authorization_code',
          'redirect_uri': capturedRedirect,
          'scope': _outlookScopes,
        },
      );
      if (tokenResp.statusCode != 200) return null;
      final tokenJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
      final accessToken = tokenJson['access_token'] as String? ?? '';
      if (accessToken.isEmpty) return null;

      String email = 'Outlook Account';
      try {
        final me = await http.get(
          Uri.https('graph.microsoft.com', '/v1.0/me'),
          headers: {'Authorization': 'Bearer $accessToken'},
        );
        if (me.statusCode == 200) {
          final m = jsonDecode(me.body) as Map<String, dynamic>;
          email = (m['mail'] ?? m['userPrincipalName'] ?? email) as String;
        }
      } catch (_) {}
      return (accessToken: accessToken, email: email);
    } else {
      final uri = Uri.https(
        'login.microsoftonline.com',
        '/common/oauth2/v2.0/authorize',
        {
          'client_id': clientId.trim(),
          'redirect_uri': capturedRedirect,
          'response_type': 'code',
          'scope': _outlookScopes,
          'code_challenge': challenge,
          'code_challenge_method': 'S256',
        },
      );
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return null;
    }
  }

  /// Syncs Google Calendar v3 + Google Tasks and Microsoft Graph Outlook Calendar + MS To Do.
  /// Falls back cleanly to rich Demo Mode events when Demo Mode is active.
  static Future<SyncResult> syncAll(OAuthIntegrationState oauth) async {
    if (oauth.demoMode) {
      return buildDemoSyncData();
    }

    final events = <CalendarEvent>[];
    final todos = <TodoItem>[];
    final syncedSources = <String>[];

    final now = DateTime.now();
    final rangeStart = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 2));
    final rangeEnd = rangeStart.add(const Duration(days: 21));

    if (oauth.googleConnected && oauth.googleAccessToken.isNotEmpty) {
      try {
        final gEvents = await _fetchGoogleCalendar(
          oauth.googleAccessToken,
          rangeStart,
          rangeEnd,
        );
        final gTasks = await _fetchGoogleTasks(oauth.googleAccessToken);
        events.addAll(gEvents);
        todos.addAll(gTasks);
        syncedSources.add('Google (${gEvents.length} events, ${gTasks.length} tasks)');
      } catch (_) {
        syncedSources.add('Google (token expired — please reconnect)');
      }
    }

    if (oauth.outlookConnected && oauth.outlookAccessToken.isNotEmpty) {
      try {
        final oEvents = await _fetchOutlookCalendar(
          oauth.outlookAccessToken,
          rangeStart,
          rangeEnd,
        );
        final oTasks = await _fetchOutlookTodos(oauth.outlookAccessToken);
        events.addAll(oEvents);
        todos.addAll(oTasks);
        syncedSources.add('Outlook (${oEvents.length} events, ${oTasks.length} tasks)');
      } catch (_) {
        syncedSources.add('Outlook (token expired — please reconnect)');
      }
    }

    if (syncedSources.isEmpty) {
      return const SyncResult(
        events: [],
        scheduledTodos: [],
        message: 'Connect Google or Outlook Calendar in Settings or Calendar Wizard.',
      );
    }

    return SyncResult(
      events: events,
      scheduledTodos: todos,
      message: 'Synced: ${syncedSources.join(' · ')}',
    );
  }

  static Future<List<CalendarEvent>> _fetchGoogleCalendar(
    String token,
    DateTime start,
    DateTime end,
  ) async {
    final uri = Uri.https(
      'www.googleapis.com',
      '/calendar/v3/calendars/primary/events',
      {
        'timeMin': start.toUtc().toIso8601String(),
        'timeMax': end.toUtc().toIso8601String(),
        'singleEvents': 'true',
        'orderBy': 'startTime',
      },
    );
    final resp = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (resp.statusCode != 200) throw Exception('Google Calendar API error');
    final items =
        (jsonDecode(resp.body) as Map<String, dynamic>)['items'] as List<dynamic>? ?? [];
    return items.map((raw) {
      final m = raw as Map<String, dynamic>;
      final startMap = m['start'] as Map<String, dynamic>? ?? {};
      final endMap = m['end'] as Map<String, dynamic>? ?? {};
      final isAllDay = startMap['date'] != null;
      final sTime = DateTime.parse(
        (startMap['dateTime'] ?? startMap['date']) as String,
      ).toLocal();
      final eTime = DateTime.parse(
        (endMap['dateTime'] ?? endMap['date']) as String,
      ).toLocal();
      return CalendarEvent(
        id: 'gcal_${m['id']}',
        title: m['summary'] as String? ?? '(Untitled Google Event)',
        description: m['description'] as String? ?? '',
        location: m['location'] as String? ?? '',
        startTime: sTime,
        endTime: eTime,
        isAllDay: isAllDay,
        source: TaskSource.google,
      );
    }).toList();
  }

  static Future<List<TodoItem>> _fetchGoogleTasks(String token) async {
    final resp = await http.get(
      Uri.https('tasks.googleapis.com', '/tasks/v1/lists/@default/tasks'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (resp.statusCode != 200) return [];
    final items =
        (jsonDecode(resp.body) as Map<String, dynamic>)['items'] as List<dynamic>? ?? [];
    return items.map((raw) {
      final m = raw as Map<String, dynamic>;
      return TodoItem(
        id: 'gtask_${m['id']}',
        externalId: m['id'] as String?,
        title: m['title'] as String? ?? 'Google Task',
        notes: m['notes'] as String? ?? '',
        listId: 'from_calendars',
        isCompleted: m['status'] == 'completed',
        inMyDay: true,
        dueDate: m['due'] != null ? DateTime.tryParse(m['due'] as String)?.toLocal() : null,
        source: TaskSource.google,
        createdAt: DateTime.now(),
      );
    }).toList();
  }

  static Future<List<CalendarEvent>> _fetchOutlookCalendar(
    String token,
    DateTime start,
    DateTime end,
  ) async {
    final uri = Uri.https('graph.microsoft.com', '/v1.0/me/calendarView', {
      'startDateTime': start.toUtc().toIso8601String(),
      'endDateTime': end.toUtc().toIso8601String(),
      '\$orderby': 'start/dateTime',
      '\$top': '50',
    });
    final resp = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (resp.statusCode != 200) throw Exception('Outlook Calendar API error');
    final items =
        (jsonDecode(resp.body) as Map<String, dynamic>)['value'] as List<dynamic>? ?? [];
    return items.map((raw) {
      final m = raw as Map<String, dynamic>;
      final s = (m['start'] as Map<String, dynamic>)['dateTime'] as String;
      final e = (m['end'] as Map<String, dynamic>)['dateTime'] as String;
      final loc = (m['location'] as Map<String, dynamic>?)?['displayName'] as String? ?? '';
      return CalendarEvent(
        id: 'outlook_${m['id']}',
        title: m['subject'] as String? ?? '(Untitled Outlook Event)',
        description: m['bodyPreview'] as String? ?? '',
        location: loc,
        startTime: DateTime.parse('${s}Z').toLocal(),
        endTime: DateTime.parse('${e}Z').toLocal(),
        isAllDay: m['isAllDay'] as bool? ?? false,
        source: TaskSource.outlook,
      );
    }).toList();
  }

  static Future<List<TodoItem>> _fetchOutlookTodos(String token) async {
    final listsResp = await http.get(
      Uri.https('graph.microsoft.com', '/v1.0/me/todo/lists'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (listsResp.statusCode != 200) return [];
    final lists =
        (jsonDecode(listsResp.body) as Map<String, dynamic>)['value'] as List<dynamic>? ?? [];
    if (lists.isEmpty) return [];
    final defaultListId = (lists.first as Map<String, dynamic>)['id'] as String;
    final tasksResp = await http.get(
      Uri.https('graph.microsoft.com', '/v1.0/me/todo/lists/$defaultListId/tasks'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (tasksResp.statusCode != 200) return [];
    final items =
        (jsonDecode(tasksResp.body) as Map<String, dynamic>)['value'] as List<dynamic>? ?? [];
    return items.map((raw) {
      final m = raw as Map<String, dynamic>;
      final dueMap = m['dueDateTime'] as Map<String, dynamic>?;
      return TodoItem(
        id: 'otodo_${m['id']}',
        externalId: m['id'] as String?,
        title: m['title'] as String? ?? 'Outlook Task',
        notes: (m['body'] as Map<String, dynamic>?)?['content'] as String? ?? '',
        listId: 'from_calendars',
        isCompleted: m['status'] == 'completed',
        isImportant: m['importance'] == 'high',
        inMyDay: true,
        dueDate: dueMap != null ? DateTime.tryParse(dueMap['dateTime'] as String) : null,
        source: TaskSource.outlook,
        createdAt: DateTime.now(),
      );
    }).toList();
  }

  static SyncResult buildDemoSyncData({DateTime? now}) {
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dayAfter = today.add(const Duration(days: 2));

    final demoEvents = [
      CalendarEvent(
        id: 'demo_outlook_1',
        title: 'Product Design Standup',
        description: 'Review sprint blockers & purple UI milestones',
        location: 'Microsoft Teams',
        startTime: today.add(const Duration(hours: 9, minutes: 30)),
        endTime: today.add(const Duration(hours: 10, minutes: 0)),
        source: TaskSource.outlook,
      ),
      CalendarEvent(
        id: 'demo_google_1',
        title: 'Lunch & Coffee Catch-up',
        description: 'Meet Sam downtown — check rain forecast before leaving',
        location: 'Violet Roasters Cafe',
        startTime: today.add(const Duration(hours: 12, minutes: 30)),
        endTime: today.add(const Duration(hours: 13, minutes: 30)),
        source: TaskSource.google,
      ),
      CalendarEvent(
        id: 'demo_outlook_2',
        title: 'Q4 Roadmap & Architecture Review',
        description: 'Finalize cross-platform release schedule for GitHub Releases',
        location: 'Conference Room B / Teams',
        startTime: today.add(const Duration(hours: 15, minutes: 0)),
        endTime: today.add(const Duration(hours: 16, minutes: 0)),
        source: TaskSource.outlook,
      ),
      CalendarEvent(
        id: 'demo_google_2',
        title: 'Evening Yoga & Stretch',
        description: '45 min mobility flow',
        location: 'Home Studio',
        startTime: today.add(const Duration(hours: 18, minutes: 30)),
        endTime: today.add(const Duration(hours: 19, minutes: 15)),
        source: TaskSource.google,
      ),
      CalendarEvent(
        id: 'demo_outlook_3',
        title: 'Client Demo Rehearsal',
        description: 'Dry run slides and live voice briefing preview',
        location: 'Microsoft Teams',
        startTime: tomorrow.add(const Duration(hours: 10, minutes: 0)),
        endTime: tomorrow.add(const Duration(hours: 11, minutes: 0)),
        source: TaskSource.outlook,
      ),
      CalendarEvent(
        id: 'demo_google_3',
        title: 'Dentist Checkup',
        description: 'Bring insurance card',
        location: 'Downtown Dental Studio',
        startTime: dayAfter.add(const Duration(hours: 14, minutes: 0)),
        endTime: dayAfter.add(const Duration(hours: 15, minutes: 0)),
        source: TaskSource.google,
      ),
    ];

    final demoScheduledTodos = [
      TodoItem(
        id: 'demo_todo_outlook_1',
        externalId: 'outlook_task_1',
        title: 'Send Q4 sprint deck before 3 PM Outlook review',
        notes: 'Pulled from Outlook Tasks & Calendar',
        listId: 'from_calendars',
        isImportant: true,
        inMyDay: true,
        dueDate: today.add(const Duration(hours: 14, minutes: 30)),
        priority: TaskPriority.high,
        source: TaskSource.outlook,
        subTasks: const [
          SubTask(id: 'os1', title: 'Update velocity metrics slide', isCompleted: true),
          SubTask(id: 'os2', title: 'Attach cross-platform build links', isCompleted: false),
          SubTask(id: 'os3', title: 'Share link in Teams channel', isCompleted: false),
        ],
        createdAt: today,
      ),
      TodoItem(
        id: 'demo_todo_google_1',
        externalId: 'google_task_1',
        title: 'Confirm dinner reservation & invite link',
        notes: 'Synced from Google Calendar / Google Tasks',
        listId: 'from_calendars',
        inMyDay: true,
        dueDate: today.add(const Duration(hours: 17, minutes: 0)),
        priority: TaskPriority.medium,
        source: TaskSource.google,
        subTasks: const [
          SubTask(id: 'gs1', title: 'Check dietary preferences', isCompleted: true),
          SubTask(id: 'gs2', title: 'Add address to Google Calendar event', isCompleted: false),
        ],
        createdAt: today,
      ),
    ];

    return SyncResult(
      events: demoEvents,
      scheduledTodos: demoScheduledTodos,
      message: 'Demo Mode active · Showing synced Outlook & Google Calendar schedules',
    );
  }
}
