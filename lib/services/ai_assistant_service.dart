import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../models/models.dart';

enum AiActionType {
  planMyWeek,
  breakProjectIntoTasks,
  generateStudySchedule,
  summarizeTomorrowsAgenda,
  suggestPriorities,
  suggestHabitImprovements,
  createTaskList,
  suggestRecurrence,
}

extension AiActionTypeX on AiActionType {
  String get title => switch (this) {
        AiActionType.planMyWeek => 'Plan My Week',
        AiActionType.breakProjectIntoTasks => 'Break Project Into Tasks',
        AiActionType.generateStudySchedule => 'Generate Study Schedule',
        AiActionType.summarizeTomorrowsAgenda => "Summarize Tomorrow's Agenda",
        AiActionType.suggestPriorities => 'Suggest Priorities',
        AiActionType.suggestHabitImprovements => 'Suggest Habit Improvements',
        AiActionType.createTaskList => 'Create Task List',
        AiActionType.suggestRecurrence => 'AI Recurrence Suggestion',
      };

  String get promptHint => switch (this) {
        AiActionType.planMyWeek => 'Any focus goals or constraints this week?',
        AiActionType.breakProjectIntoTasks => 'Describe your project or deliverable...',
        AiActionType.generateStudySchedule => 'Subject, exam date & hours/day...',
        AiActionType.summarizeTomorrowsAgenda => 'Optional focus question for tomorrow...',
        AiActionType.suggestPriorities => 'Any urgent deadlines to weigh?',
        AiActionType.suggestHabitImprovements => 'Which habit do you want to level up?',
        AiActionType.createTaskList => 'Topic for your new task list (e.g., Moving apartment)...',
        AiActionType.suggestRecurrence => 'Describe the recurring habit or chore...',
      };
}

class AiSuggestedTask {
  final String title;
  final TaskPriority priority;
  final List<String> subtasks;
  final RecurrenceConfig recurrence;
  final int daysFromNow;

  const AiSuggestedTask({
    required this.title,
    this.priority = TaskPriority.medium,
    this.subtasks = const [],
    this.recurrence = const RecurrenceConfig(),
    this.daysFromNow = 0,
  });
}

class AiAssistantResponse {
  final String text;
  final List<AiSuggestedTask> suggestedTasks;
  final String providerUsed;
  final int estimatedTokens;
  final bool usedOfflineFallback;

  const AiAssistantResponse({
    required this.text,
    this.suggestedTasks = const [],
    required this.providerUsed,
    this.estimatedTokens = 0,
    this.usedOfflineFallback = false,
  });
}

/// Abstract provider contract so Gemini, OpenAI, OpenRouter, and Ollama can be
/// swapped seamlessly without changing any UI code.
abstract class AiProviderClient {
  Future<({String text, int tokens})> complete({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String apiKey,
    required String baseUrl,
  });
}

class GeminiProviderClient implements AiProviderClient {
  @override
  Future<({String text, int tokens})> complete({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String apiKey,
    required String baseUrl,
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
      {'key': apiKey},
    );
    final resp = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {'text': systemPrompt}
              ],
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': userPrompt}
                ],
              }
            ],
            'generationConfig': {'temperature': 0.5, 'maxOutputTokens': 900},
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (resp.statusCode != 200) {
      throw Exception('Gemini API HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? [];
    final text = candidates.isNotEmpty
        ? (((candidates.first as Map<String, dynamic>)['content']
                as Map<String, dynamic>)['parts'] as List<dynamic>)
            .map((p) => (p as Map<String, dynamic>)['text'] ?? '')
            .join('\n')
        : '';
    final usage = data['usageMetadata'] as Map<String, dynamic>?;
    final tokens = (usage?['totalTokenCount'] as num?)?.toInt() ??
        ((userPrompt.length + text.length) ~/ 4);
    return (text: text.trim(), tokens: tokens);
  }
}

