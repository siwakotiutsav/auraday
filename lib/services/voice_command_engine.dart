import '../models/models.dart';
import 'natural_language_parser.dart';

enum WakeWordWorkflowStage {
  idle,
  standby,
  wakeWordDetected,
  listening,
  executing,
  confirmed,
}

extension WakeWordWorkflowStageX on WakeWordWorkflowStage {
  String get label => switch (this) {
        WakeWordWorkflowStage.idle => 'Ready',
        WakeWordWorkflowStage.standby => 'Wake Standby',
        WakeWordWorkflowStage.wakeWordDetected => 'Wake Word',
        WakeWordWorkflowStage.listening => 'Listening',
        WakeWordWorkflowStage.executing => 'Executing',
        WakeWordWorkflowStage.confirmed => 'Confirmed',
      };
}

class WakeWordMatch {
  final bool matched;
  final String matchedPhrase;
  final String remainingCommand;
  final bool wakeOnlyNoCommand;

  const WakeWordMatch({
    required this.matched,
    this.matchedPhrase = '',
    this.remainingCommand = '',
    this.wakeOnlyNoCommand = false,
  });
}

/// Detects configured wake phrases ("Hey Aura", "Aura", or custom user phrases)
/// at the start of an utterance and extracts the actionable command that follows.
class WakeWordDetector {
  static WakeWordMatch detect(
    String rawTranscript,
    List<String> wakePhrases,
  ) {
    final trimmed = rawTranscript.trim();
    if (trimmed.isEmpty) {
      return const WakeWordMatch(matched: false);
    }

    final normalizedPhrases = wakePhrases
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length)); // longest first ("Hey Aura" before "Aura")

    for (final phrase in normalizedPhrases) {
      final escaped = RegExp.escape(phrase).replaceAll(r'\ ', r'\s+');
      final regex = RegExp(
        '^$escaped(?:[,:;!?\\-\\s]+(.*))?\$',
        caseSensitive: false,
      );
      final match = regex.firstMatch(trimmed);
      if (match != null) {
        final rest = (match.group(1) ?? '').trim();
        return WakeWordMatch(
          matched: true,
          matchedPhrase: phrase,
          remainingCommand: rest,
          wakeOnlyNoCommand: rest.isEmpty,
        );
      }
    }

    return WakeWordMatch(matched: false, remainingCommand: trimmed);
  }
}

enum VoiceIntentType {
  createTask,
  completeTask,
  deleteTask,
  rescheduleTask,
  prioritizeTask,
  queryOverdueTasks,
  createCalendarEvent,
  moveCalendarEvent,
  deleteCalendarEvent,
  viewScheduleToday,
  viewScheduleTomorrow,
  createHabit,
  completeHabit,
  pauseHabit,
  resumeHabit,
  viewHabitProgress,
  createReminder,
  deleteReminder,
  aiPlanDay,
  aiPlanWeek,
  aiBreakProject,
  aiStudySchedule,
  aiSuggestPriorities,
  aiSummarizeTomorrow,
  aiMostImportantToday,
  aiMoveLowPriorityTasks,
  aiGenerateFocusBlocks,
  aiPrepareDeadline,
  aiOptimizeCalendar,
  startFocusSession,
  readWeather,
  readMorningBriefing,
  unknown,
}

class ParsedVoiceCommand {
  final VoiceIntentType intent;
  final String rawText;
  final String targetTitle;
  final DateTime? targetDate;
  final TaskPriority? priority;
  final RecurrenceConfig recurrence;

  const ParsedVoiceCommand({
    required this.intent,
    required this.rawText,
    this.targetTitle = '',
    this.targetDate,
    this.priority,
    this.recurrence = const RecurrenceConfig(),
  });
}

class VoiceCommandOutcome {
  final ParsedVoiceCommand command;
  final String confirmationSpeech;
  final bool succeeded;
  final String? triggeredWakePhrase;

  const VoiceCommandOutcome({
    required this.command,
    required this.confirmationSpeech,
    required this.succeeded,
    this.triggeredWakePhrase,
  });
}

