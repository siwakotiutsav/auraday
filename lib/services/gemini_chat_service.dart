import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import 'ai_assistant_service.dart';

class GeminiToolCall {
  final String name;
  final Map<String, dynamic> args;

  const GeminiToolCall({required this.name, required this.args});
}

class GeminiTurnResult {
  final String text;
  final List<GeminiToolCall> toolCalls;
  final String providerUsed;
  final int estimatedTokens;
  final bool sentLocalContext;
  final bool isQuotaError;
  final bool isNetworkError;
  final String? error;

  const GeminiTurnResult({
    this.text = '',
    this.toolCalls = const [],
    required this.providerUsed,
    this.estimatedTokens = 0,
    this.sentLocalContext = false,
    this.isQuotaError = false,
    this.isNetworkError = false,
    this.error,
  });
}

class GeminiModelCheckResult {
  final bool ok;
  final List<String> availableModels;
  final String message;

  const GeminiModelCheckResult({
    required this.ok,
    this.availableModels = const [],
    required this.message,
  });
}

/// General-purpose Gemini & multi-provider AI service with:
/// - **Unrestricted conversational assistance** (physics, coding, exams, research, ideas, etc.)
/// - **Structured Gemini Function Calling** across Tasks, Calendar, Reminders, Focus, Research & Detox
/// - **SSE Streaming responses** (`streamGenerateContent?alt=sse`)
/// - **Multi-turn conversation history**
/// - **Model availability checks**, **429 quota auto-fallback (`gemini-2.5-flash` → `gemini-2.5-flash-lite`)**, and **network failure recovery**
/// - **Scoped minimal privacy**: only attaches Koshira workspace context when the user's request actually relates to their schedule/tasks/habits/focus/research/detox — never uploads the entire local database.
class GeminiChatService {
  static const String defaultFreeModel = 'gemini-2.5-flash';
  static const String quotaFallbackModel = 'gemini-2.5-flash-lite';

  /// Determines whether the user's prompt references their Koshira workspace
  /// so general knowledge questions (e.g. "Explain quantum mechanics") transmit
  /// ZERO local productivity data to Gemini servers.
  static bool promptNeedsWorkspaceContext(String prompt) {
    final lower = prompt.toLowerCase();
    return RegExp(
      r'\b(my\s+(task|tasks|todo|to-do|day|week|calendar|schedule|meeting|meetings|reminder|reminders|habit|habits|focus|research|detox|deadline|agenda|plan|project)|'
      r'create\s+(a\s+)?(task|reminder|event|meeting|habit|focus|research|detox)|'
      r'(delete|remove|complete|finish|mark|reschedule|move|snooze|prioritize|edit)\s+(all\s+|my\s+|the\s+|this\s+)?(task|tasks|reminder|reminders|event|meeting|habit)|'
      r'start\s+(a\s+)?(focus|pomodoro|detox|research)|stop\s+(my\s+)?(focus|detox)|'
      r'plan\s+my\s+(day|week)|summarize\s+(my|tomorrow)|what.?s\s+on\s+my|overdue|milestones)\b',
    ).hasMatch(lower);
  }

  /// Tools that perform destructive or significant state changes and MUST
  /// pause for explicit user confirmation before mutating Koshira data.
  static bool requiresConfirmation(
    String toolName,
    Map<String, dynamic> args,
  ) {
    if (toolName == 'delete_all_tasks' ||
        toolName == 'delete_task' ||
        toolName == 'delete_calendar_event') {
      return true;
    }
    if (toolName == 'start_detox_session' &&
        (args['enforcementMode']?.toString().toLowerCase() == 'hard')) {
      return true;
    }
    return false;
  }