class OpenAiCompatibleProviderClient implements AiProviderClient {
  final String endpointHost;
  final String endpointPath;
  final Map<String, String> extraHeaders;

  const OpenAiCompatibleProviderClient({
    required this.endpointHost,
    required this.endpointPath,
    this.extraHeaders = const {},
  });

  @override
  Future<({String text, int tokens})> complete({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String apiKey,
    required String baseUrl,
  }) async {
    final uri = Uri.https(endpointHost, endpointPath);
    final resp = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
            ...extraHeaders,
          },
          body: jsonEncode({
            'model': model,
            'messages': [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userPrompt},
            ],
            'temperature': 0.5,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (resp.statusCode != 200) {
      throw Exception('$endpointHost HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? [];
    final text = choices.isNotEmpty
        ? ((choices.first as Map<String, dynamic>)['message']
                as Map<String, dynamic>)['content'] as String? ??
            ''
        : '';
    final usage = data['usage'] as Map<String, dynamic>?;
    final tokens = (usage?['total_tokens'] as num?)?.toInt() ??
        ((userPrompt.length + text.length) ~/ 4);
    return (text: text.trim(), tokens: tokens);
  }
}

class OllamaProviderClient implements AiProviderClient {
  @override
  Future<({String text, int tokens})> complete({
    required String systemPrompt,
    required String userPrompt,
    required String model,
    required String apiKey,
    required String baseUrl,
  }) async {
    final cleanBase = baseUrl.trim().isEmpty
        ? 'http://127.0.0.1:11434'
        : baseUrl.trim().replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$cleanBase/api/chat');
    final resp = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model,
            'stream': false,
            'messages': [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userPrompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 40));

    if (resp.statusCode != 200) {
      throw Exception('Ollama HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final msg = data['message'] as Map<String, dynamic>?;
    final text = msg?['content'] as String? ?? '';
    final tokens = ((userPrompt.length + text.length) ~/ 4);
    return (text: text.trim(), tokens: tokens);
  }
}

class AiAssistantService {
  static AiProviderClient clientFor(AiProviderType type) => switch (type) {
        AiProviderType.gemini => GeminiProviderClient(),
        AiProviderType.openai => const OpenAiCompatibleProviderClient(
            endpointHost: 'api.openai.com',
            endpointPath: '/v1/chat/completions',
          ),
        AiProviderType.openrouter => const OpenAiCompatibleProviderClient(
            endpointHost: 'openrouter.ai',
            endpointPath: '/api/v1/chat/completions',
            extraHeaders: {
              'HTTP-Referer': 'https://github.com/siwakotiutsav/auraday',
              'X-Title': 'AuraDay',
            },
          ),
        AiProviderType.ollama => OllamaProviderClient(),
      };

  static Future<AiAssistantResponse> runAction({
    required AiActionType action,
    required String userInput,
    required AiSettings settings,
    ExecutionPrivacyMode privacyMode = ExecutionPrivacyMode.hybrid,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<HabitItem> habits,
  }) async {
    final localPlan = _buildSmartLocalResponse(
      action: action,
      userInput: userInput,
      todos: todos,
      events: events,
      habits: habits,
    );

    // Enforce Local Only privacy mode: never send data to cloud LLM providers.
    if (privacyMode == ExecutionPrivacyMode.localOnly &&
        settings.provider != AiProviderType.ollama) {
      return AiAssistantResponse(
        text: localPlan.text,
        suggestedTasks: localPlan.suggestedTasks,
        providerUsed: 'Local Only Mode (Offline Smart Planner)',
        estimatedTokens: 0,
        usedOfflineFallback: true,
      );
    }

    final apiKey = settings.activeApiKey.isNotEmpty
        ? settings.activeApiKey
        : (settings.provider == AiProviderType.gemini
            ? AppConfig.defaultGeminiApiKey
            : '');

    final canCallRemote =
        !settings.provider.requiresApiKey || apiKey.trim().isNotEmpty;

    if (!canCallRemote) {
      return localPlan;
    }

    final contextSummary = _buildContextPrompt(
      todos: todos,
      events: events,
      habits: habits,
    );
    const systemPrompt =
        'You are AuraDay AI, a concise, practical personal productivity assistant. '
        'Respond with clear bullet points, actionable priorities, realistic times, and encouraging tone.';
    final fullPrompt =
        'Action: ${action.title}\nUser request: ${userInput.trim().isEmpty ? '(use current schedule)' : userInput.trim()}\n\n$contextSummary';

    try {
      final client = clientFor(settings.provider);
      final result = await client.complete(
        systemPrompt: systemPrompt,
        userPrompt: fullPrompt,
        model: settings.model,
        apiKey: apiKey,
        baseUrl: settings.ollamaBaseUrl,
      );
      if (result.text.isEmpty) return localPlan;
      return AiAssistantResponse(
        text: result.text,
        suggestedTasks: localPlan.suggestedTasks,
        providerUsed: '${settings.provider.label} (${settings.model})',
        estimatedTokens: result.tokens,
        usedOfflineFallback: false,
      );
    } catch (_) {
      return localPlan;
    }
  }

  static String _buildContextPrompt({
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<HabitItem> habits,
  }) {
    final pending = todos.where((t) => !t.isCompleted).take(8).toList();
    final upcoming = events.take(6).toList();
    final now = DateTime.now();
    return [
      'Current Date: ${DateFormat('EEEE, MMM d, yyyy').format(now)}',
      'Open To-Dos (${pending.length}): ${pending.map((t) => '${t.title} [${t.priority.label}]').join('; ')}',
      'Upcoming Calendar Events (${upcoming.length}): ${upcoming.map((e) => '${e.title} at ${DateFormat('EEE h:mm a').format(e.startTime)} (${e.source.label})').join('; ')}',
      'Habits: ${habits.map((h) => '${h.title} (${h.currentStreak(now)}d streak)').join(', ')}',
    ].join('\n');
  }

  static AiAssistantResponse _buildSmartLocalResponse({
    required AiActionType action,
    required String userInput,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<HabitItem> habits,
  }) {
    final topic = userInput.trim();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final pending = todos.where((t) => !t.isCompleted).toList();

    switch (action) {
      case AiActionType.planMyWeek:
        final top = pending.take(4).toList();
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready · Add Gemini key for live LLM)',
          usedOfflineFallback: true,
          text: [
            '### Weekly Focus Plan (${DateFormat('MMM d').format(now)} – ${DateFormat('MMM d').format(now.add(const Duration(days: 6)))})',
            if (topic.isNotEmpty) '**Focus theme:** $topic',
            '• **Mon–Tue (Deep Work):** Tackle highest-priority items first (${top.isNotEmpty ? top.first.title : 'Core milestone'}).',
            '• **Wed (Mid-Week Reset):** Review Outlook & Google calendars, clear smaller errands, and check habit streaks.',
            '• **Thu–Fri (Ship & Wrap):** Finish remaining deliverables and schedule a 15-minute Friday review.',
            '• **Weekend (Recharge):** Protect rest time and prep next week\'s Morning Briefing.',
          ].join('\n'),
          suggestedTasks: [
            AiSuggestedTask(
              title: topic.isNotEmpty ? 'Weekly kickoff: $topic' : 'Weekly kickoff & priority block',
              priority: TaskPriority.high,
              subtasks: const [
                'Lock top 3 outcomes for the week',
                'Block two 90-minute focus sessions on calendar',
                'Clear urgent inbox/calendar items',
              ],
              recurrence: const RecurrenceConfig(
                frequency: RecurrenceFrequency.weekly,
                weekdays: [DateTime.monday],
              ),
            ),
          ],
        );

      case AiActionType.breakProjectIntoTasks:
        final project = topic.isEmpty ? 'Key Project' : topic;
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text: [
            '### Project Breakdown: $project',
            '1. **Scope & Research** — Define goals, constraints, and deadline.',
            '2. **Architecture / Outline** — Sketch milestones and assign estimates.',
            '3. **Core Execution Sprint** — Complete primary deliverable in focused Pomodoro blocks.',
            '4. **Review, Polish & Ship** — QA checklist, stakeholder feedback, and final delivery.',
          ].join('\n'),
          suggestedTasks: [
            AiSuggestedTask(
              title: '$project — Phase 1: Scope & Outline',
              priority: TaskPriority.high,
              daysFromNow: 1,
              subtasks: const [
                'Write one-paragraph goal definition',
                'List deliverables and deadline',
                'Gather all reference materials',
              ],
            ),
            AiSuggestedTask(
              title: '$project — Phase 2: Core Build & Review',
              priority: TaskPriority.urgent,
              daysFromNow: 4,
              subtasks: const [
                'Complete main draft / build',
                'Run self-review & polish',
                'Finalize and deliver',
              ],
            ),
          ],
        );

      case AiActionType.generateStudySchedule:
        final subject = topic.isEmpty ? 'Upcoming Exam' : topic;
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text: [
            '### Spaced-Repetition Study Schedule: $subject',
            '• **Day 1 (Concept Map):** Review syllabus, highlight weak topics, create summary sheet (50m).',
            '• **Day 2–3 (Active Recall):** Two 25m Pomodoro blocks daily + flashcards without peeking.',
            '• **Day 4 (Practice Test):** Timed mock questions focusing on missed concepts.',
            '• **Day 5 (Final Light Review):** Quick recap before sleep — no late-night cramming!',
          ].join('\n'),
          suggestedTasks: [
            AiSuggestedTask(
              title: 'Study Sprint: $subject',
              priority: TaskPriority.high,
              daysFromNow: 0,
              recurrence: const RecurrenceConfig(
                frequency: RecurrenceFrequency.daily,
                endAfterOccurrences: 5,
              ),
              subtasks: const [
                'Review summary notes (15 min)',
                'Active recall & practice problems (30 min)',
                'Log tricky questions for tomorrow',
              ],
            ),
          ],
        );

      case AiActionType.summarizeTomorrowsAgenda:
        final tEvents = events
            .where((e) =>
                e.startTime.year == tomorrow.year &&
                e.startTime.month == tomorrow.month &&
                e.startTime.day == tomorrow.day)
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        final tTodos = pending
            .where((t) =>
                t.dueDate != null &&
                t.dueDate!.year == tomorrow.year &&
                t.dueDate!.month == tomorrow.month &&
                t.dueDate!.day == tomorrow.day)
            .toList();
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text: [
            '### Tomorrow\'s Agenda (${DateFormat('EEEE, MMM d').format(tomorrow)})',
            if (tEvents.isEmpty)
              '• **Calendar:** Completely open — ideal for deep focus blocks!'
            else
              ...tEvents.map(
                (e) =>
                    '• **${DateFormat('h:mm a').format(e.startTime)}** — ${e.title} (${e.source.label})',
              ),
            if (tTodos.isEmpty)
              '• **Scheduled To-Dos:** None specifically due tomorrow; pull 2–3 priorities into My Day.'
            else
              ...tTodos.map((t) => '• **Task [${t.priority.label}]:** ${t.title}'),
          ].join('\n'),
        );