/// Natural-language Intent Recognizer for Koshira spoken assistant commands.
class VoiceCommandParser {
  static ParsedVoiceCommand parse(
    String raw, {
    DateTime? now,
    List<String> wakePhrases = VoiceSystemSettings.defaultWakePhrases,
  }) {
    final base = now ?? DateTime.now();
    final wakeMatch = WakeWordDetector.detect(raw, wakePhrases);
    final effectiveRaw =
        wakeMatch.matched && !wakeMatch.wakeOnlyNoCommand
            ? wakeMatch.remainingCommand
            : raw;
    final trimmed = effectiveRaw.trim();
    final cleaned = trimmed.replaceAll(RegExp(r'[.?!]+$'), '').trim();
    final lower = cleaned.toLowerCase();

    if (lower.isEmpty) {
      return ParsedVoiceCommand(intent: VoiceIntentType.unknown, rawText: raw);
    }

    // --- 1. AI Productivity Orchestrator & Focus Mode Commands ---
    if (RegExp(r"\bwhat'?s?\s+most\s+important\b|\bmost\s+important\s+today\b")
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiMostImportantToday,
        rawText: raw,
        targetTitle: cleaned,
      );
    }
    if (RegExp(r'\bmove\s+low\s+priorit|\bdefer\s+low\s+priorit')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiMoveLowPriorityTasks,
        rawText: raw,
        targetTitle: cleaned,
      );
    }
    if (RegExp(r'\b(?:generate|create|schedule)\s+(?:deep\s+work\s+)?focus\s+blocks?\b|\btime\s*block')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiGenerateFocusBlocks,
        rawText: raw,
        targetTitle: cleaned,
      );
    }
    if (RegExp(r'\bprepare\s+for\s+(?:my\s+)?deadline\b|\bdeadline\s+prep\b')
        .hasMatch(lower)) {
      final topic = cleaned
          .replaceAll(
            RegExp(r'^prepare\s+for\s+(?:my\s+)?deadline(?:\s+(?:for|on))?\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiPrepareDeadline,
        rawText: raw,
        targetTitle: topic,
      );
    }
    if (RegExp(r'\boptimi[sz]e\s+(?:my\s+)?calendar\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiOptimizeCalendar,
        rawText: raw,
      );
    }
    if (RegExp(r'\bstart\s+(?:a\s+)?(?:deep\s+work|pomodoro|focus)\b')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.startFocusSession,
        rawText: raw,
        targetTitle: lower.contains('deep work') ? 'deep_work' : 'pomodoro',
      );
    }
    if (RegExp(r'\bplan\s+my\s+week\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiPlanWeek,
        rawText: raw,
        targetTitle: cleaned,
      );
    }
    if (RegExp(r'\bplan\s+my\s+day\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiPlanDay,
        rawText: raw,
        targetTitle: cleaned,
      );
    }
    if (RegExp(r'\bbreak\b.+\binto\s+tasks\b').hasMatch(lower)) {
      final project = cleaned
          .replaceAll(RegExp(r'^break\s+(?:my\s+|this\s+)?', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+into\s+tasks$', caseSensitive: false), '')
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiBreakProject,
        rawText: raw,
        targetTitle: project,
      );
    }
    if (RegExp(r'\b(?:generate|create)\s+(?:a\s+)?study\s+schedule\b')
        .hasMatch(lower)) {
      final topic = cleaned
          .replaceAll(
            RegExp(r'^(?:generate|create)\s+(?:a\s+)?study\s+schedule(?:\s+for)?\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiStudySchedule,
        rawText: raw,
        targetTitle: topic,
      );
    }
    if (RegExp(r'\bsuggest\s+priorities\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiSuggestPriorities,
        rawText: raw,
      );
    }
    if (RegExp(r"\bsummarize\s+tomorrow'?s?\s+agenda\b").hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.aiSummarizeTomorrow,
        rawText: raw,
      );
    }

    // --- 2. Weather & Briefing Queries ---
    if (RegExp(r'\b(?:morning\s+briefing|brief\s+me)\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.readMorningBriefing,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(?:weather|forecast|rain|umbrella)\b').hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.readWeather,
        rawText: raw,
      );
    }

    // --- 3. Queries (Overdue Tasks, Today/Tomorrow Schedule, Habit Progress) ---
    if (RegExp(r'\bhow\s+many\s+tasks\s+are\s+overdue\b|\boverdue\s+tasks?\b')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.queryOverdueTasks,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(meetings?|calendar|schedule)\b.*\btomorrow\b|\btomorrow\b.*\b(meetings?|calendar|schedule)\b')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.viewScheduleTomorrow,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(meetings?|calendar|schedule)\b.*\btoday\b|\bwhat\s+(?:is|are)\s+on\s+my\s+calendar\b')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.viewScheduleToday,
        rawText: raw,
      );
    }
    if (RegExp(r'\bhabit\s+(?:progress|streaks?)\b|\bhow\s+are\s+my\s+habits\b')
        .hasMatch(lower)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.viewHabitProgress,
        rawText: raw,
      );
    }

    // --- 4. Habit Actions ---
    if (RegExp(r'\b(?:create|add|start)\s+(?:a\s+)?habit\b').hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^(?:create|add|start)\s+(?:a\s+)?habit(?:\s+(?:for|to))?\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.createHabit,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\bpause\s+(?:my\s+)?habit\b').hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^pause\s+(?:my\s+)?habit\s*', caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.pauseHabit,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\bresume\s+(?:my\s+)?habit\b').hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^resume\s+(?:my\s+)?habit\s*', caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.resumeHabit,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\b(?:complete|check\s+in|log)\s+(?:my\s+)?habit\b')
        .hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^(?:complete|check\s+in|log)\s+(?:my\s+)?habit\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.completeHabit,
        rawText: raw,
        targetTitle: title,
      );
    }

    // --- 5. Reminder Actions ---
    if (RegExp(r'\bremind\s+me\s+to\b|\bcreate\s+(?:a\s+)?reminder\b')
        .hasMatch(lower)) {
      final stripped = cleaned
          .replaceAll(
            RegExp(r'^(?:remind\s+me\s+to|create\s+(?:a\s+)?reminder(?:\s+to)?)\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      final parsed = NaturalLanguageParser.parse(stripped, now: base);
      return ParsedVoiceCommand(
        intent: VoiceIntentType.createReminder,
        rawText: raw,
        targetTitle: parsed.title,
        targetDate: parsed.dueDate ?? base.add(const Duration(hours: 1)),
      );
    }
    if (RegExp(r'\bdelete\s+(?:the\s+)?reminder\b').hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^delete\s+(?:the\s+)?reminder(?:\s+for|\s+to)?\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.deleteReminder,
        rawText: raw,
        targetTitle: title,
      );
    }

    // --- 6. Calendar Event Move / Delete / Create ---
    if (RegExp(r'\bmove\s+(?:my\s+)?(.+?)\s+to\s+(.+)$').hasMatch(lower)) {
      final m = RegExp(r'move\s+(?:my\s+)?(.+?)\s+to\s+(.+)$',
              caseSensitive: false)
          .firstMatch(cleaned)!;
      final eventName = m.group(1)!.trim();
      final whenRaw = m.group(2)!.trim();
      final parsedWhen = NaturalLanguageParser.parse('x $whenRaw', now: base);
      return ParsedVoiceCommand(
        intent: VoiceIntentType.moveCalendarEvent,
        rawText: raw,
        targetTitle: eventName,
        targetDate: parsedWhen.dueDate ?? base.add(const Duration(days: 1)),
      );
    }
    if (RegExp(r'\b(?:delete|cancel)\s+(?:my\s+)?(?:event|meeting|appointment)\b')
        .hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^(?:delete|cancel)\s+(?:my\s+)?(?:event|meeting|appointment)\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.deleteCalendarEvent,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\b(?:schedule|create|add)\s+(?:an?\s+)?(?:event|meeting|appointment)\b')
        .hasMatch(lower)) {
      final body = cleaned
          .replaceAll(
            RegExp(r'^(?:schedule|create|add)\s+(?:an?\s+)?(?:event|meeting|appointment)(?:\s+(?:for|to|called))?\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      final parsed = NaturalLanguageParser.parse(body, now: base);
      return ParsedVoiceCommand(
        intent: VoiceIntentType.createCalendarEvent,
        rawText: raw,
        targetTitle: parsed.title,
        targetDate: parsed.dueDate ?? base.add(const Duration(hours: 2)),
      );
    }

    // --- 7. Task Actions (Complete, Delete, Prioritize, Reschedule, Create) ---
    if (RegExp(r'\bmark\s+(.+?)\s+(?:as\s+)?(?:complete|completed|done)\b|\bcomplete\s+task\b')
        .hasMatch(lower)) {
      var title = cleaned
          .replaceAll(RegExp(r'^mark\s+', caseSensitive: false), '')
          .replaceAll(
            RegExp(r'\s+(?:as\s+)?(?:complete|completed|done)$',
                caseSensitive: false),
            '',
          )
          .replaceAll(RegExp(r'^complete\s+task\s*', caseSensitive: false), '')
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.completeTask,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\bdelete\s+(?:the\s+)?task\b').hasMatch(lower)) {
      final title = cleaned
          .replaceAll(
            RegExp(r'^delete\s+(?:the\s+)?task\s*', caseSensitive: false),
            '',
          )
          .trim();
      return ParsedVoiceCommand(
        intent: VoiceIntentType.deleteTask,
        rawText: raw,
        targetTitle: title,
      );
    }
    if (RegExp(r'\b(?:make|set)\s+(.+?)\s+(urgent|high|medium|low)(?:\s+priority)?\b')
        .hasMatch(lower)) {
      final m = RegExp(
        r'(?:make|set)\s+(.+?)\s+(urgent|high|medium|low)(?:\s+priority)?',
        caseSensitive: false,
      ).firstMatch(cleaned)!;
      final p = switch (m.group(2)!.toLowerCase()) {
        'urgent' => TaskPriority.urgent,
        'high' => TaskPriority.high,
        'low' => TaskPriority.low,
        _ => TaskPriority.medium,
      };
      return ParsedVoiceCommand(
        intent: VoiceIntentType.prioritizeTask,
        rawText: raw,
        targetTitle: m.group(1)!.trim(),
        priority: p,
      );
    }
    if (RegExp(r'\breschedule\s+(.+?)\s+to\s+(.+)$').hasMatch(lower)) {
      final m = RegExp(r'reschedule\s+(.+?)\s+to\s+(.+)$', caseSensitive: false)
          .firstMatch(cleaned)!;
      final parsedWhen = NaturalLanguageParser.parse('x ${m.group(2)!}', now: base);
      return ParsedVoiceCommand(
        intent: VoiceIntentType.rescheduleTask,
        rawText: raw,
        targetTitle: m.group(1)!.trim(),
        targetDate: parsedWhen.dueDate ?? base.add(const Duration(days: 1)),
      );
    }

    // Default Create Task ("Create a task to ...", "Add a study session every weekday at 7 PM")
    if (RegExp(r'^(?:create|add|new)\s+(?:a\s+)?(?:task\s+(?:to\s+)?|to-?do\s+(?:to\s+)?)?')
        .hasMatch(lower)) {
      final body = cleaned
          .replaceAll(
            RegExp(
              r'^(?:create|add|new)\s+(?:(?:a|an)\s+)?(?:task\s+(?:to\s+)?|to-?do\s+(?:to\s+)?)?',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      final parsed = NaturalLanguageParser.parse(body, now: base);
      return ParsedVoiceCommand(
        intent: VoiceIntentType.createTask,
        rawText: raw,
        targetTitle: parsed.title,
        targetDate: parsed.dueDate,
        priority: parsed.priority,
        recurrence: parsed.recurrenceConfig,
      );
    }

    return ParsedVoiceCommand(
      intent: VoiceIntentType.unknown,
      rawText: raw,
      targetTitle: cleaned,
    );
  }
}