  /// Structured Gemini Function Declarations across all 6 Koshira domains.
  static List<Map<String, dynamic>> get functionDeclarations => const [
        // --- TASKS ---
        {
          'name': 'create_task',
          'description': 'Create a new task in Koshira To-Do.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'title': {'type': 'STRING', 'description': 'Task title'},
              'dueIso': {
                'type': 'STRING',
                'description': 'Optional ISO-8601 due date/time',
              },
              'priority': {
                'type': 'STRING',
                'enum': ['low', 'medium', 'high', 'urgent'],
              },
              'inMyDay': {'type': 'BOOLEAN'},
            },
            'required': ['title'],
          },
        },
        {
          'name': 'edit_task',
          'description': 'Rename or update an existing task.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING', 'description': 'Existing task title or keywords'},
              'newTitle': {'type': 'STRING', 'description': 'Updated task title'},
              'priority': {
                'type': 'STRING',
                'enum': ['low', 'medium', 'high', 'urgent'],
              },
            },
            'required': ['query'],
          },
        },
        {
          'name': 'complete_task',
          'description': 'Mark an existing task as completed.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING', 'description': 'Task title or keywords'},
            },
            'required': ['query'],
          },
        },
        {
          'name': 'delete_task',
          'description':
              'Delete a specific task (requires explicit user confirmation).',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING', 'description': 'Task title to delete'},
            },
            'required': ['query'],
          },
        },
        {
          'name': 'delete_all_tasks',
          'description':
              'Delete all tasks in Koshira (destructive — ALWAYS requires explicit user confirmation).',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'reason': {'type': 'STRING'},
            },
          },
        },
        {
          'name': 'reschedule_task',
          'description': 'Move a task to a new due date/time.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING', 'description': 'Task title or keywords'},
              'newDueIso': {'type': 'STRING', 'description': 'New ISO-8601 due date/time'},
            },
            'required': ['query', 'newDueIso'],
          },
        },
        {
          'name': 'prioritize_task',
          'description': 'Set priority level or star importance on a task.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING'},
              'priority': {
                'type': 'STRING',
                'enum': ['low', 'medium', 'high', 'urgent'],
              },
            },
            'required': ['query', 'priority'],
          },
        },
        // --- CALENDAR ---
        {
          'name': 'review_calendar',
          'description': 'Review scheduled calendar events for today or tomorrow.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'day': {'type': 'STRING', 'enum': ['today', 'tomorrow']},
            },
          },
        },
        {
          'name': 'create_calendar_event',
          'description': 'Create a new event on the Koshira calendar.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'title': {'type': 'STRING'},
              'startIso': {'type': 'STRING'},
              'durationMinutes': {'type': 'INTEGER'},
            },
            'required': ['title', 'startIso'],
          },
        },
        {
          'name': 'modify_calendar_event',
          'description': 'Move or reschedule an existing calendar event.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING'},
              'newStartIso': {'type': 'STRING'},
            },
            'required': ['query', 'newStartIso'],
          },
        },
        {
          'name': 'suggest_schedule',
          'description': 'Analyze calendar gaps and suggest optimal focus/schedule slots.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'topic': {'type': 'STRING'},
            },
          },
        },
        // --- REMINDERS ---
        {
          'name': 'create_reminder',
          'description': 'Schedule a new Koshira reminder.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'title': {'type': 'STRING'},
              'scheduledIso': {'type': 'STRING'},
            },
            'required': ['title'],
          },
        },
        {
          'name': 'edit_reminder',
          'description': 'Modify an existing reminder title or scheduled time.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING'},
              'newTitle': {'type': 'STRING'},
              'newScheduledIso': {'type': 'STRING'},
            },
            'required': ['query'],
          },
        },
        {
          'name': 'snooze_reminder',
          'description': 'Snooze an active reminder by a number of minutes.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING'},
              'minutes': {'type': 'INTEGER'},
            },
            'required': ['query'],
          },
        },
        {
          'name': 'complete_reminder',
          'description': 'Mark a reminder as completed.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'query': {'type': 'STRING'},
            },
            'required': ['query'],
          },
        },
        // --- FOCUS ---
        {
          'name': 'start_focus_session',
          'description': 'Start a Pomodoro or Deep Work focus session.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'minutes': {'type': 'INTEGER'},
              'mode': {'type': 'STRING', 'enum': ['pomodoro', 'deepWork']},
            },
          },
        },
        {
          'name': 'stop_focus_session',
          'description': 'Stop or pause the active focus session.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {},
          },
        },
        {
          'name': 'schedule_focus_block',
          'description': 'Schedule deep work focus blocks onto open calendar slots.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'minutes': {'type': 'INTEGER'},
            },
          },
        },
        // --- RESEARCH ---
        {
          'name': 'create_research_project',
          'description': 'Set or create the active Research Mode project and goal.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'projectName': {'type': 'STRING'},
              'goal': {'type': 'STRING'},
            },
            'required': ['projectName'],
          },
        },
        {
          'name': 'create_research_task',
          'description': 'Add a task to the active Research Mode project.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'title': {'type': 'STRING'},
              'dueIso': {'type': 'STRING'},
            },
            'required': ['title'],
          },
        },
        {
          'name': 'plan_research_milestones',
          'description': 'Generate structured milestones for a research project.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'projectName': {'type': 'STRING'},
            },
          },
        },
        {
          'name': 'review_research_progress',
          'description': 'Review current research project focus time, streak, and remaining tasks.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {},
          },
        },
        // --- DETOX ---
        {
          'name': 'configure_detox_session',
          'description': 'Configure Detox Mode focus goal, duration, or blocked websites/apps.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'focusGoal': {'type': 'STRING'},
              'durationMinutes': {'type': 'INTEGER'},
              'enforcementMode': {'type': 'STRING', 'enum': ['soft', 'hard']},
              'addWebsites': {
                'type': 'ARRAY',
                'items': {'type': 'STRING'},
              },
            },
          },
        },
        {
          'name': 'start_detox_session',
          'description': 'Start a Detox Mode distraction-blocking session.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'durationMinutes': {'type': 'INTEGER'},
              'enforcementMode': {'type': 'STRING', 'enum': ['soft', 'hard']},
            },
          },
        },
        {
          'name': 'review_detox_progress',
          'description': 'Review Detox Mode status, remaining timer, and completed sessions.',
          'parameters': {
            'type': 'OBJECT',
            'properties': {},
          },
        },
      ];

  /// Queries Gemini's `/v1beta/models` endpoint to verify API key validity and
  /// discover which free-tier models are currently available on the user's account.
  static Future<GeminiModelCheckResult> checkModelAvailability(
    String apiKey,
  ) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      return const GeminiModelCheckResult(
        ok: false,
        message: 'Enter a Gemini API key from aistudio.google.com to test availability.',
      );
    }
    try {
      final uri = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models',
        {'key': key},
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return const GeminiModelCheckResult(
          ok: false,
          message: 'API key rejected (HTTP 401/403). Verify your key in Google AI Studio.',
        );
      }
      if (resp.statusCode == 429) {
        return const GeminiModelCheckResult(
          ok: false,
          message: 'Rate limit reached (HTTP 429). Wait a moment and try again.',
        );
      }
      if (resp.statusCode != 200) {
        return GeminiModelCheckResult(
          ok: false,
          message: 'Gemini API returned HTTP ${resp.statusCode}.',
        );
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawModels = data['models'] as List<dynamic>? ?? const [];
      final names = <String>[];
      for (final m in rawModels.whereType<Map<String, dynamic>>()) {
        final methods = (m['supportedGenerationMethods'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        if (!methods.contains('generateContent')) continue;
        final full = (m['name'] as String? ?? '').replaceFirst('models/', '');
        if (full.startsWith('gemini-')) {
          names.add(full);
        }
      }
      return GeminiModelCheckResult(
        ok: true,
        availableModels: names,
        message: names.isEmpty
            ? 'Connected, but no Gemini text models were returned.'
            : 'Connected! ${names.length} Gemini models available (recommended: $defaultFreeModel).',
      );
    } catch (e) {
      return GeminiModelCheckResult(
        ok: false,
        message: 'Could not reach Gemini API (check internet connection): $e',
      );
    }
  }

  static String _buildScopedWorkspaceContext({
    required String prompt,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<ReminderItem> reminders,
    required ResearchModeState research,
    required DetoxModeState detox,
  }) {
    final now = DateTime.now();
    final lower = prompt.toLowerCase();
    final lines = <String>[
      'Current Local Time: ${DateFormat('EEEE, MMM d, yyyy h:mm a').format(now)}',
    ];

    final includeAll = RegExp(r'\b(day|week|overview|summary|agenda|plan)\b')
        .hasMatch(lower);

    if (includeAll || RegExp(r'\b(task|todo|to-do|overdue|priorit)').hasMatch(lower)) {
      final open = todos.where((t) => !t.isCompleted).take(8).toList();
      lines.add(
        'Open Tasks (${open.length} shown of ${todos.where((t) => !t.isCompleted).length}): '
        '${open.map((t) => '"${t.title}" [${t.priority.label}${t.dueDate != null ? ', due ${DateFormat('MMM d').format(t.dueDate!)}' : ''}]').join('; ')}',
      );
    }
    if (includeAll || RegExp(r'\b(calendar|meeting|event|schedule|tomorrow)').hasMatch(lower)) {
      final upcoming = events
          .where((e) => e.endTime.isAfter(now.subtract(const Duration(hours: 2))))
          .take(6)
          .toList();
      lines.add(
        'Upcoming Events (${upcoming.length}): '
        '${upcoming.map((e) => '"${e.title}" (${DateFormat('EEE h:mm a').format(e.startTime)})').join('; ')}',
      );
    }
    if (includeAll || lower.contains('reminder')) {
      final activeRems = reminders
          .where((r) => !r.isCompleted && !r.isDismissed)
          .take(5)
          .toList();
      lines.add(
        'Active Reminders (${activeRems.length}): '
        '${activeRems.map((r) => '"${r.title}" at ${DateFormat('EEE h:mm a').format(r.scheduledAt)}').join('; ')}',
      );
    }
    if (includeAll || lower.contains('research') || lower.contains('milestone')) {
      lines.add(
        'Research Project: "${research.currentProject}" (${research.focusMinutesToday}m today, ${research.researchStreakDays}d streak, ${research.milestones.where((m) => !m.isCompleted).length} open milestones)',
      );
    }
    if (includeAll || lower.contains('detox')) {
      lines.add(
        'Detox Mode: ${detox.status.label}, goal "${detox.currentFocusGoal}", ${detox.blockedApps.length} blocked apps, ${detox.blockedWebsites.length} blocked sites',
      );
    }
    return lines.join('\n');
  }

  /// Sends a general-purpose or productivity prompt to the configured AI
  /// provider with conversation history, SSE streaming (for Gemini), and
  /// structured function calling when relevant.
  static Future<GeminiTurnResult> sendChatTurn({
    required String userPrompt,
    required List<AiChatMessage> history,
    required AiSettings settings,
    required ExecutionPrivacyMode privacyMode,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<ReminderItem> reminders,
    required ResearchModeState research,
    required DetoxModeState detox,
    void Function(String accumulatedText)? onStreamDelta,
  }) async {
    final trimmed = userPrompt.trim();
    final needsContext = promptNeedsWorkspaceContext(trimmed);

    // Respect Local Only privacy mode strictly
    if (privacyMode == ExecutionPrivacyMode.localOnly &&
        !settings.provider.isLocalOffline) {
      return const GeminiTurnResult(
        providerUsed: 'Local Only Privacy Mode',
        error:
            'Local Only mode blocks cloud AI requests. Switch to Hybrid or Cloud Enhanced in AI Settings (or select Ollama / Local NPU) to answer general questions.',
      );
    }

    final apiKey = settings.activeApiKey.isNotEmpty
        ? settings.activeApiKey
        : (settings.provider == AiProviderType.gemini
            ? AppConfig.defaultGeminiApiKey
            : '');

    if (settings.provider.requiresApiKey && apiKey.trim().isEmpty) {
      return GeminiTurnResult(
        providerUsed: settings.provider.label,
        error:
            'Add your free ${settings.provider.label} API key in AI Settings (aistudio.google.com for Gemini) to enable full conversational AI.',
      );
    }

    final systemPrompt = [
      'You are Koshira, a helpful, intelligent general-purpose AI assistant and personal productivity companion.',
      'Answer ANY general question clearly and thoughtfully (science, physics, coding, research concepts, presentations, exam preparation, writing, brainstorming, etc.).',
      'When the user asks to create, edit, complete, delete, reschedule, prioritize, or review Koshira Tasks, Calendar events, Reminders, Focus sessions, Research projects, or Detox sessions, call the provided structured functions rather than claiming you already modified their app.',
      if (needsContext)
        '\nScoped Koshira Workspace Context (shared ONLY because this request references your workspace):\n'
            '${_buildScopedWorkspaceContext(prompt: trimmed, todos: todos, events: events, reminders: reminders, research: research, detox: detox)}',
    ].join('\n');

    // Gemini native path: SSE streaming + structured function calling + 429 fallback
    if (settings.provider == AiProviderType.gemini) {
      final primaryModel =
          settings.model.trim().isEmpty ? defaultFreeModel : settings.model.trim();
      var res = await _callGeminiStreaming(
        model: primaryModel,
        apiKey: apiKey.trim(),
        systemPrompt: systemPrompt,
        history: history,
        userPrompt: trimmed,
        includeTools: needsContext,
        sentLocalContext: needsContext,
        onStreamDelta: onStreamDelta,
      );

      // Automatic quota recovery: if 429 on primary model, retry once on gemini-2.5-flash-lite
      if (res.isQuotaError && primaryModel != quotaFallbackModel) {
        res = await _callGeminiStreaming(
          model: quotaFallbackModel,
          apiKey: apiKey.trim(),
          systemPrompt: systemPrompt,
          history: history,
          userPrompt: trimmed,
          includeTools: needsContext,
          sentLocalContext: needsContext,
          onStreamDelta: onStreamDelta,
        );
      }
      return res;
    }

    // Other configured providers (OpenRouter, OpenAI, Ollama, Local NPU)
    try {
      final client = AiAssistantService.clientFor(settings.provider);
      final transcriptHistory = history
          .take(6)
          .map((m) => '${m.isUser ? "User" : "Assistant"}: ${m.text}')
          .join('\n');
      final fullPrompt = transcriptHistory.isEmpty
          ? trimmed
          : 'Recent conversation:\n$transcriptHistory\n\nUser: $trimmed';

      final r = await client.complete(
        systemPrompt: systemPrompt,
        userPrompt: fullPrompt,
        model: settings.model,
        apiKey: apiKey.trim(),
        baseUrl: settings.provider == AiProviderType.localNpu
            ? settings.localNpuBaseUrl
            : settings.ollamaBaseUrl,
      );
      onStreamDelta?.call(r.text);
      return GeminiTurnResult(
        text: r.text,
        providerUsed: '${settings.provider.label} (${settings.model})',
        estimatedTokens: r.tokens,
        sentLocalContext: needsContext,
      );
    } catch (e) {
      return GeminiTurnResult(
        providerUsed: settings.provider.label,
        isNetworkError: true,
        error: 'Could not reach ${settings.provider.label}: $e',
      );
    }
  }

  static Future<GeminiTurnResult> _callGeminiStreaming({
    required String model,
    required String apiKey,
    required String systemPrompt,
    required List<AiChatMessage> history,
    required String userPrompt,
    required bool includeTools,
    required bool sentLocalContext,
    void Function(String accumulatedText)? onStreamDelta,
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:streamGenerateContent',
      {'alt': 'sse', 'key': apiKey},
    );

    final contents = <Map<String, dynamic>>[];
    for (final msg in history.take(10)) {
      if (msg.text.trim().isEmpty) continue;
      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': [
          {'text': msg.text}
        ],
      });
    }
    contents.add({
      'role': 'user',
      'parts': [
        {'text': userPrompt}
      ],
    });

    final body = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt}
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.65,
        'maxOutputTokens': 2048,
      },
      if (includeTools)
        'tools': [
          {'functionDeclarations': functionDeclarations}
        ],
    };

    final client = http.Client();
    try {
      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
      final streamed =
          await client.send(request).timeout(const Duration(seconds: 30));

      if (streamed.statusCode == 429) {
        return GeminiTurnResult(
          providerUsed: 'Google Gemini ($model)',
          isQuotaError: true,
          error:
              'Gemini free-tier quota limit reached (HTTP 429). Please wait a minute or switch to gemini-2.5-flash-lite.',
        );
      }
      if (streamed.statusCode == 401 || streamed.statusCode == 403) {
        return GeminiTurnResult(
          providerUsed: 'Google Gemini ($model)',
          error:
              'Gemini API key was rejected (HTTP ${streamed.statusCode}). Check your API key in AI Settings.',
        );
      }
      if (streamed.statusCode == 404) {
        return GeminiTurnResult(
          providerUsed: 'Google Gemini ($model)',
          error:
              'Model "$model" is not available on your API key (HTTP 404). Tap "Check Models" in AI Settings to pick an available model.',
        );
      }
      if (streamed.statusCode != 200) {
        return GeminiTurnResult(
          providerUsed: 'Google Gemini ($model)',
          error: 'Gemini API error (HTTP ${streamed.statusCode}).',
        );
      }

      final textBuf = StringBuffer();
      final toolCalls = <GeminiToolCall>[];
      int tokens = 0;

      await for (final line in streamed.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload.isEmpty || payload == '[DONE]') continue;
        try {
          final chunk = jsonDecode(payload) as Map<String, dynamic>;
          final usage = chunk['usageMetadata'] as Map<String, dynamic>?;
          if (usage != null && usage['totalTokenCount'] is num) {
            tokens = (usage['totalTokenCount'] as num).toInt();
          }
          final candidates = chunk['candidates'] as List<dynamic>? ?? const [];
          for (final cand in candidates.whereType<Map<String, dynamic>>()) {
            final content = cand['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>? ?? const [];
            for (final part in parts.whereType<Map<String, dynamic>>()) {
              final delta = part['text'] as String?;
              if (delta != null && delta.isNotEmpty) {
                textBuf.write(delta);
                onStreamDelta?.call(textBuf.toString());
              }
              final fc = part['functionCall'] as Map<String, dynamic>?;
              if (fc != null && fc['name'] is String) {
                toolCalls.add(
                  GeminiToolCall(
                    name: fc['name'] as String,
                    args: (fc['args'] as Map?)?.cast<String, dynamic>() ??
                        const <String, dynamic>{},
                  ),
                );
              }
            }
          }
        } catch (_) {
          // Skip malformed SSE line cleanly
        }
      }

      final finalText = textBuf.toString().trim();
      return GeminiTurnResult(
        text: finalText,
        toolCalls: toolCalls,
        providerUsed: 'Google Gemini ($model)',
        estimatedTokens: tokens > 0
            ? tokens
            : ((userPrompt.length + finalText.length) ~/ 4),
        sentLocalContext: sentLocalContext,
      );
    } on TimeoutException {
      return GeminiTurnResult(
        providerUsed: 'Google Gemini ($model)',
        isNetworkError: true,
        error: 'Gemini timed out. Check your connection and try again.',
      );
    } catch (e) {
      return GeminiTurnResult(
        providerUsed: 'Google Gemini ($model)',
        isNetworkError: true,
        error: 'Network error reaching Gemini (offline or blocked): $e',
      );
    } finally {
      client.close();
    }
  }
}
