import '../models/models.dart';
import 'natural_language_parser.dart';

enum ProductivityCommandIntent {
  // Tasks
  createTask,
  editTask,
  completeTask,
  deleteTask,
  rescheduleTask,
  prioritizeTask,
  queryOverdueTasks,
  queryNextTask,
  queryTasksToday,
  // Calendar
  createCalendarEvent,
  moveCalendarEvent,
  deleteCalendarEvent,
  suggestScheduling,
  queryCalendarToday,
  queryCalendarTomorrow,
  // Habits
  createHabit,
  completeHabit,
  pauseHabit,
  resumeHabit,
  queryHabitProgress,
  improveHabits,
  // Reminders
  createReminder,
  modifyReminder,
  completeReminder,
  deleteReminder,
  manageReminders,
  // Focus & Detox Hard Lock
  createFocusSession,
  stopFocusSession,
  suggestDeepWorkBlocks,
  protectFocusTime,
  startDetoxHardLock,
  // Research
  createResearchTask,
  planResearchMilestones,
  trackResearchProgress,
  // AI Planning
  reviewDay,
  planDay,
  planWeek,
  studySchedule,
  breakProject,
  suggestPriorities,
  summarizeTomorrow,
  unknown,
}

class ParsedProductivityCommand {
  final ProductivityCommandIntent intent;
  final String rawText;
  final String subject;
  final String? secondarySubject;
  final DateTime? targetDateTime;
  final TaskPriority priority;
  final RecurrenceConfig recurrence;
  final int? durationMinutes;

  const ParsedProductivityCommand({
    required this.intent,
    required this.rawText,
    this.subject = '',
    this.secondarySubject,
    this.targetDateTime,
    this.priority = TaskPriority.medium,
    this.recurrence = const RecurrenceConfig(),
    this.durationMinutes,
  });
}

class ProductivityCommandOutcome {
  final ParsedProductivityCommand command;
  final String summary;
  final bool succeeded;
  final String? actionCategory;

  const ProductivityCommandOutcome({
    required this.command,
    required this.summary,
    required this.succeeded,
    this.actionCategory,
  });
}