      case AiActionType.suggestPriorities:
        final ranked = List<TodoItem>.from(pending)
          ..sort((a, b) {
            final imp = (b.isImportant ? 1 : 0) - (a.isImportant ? 1 : 0);
            if (imp != 0) return imp;
            return b.priority.index.compareTo(a.priority.index);
          });
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text: [
            '### Recommended Top Priorities Right Now',
            if (ranked.isEmpty)
              '• All caught up! Consider using the To-Do Wizard to plan your next milestone.'
            else
              ...ranked.take(4).toList().asMap().entries.map(
                    (e) =>
                        '${e.key + 1}. **${e.value.title}** — [${e.value.priority.label}${e.value.isImportant ? ' · Starred' : ''}]',
                  ),
            '\n**Tip:** Start a 25-minute Focus Timer on #1 before checking messages.',
          ].join('\n'),
        );

      case AiActionType.suggestHabitImprovements:
        final lowest = List<HabitItem>.from(habits)
          ..sort((a, b) => a.currentStreak(now).compareTo(b.currentStreak(now)));
        final focusHabit = topic.isNotEmpty
            ? topic
            : (lowest.isNotEmpty ? lowest.first.title : 'Morning Routine');
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text: [
            '### Habit Coaching: $focusHabit',
            '• **Anchor it:** Stack "$focusHabit" right after your Morning Briefing alarm so it triggers automatically.',
            '• **Shrink the floor:** On busy days, allow a 2-minute minimum version so your streak never breaks.',
            '• **Set a gentle reminder:** Enable a daily Habit Reminder outside Quiet Hours.',
          ].join('\n'),
        );

      case AiActionType.createTaskList:
        final listName = topic.isEmpty ? 'Action Checklist' : topic;
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text:
              '### Generated Task List: $listName\nTap **"Add Suggested Tasks"** below to add these directly into your AuraDay To-Do list.',
          suggestedTasks: [
            AiSuggestedTask(
              title: 'Research & prepare for $listName',
              priority: TaskPriority.high,
              subtasks: const ['List essentials', 'Set target date & budget'],
            ),
            AiSuggestedTask(
              title: 'Execute core checklist for $listName',
              priority: TaskPriority.medium,
              daysFromNow: 2,
              subtasks: const ['Complete main steps', 'Confirm bookings/bookings or reviews'],
            ),
            AiSuggestedTask(
              title: 'Final check for $listName',
              priority: TaskPriority.low,
              daysFromNow: 4,
            ),
          ],
        );

      case AiActionType.suggestRecurrence:
        final lower = topic.toLowerCase();
        RecurrenceConfig suggested;
        if (lower.contains('rent') || lower.contains('bill') || lower.contains('invoice')) {
          suggested = const RecurrenceConfig(
            frequency: RecurrenceFrequency.monthly,
            nthWeekdayOfMonth: 1,
            weekdayOfMonth: DateTime.monday,
          );
        } else if (lower.contains('standup') || lower.contains('commute') || lower.contains('work')) {
          suggested = const RecurrenceConfig(
            frequency: RecurrenceFrequency.weekdays,
            weekdays: [1, 2, 3, 4, 5],
          );
        } else if (lower.contains('gym') || lower.contains('workout') || lower.contains('run')) {
          suggested = const RecurrenceConfig(
            frequency: RecurrenceFrequency.weekly,
            weekdays: [DateTime.monday, DateTime.wednesday, DateTime.friday],
          );
        } else {
          suggested = const RecurrenceConfig(
            frequency: RecurrenceFrequency.custom,
            interval: 2,
            customUnit: RecurrenceUnit.weeks,
          );
        }
        return AiAssistantResponse(
          providerUsed: 'AuraDay Smart Recurrence Advisor',
          usedOfflineFallback: true,
          text:
              '### Suggested Recurrence for "${topic.isEmpty ? 'your task' : topic}"\n'
              '• Recommended cadence: **${suggested.humanSummary}**\n'
              '• Tap **"Add Suggested Tasks"** below to create it with this recurrence & automatic reminder.',
          suggestedTasks: [
            AiSuggestedTask(
              title: topic.isEmpty ? 'Recurring check-in' : topic,
              priority: TaskPriority.medium,
              recurrence: suggested,
            ),
          ],
        );
    }
  }
}