/// Deterministic natural-language command engine for **Koshira Productivity
/// Assistant**. Interprets productivity commands across Tasks, Calendar,
/// Habits, Reminders, Focus Sessions, and Planning — never a generic chatbot.
class ProductivityCommandParser {
  /// Strips leading wake phrases like `"Hey Koshira,"` or a user's custom wake
  /// phrase so hands-free commands parse identically to typed commands.
  static String stripWakePhrase(
    String raw, {
    String customWakePhrase = 'Hey Koshira',
  }) {
    var out = raw.trim();
    final custom = customWakePhrase.trim();
    if (custom.isNotEmpty) {
      final escaped = RegExp.escape(custom);
      out = out
          .replaceFirst(
            RegExp('^$escaped[,:\\s-]*', caseSensitive: false),
            '',
          )
          .trim();
    }
    out = out
        .replaceFirst(
          RegExp(
            r'^(hey\s+)?(koshira|coshira|kashira|koshiro)[,:\s-]*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    return out;
  }

  static ParsedProductivityCommand parse(
    String raw, {
    DateTime? now,
    String customWakePhrase = 'Hey Koshira',
  }) {
    final base = now ?? DateTime.now();
    final stripped = stripWakePhrase(raw, customWakePhrase: customWakePhrase);
    final cleaned = stripped.replaceAll(RegExp(r'[.?!]+$'), '').trim();
    final lower = cleaned.toLowerCase();

    if (lower.isEmpty) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.unknown,
        rawText: raw,
      );
    }

    // 1. Planning & Orchestration
    if (RegExp(r'\bplan\s+(my\s+)?week\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.planWeek,
        rawText: raw,
        subject: cleaned,
      );
    }
    if (RegExp(
      r'\breview\s+(my\s+)?day\b|\bdaily\s+review\b|\b(read\s+)?(my\s+)?morning\s+briefing\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.reviewDay,
        rawText: raw,
        subject: cleaned,
      );
    }
    if (RegExp(r'\bplan\s+(my\s+)?day\b|\bplan\s+today\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.planDay,
        rawText: raw,
        subject: cleaned,
      );
    }
    if (RegExp(r'\bstudy\s+schedule\b|\bstudy\s+plan\b').hasMatch(lower)) {
      final subj = _stripPrefix(
        cleaned,
        RegExp(
          r'^(generate|create|make|build)\s+(a\s+)?study\s+(schedule|plan)\s*(for\s+)?',
          caseSensitive: false,
        ),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.studySchedule,
        rawText: raw,
        subject: subj.isEmpty ? 'upcoming exam' : subj,
      );
    }
    if (RegExp(r'\bbreak\b.*\binto\s+tasks\b').hasMatch(lower)) {
      final subj = cleaned
          .replaceFirst(RegExp(r'^break\s+(this\s+|my\s+)?', caseSensitive: false), '')
          .replaceFirst(RegExp(r'\s*into\s+tasks$', caseSensitive: false), '')
          .trim();
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.breakProject,
        rawText: raw,
        subject: subj.isEmpty ? 'Project' : subj,
      );
    }
    if (RegExp(
      r'\bsuggest\s+priorit|\bmost\s+important\s+today\b|\btop\s+priorit|\bwhat.?s\s+my\s+(top\s+)?priority\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.suggestPriorities,
        rawText: raw,
      );
    }
    if (RegExp(
      r'\bsuggest\s+scheduling\b|\boptimi[sz]e\s+(my\s+)?calendar\b|\bfind\s+(an?\s+)?open\s+slot\b|\bbest\s+time\s+to\s+schedule\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.suggestScheduling,
        rawText: raw,
        subject: cleaned,
      );
    }
    if (RegExp(r'\bsummarize\s+tomorrow|\btomorrow.?s\s+agenda\b')
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.summarizeTomorrow,
        rawText: raw,
      );
    }

    // 1b. Research Mode Actions (Tasks, Milestones, Progress)
    if (RegExp(
      r'\b(plan|create|generate|build)\s+(research\s+)?milestones?\b|\bbreak\s+(my\s+)?research\s+into\s+milestones?\b',
    ).hasMatch(lower)) {
      final subj = _stripPrefix(
        cleaned,
        RegExp(
          r'^(plan|create|generate|build)\s+(research\s+)?milestones?\s*(for\s+)?(my\s+)?',
          caseSensitive: false,
        ),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.planResearchMilestones,
        rawText: raw,
        subject: subj,
      );
    }
    if (RegExp(
      r'\b(track|show|check|review|status)\b.*\bresearch\b|\bresearch\s+(progress|status|streak|summary)\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.trackResearchProgress,
        rawText: raw,
      );
    }
    if (RegExp(
      r'^(create|add|new)\s+(a\s+)?research\s+(task|todo|item)\b',
    ).hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(
          r'^(create|add|new)\s+(a\s+)?research\s+(task|todo|item)\s*(to\s+|for\s+|:?\s*)?',
          caseSensitive: false,
        ),
      );
      final nlp = NaturalLanguageParser.parse(body, now: base);
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createResearchTask,
        rawText: raw,
        subject: nlp.title.isEmpty ? body : nlp.title,
        targetDateTime: nlp.dueDate,
        priority: nlp.priority,
      );
    }

    // 2. Focus Sessions, Research Mode & Detox / Hard Lock
    if (RegExp(
      r'\b(turn\s+on|enable|start|activate)\s+(my\s+)?(detox(\s+mode)?|hard\s+lock(\s+mode)?)\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.startDetoxHardLock,
        rawText: raw,
        durationMinutes: _extractMinutes(lower) ?? 45,
      );
    }
    if (RegExp(r'\bprotect\s+focus\b|\bblock\s+focus\s+time\b|\bsuppress\s+notifications\b')
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.protectFocusTime,
        rawText: raw,
        durationMinutes: _extractMinutes(lower) ?? 50,
      );
    }
    if (RegExp(r'\b(deep\s+work|focus\s+blocks?)\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.suggestDeepWorkBlocks,
        rawText: raw,
        durationMinutes: _extractMinutes(lower) ?? 50,
      );
    }
    if (RegExp(
      r'\b(stop|end|cancel|finish)\s+(my\s+)?(focus|pomodoro|research)\s*(mode|session|timer|block)?\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.stopFocusSession,
        rawText: raw,
      );
    }
    if (RegExp(
      r'\b(start|create|schedule|generate|enable|turn\s+on)\s+(a\s+)?(focus|pomodoro|research)\s*(mode|session|timer|block)?\b',
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createFocusSession,
        rawText: raw,
        durationMinutes: _extractMinutes(lower) ?? 25,
      );
    }

    // 3. Queries: Today's Tasks, Next Task, Overdue tasks & Calendar
    if (RegExp(
      r"\b(what\s+are|show|list|read)\s+(my\s+)?(tasks|todos|to-dos)(\s+today|\s+for\s+today)?\b",
    ).hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryTasksToday,
        rawText: raw,
      );
    }
    if (RegExp(r"\bwhat('s|\s+is)\s+(my\s+)?next\s+(task|todo|to-do)\b|\bnext\s+task\b")
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryNextTask,
        rawText: raw,
      );
    }
    if (RegExp(r'\boverdue\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryOverdueTasks,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(what|show|review|list)\b.*\b(meetings?|calendar|schedule|events?)\b.*\btomorrow\b')
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryCalendarTomorrow,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(what|show|review|list)\b.*\b(meetings?|calendar|schedule|events?|upcoming)\b')
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryCalendarToday,
        rawText: raw,
      );
    }

    // 4. Reminders: Create / Modify / Delete / Manage
    if (RegExp(r'^(remind\s+me\s+(to\s+)?|create\s+(a\s+)?reminder\s+(to\s+|for\s+)?)')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(
          r'^(remind\s+me\s+(to\s+)?|create\s+(a\s+)?reminder\s+(to\s+|for\s+)?)',
          caseSensitive: false,
        ),
      );
      final nlp = NaturalLanguageParser.parse(body, now: base);
      final rawTitle = nlp.title.trim();
      final isGenericWhen = rawTitle.isEmpty ||
          RegExp(r'^(today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)$',
                  caseSensitive: false)
              .hasMatch(rawTitle);
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createReminder,
        rawText: raw,
        subject: isGenericWhen ? 'Scheduled Reminder' : rawTitle,
        targetDateTime: nlp.dueDate ?? _parseRelativeDayOrTime(body, base),
        recurrence: nlp.recurrenceConfig,
      );
    }
    if (RegExp(r'^(modify|edit|snooze|reschedule|update)\s+(my\s+)?reminder\b')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(
          r'^(modify|edit|snooze|reschedule|update)\s+(my\s+)?reminder\s*(for\s+|to\s+)?',
          caseSensitive: false,
        ),
      );
      final nlp = NaturalLanguageParser.parse(body, now: base);
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.modifyReminder,
        rawText: raw,
        subject: nlp.title.isEmpty ? body : nlp.title,
        targetDateTime: nlp.dueDate ?? base.add(const Duration(hours: 1)),
      );
    }
    if (RegExp(r'^(complete|mark\s+.*\s+complete|finish|done)\s+(my\s+)?reminder\b')
            .hasMatch(lower) ||
        RegExp(r'^mark\s+reminder\b').hasMatch(lower)) {
      final body = cleaned
          .replaceFirst(
            RegExp(r'^(complete|mark|finish)\s+(my\s+)?reminder\s*(for\s+|to\s+)?',
                caseSensitive: false),
            '',
          )
          .replaceFirst(
            RegExp(r'\s+(as\s+)?(complete|completed|done)$',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.completeReminder,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'^(delete|remove|cancel)\s+(my\s+)?reminder\b')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(delete|remove|cancel)\s+(my\s+)?reminder\s*(for\s+|to\s+)?',
            caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.deleteReminder,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'\b(manage|show|list)\s+(my\s+)?reminders\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.manageReminders,
        rawText: raw,
      );
    }

    // 5. Habits: Create / Complete / Pause / Resume / Progress / Improve
    if (RegExp(r'\b(improve|suggest)\b.*\bhabit|\bhabit\s+improvements?\b')
        .hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.improveHabits,
        rawText: raw,
      );
    }
    if (RegExp(r'\b(create|add|new|start)\s+(a\s+)?habit\b').hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(create|add|new|start)\s+(a\s+)?habit\s+(for\s+|to\s+)?',
            caseSensitive: false),
      );
      final cleanedTitle = body
          .replaceAll(RegExp(r'\b(daily|every\s+day)\b', caseSensitive: false), '')
          .trim();
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createHabit,
        rawText: raw,
        subject: cleanedTitle.isEmpty ? body : cleanedTitle,
      );
    }
    if (RegExp(r'\bpause\s+(my\s+)?habit\b').hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^pause\s+(my\s+)?habit\s*', caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.pauseHabit,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'\bresume\s+(my\s+)?habit\b').hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^resume\s+(my\s+)?habit\s*', caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.resumeHabit,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'\b(complete|track|check\s+off|log)\s+(my\s+)?habit\b')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(complete|track|check\s+off|log)\s+(my\s+)?habit\s*',
            caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.completeHabit,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'\bhabit\s+(progress|streak|status)\b').hasMatch(lower)) {
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.queryHabitProgress,
        rawText: raw,
      );
    }

    // 6. Calendar Events: Move / Update / Delete / Create
    if (RegExp(
      r'^(move|reschedule|update|edit)\s+(my\s+)?.*(appointment|meeting|event|call|dentist|session)\b',
    ).hasMatch(lower)) {
      final match = RegExp(
        r'^(?:move|reschedule|update|edit)\s+(?:my\s+)?(.+?)\s+to\s+(.+)$',
        caseSensitive: false,
      ).firstMatch(cleaned);
      if (match != null) {
        final subj = match.group(1)!.trim();
        final whenStr = match.group(2)!.trim();
        return ParsedProductivityCommand(
          intent: ProductivityCommandIntent.moveCalendarEvent,
          rawText: raw,
          subject: subj,
          targetDateTime: _parseRelativeDayOrTime(whenStr, base),
        );
      }
    }
    if (RegExp(r'^(delete|cancel|remove)\s+(my\s+)?(event|meeting|appointment)\b')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(delete|cancel|remove)\s+(my\s+)?(event|meeting|appointment)\s*',
            caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.deleteCalendarEvent,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'^(create|schedule|add|book)\s+(a\s+)?(calendar\s+)?(event|meeting|appointment)\b')
        .hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(
          r'^(create|schedule|add|book)\s+(a\s+)?(calendar\s+)?(event|meeting|appointment)\s*(for\s+|called\s+|titled\s+|with\s+)?',
          caseSensitive: false,
        ),
      );
      final nlp = NaturalLanguageParser.parse(body, now: base);
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createCalendarEvent,
        rawText: raw,
        subject: nlp.title.isEmpty ? body : nlp.title,
        targetDateTime: nlp.dueDate ?? base.add(const Duration(hours: 2)),
      );
    }

    // 7. Tasks: Complete / Delete / Edit / Prioritize / Reschedule / Create
    if (RegExp(r'^(mark|complete|finish|check\s+off)\b').hasMatch(lower)) {
      final body = cleaned
          .replaceFirst(
            RegExp(r'^(mark|complete|finish|check\s+off)\s+(?:the\s+|my\s+)?(?:task\s+)?',
                caseSensitive: false),
            '',
          )
          .replaceFirst(
            RegExp(r'\s*(as\s+)?(complete|completed|done)$',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.completeTask,
        rawText: raw,
        subject: body.isEmpty ? 'this task' : body,
      );
    }
    if (RegExp(r'^(delete|remove)\s+(task\s+|my\s+)?').hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(delete|remove)\s+(task\s+|my\s+)?', caseSensitive: false),
      );
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.deleteTask,
        rawText: raw,
        subject: body,
      );
    }
    if (RegExp(r'^(edit|rename)\s+(task\s+|my\s+)?').hasMatch(lower)) {
      final match = RegExp(
        r'^(?:edit|rename)\s+(?:task\s+|my\s+)?(.+?)\s+to\s+(.+)$',
        caseSensitive: false,
      ).firstMatch(cleaned);
      if (match != null) {
        return ParsedProductivityCommand(
          intent: ProductivityCommandIntent.editTask,
          rawText: raw,
          subject: match.group(1)!.trim(),
          secondarySubject: match.group(2)!.trim(),
        );
      }
    }
    if (RegExp(r'^(prioritize|set\s+priority|make\s+.*\b(urgent|high|low))\b')
        .hasMatch(lower)) {
      final prio = lower.contains('urgent')
          ? TaskPriority.urgent
          : lower.contains('low')
              ? TaskPriority.low
              : TaskPriority.high;
      final body = cleaned
          .replaceFirst(
            RegExp(r'^(prioritize|set\s+priority\s+(of\s+)?|make\s+)',
                caseSensitive: false),
            '',
          )
          .replaceAll(
            RegExp(r'\b(as\s+|to\s+)?(urgent|high|medium|low)(\s+priority)?\b',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.prioritizeTask,
        rawText: raw,
        subject: body,
        priority: prio,
      );
    }
    if (RegExp(r'^(reschedule|move)\s+(task\s+|my\s+)?').hasMatch(lower)) {
      final match = RegExp(
        r'^(?:reschedule|move)\s+(?:task\s+|my\s+)?(.+?)\s+to\s+(.+)$',
        caseSensitive: false,
      ).firstMatch(cleaned);
      if (match != null) {
        return ParsedProductivityCommand(
          intent: ProductivityCommandIntent.rescheduleTask,
          rawText: raw,
          subject: match.group(1)!.trim(),
          targetDateTime: _parseRelativeDayOrTime(match.group(2)!.trim(), base),
        );
      }
    }
    if (RegExp(r'^(create|add|new)\s+(a\s+)?(task|todo|to-do)\b')
            .hasMatch(lower) ||
        RegExp(r'^(add|create)\s+').hasMatch(lower)) {
      final body = _stripPrefix(
        cleaned,
        RegExp(r'^(create|add|new)\s+(a\s+)?((task|todo|to-do)(\s+(to|for))?)?\s*',
            caseSensitive: false),
      );
      final nlp = NaturalLanguageParser.parse(body, now: base);
      return ParsedProductivityCommand(
        intent: ProductivityCommandIntent.createTask,
        rawText: raw,
        subject: nlp.title.isEmpty ? (body.isEmpty ? 'New Task' : body) : nlp.title,
        targetDateTime: nlp.dueDate,
        priority: nlp.priority,
        recurrence: nlp.recurrenceConfig,
      );
    }

    return ParsedProductivityCommand(
      intent: ProductivityCommandIntent.unknown,
      rawText: raw,
      subject: cleaned,
    );
  }

  static String _stripPrefix(String input, RegExp pattern) =>
      input.replaceFirst(pattern, '').trim();

  static int? _extractMinutes(String lower) {
    final hrMatch = RegExp(r'\b(\d+(?:\.\d+)?)\s*(hour|hours|hr|hrs)\b')
        .firstMatch(lower);
    if (hrMatch != null) {
      final hrs = double.tryParse(hrMatch.group(1)!);
      if (hrs != null && hrs > 0) return (hrs * 60).round();
    }
    final m = RegExp(r'\b(\d{1,3})\s*(min|mins|minute|minutes|m)\b')
        .firstMatch(lower);
    if (m != null) return int.tryParse(m.group(1)!);
    return null;
  }

  static DateTime _parseRelativeDayOrTime(String whenStr, DateTime base) {
    final nlp = NaturalLanguageParser.parse('x $whenStr', now: base);
    if (nlp.dueDate != null) return nlp.dueDate!;

    final lower = whenStr.toLowerCase();
    const dayMap = {
      'monday': DateTime.monday,
      'tuesday': DateTime.tuesday,
      'wednesday': DateTime.wednesday,
      'thursday': DateTime.thursday,
      'friday': DateTime.friday,
      'saturday': DateTime.saturday,
      'sunday': DateTime.sunday,
    };
    for (final entry in dayMap.entries) {
      if (lower.contains(entry.key)) {
        var delta = (entry.value - base.weekday) % 7;
        if (delta <= 0) delta += 7;
        final d = base.add(Duration(days: delta));
        return DateTime(d.year, d.month, d.day, 10, 0);
      }
    }
    return DateTime(base.year, base.month, base.day + 1, 10, 0);
  }
}
