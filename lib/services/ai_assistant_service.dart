import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../models/models.dart';

enum AiActionType {
  planMyWeek,
  whatsMostImportantToday,
  moveLowPriorityTasks,
  generateFocusBlocks,
  prepareForDeadline,
  optimizeCalendar,
  generateStudySchedule,
  breakProjectIntoTasks,
  summarizeTomorrowsAgenda,
  suggestPriorities,
  suggestHabitImprovements,
  createTaskList,
  suggestRecurrence,
}

extension AiActionTypeX on AiActionType {
  String get title => switch (this) {
        AiActionType.planMyWeek => 'Plan My Week',
        AiActionType.whatsMostImportantToday => "What's Most Important Today?",
        AiActionType.moveLowPriorityTasks => 'Move Low Priority Tasks',
        AiActionType.generateFocusBlocks => 'Generate Focus Blocks',
        AiActionType.prepareForDeadline => 'Prepare for My Deadline',
        AiActionType.optimizeCalendar => 'Optimize Calendar',
        AiActionType.generateStudySchedule => 'Create Study Schedule',
        AiActionType.breakProjectIntoTasks => 'Break Project Into Tasks',
        AiActionType.summarizeTomorrowsAgenda => "Summarize Tomorrow's Agenda",
        AiActionType.suggestPriorities => 'Suggest Priorities',
        AiActionType.suggestHabitImprovements => 'Habit Tracking Coach',
        AiActionType.createTaskList => 'Create Task List',
        AiActionType.suggestRecurrence => 'AI Recurrence Suggestion',
      };

  String get promptHint => switch (this) {
        AiActionType.planMyWeek => 'e.g. "Plan my week around two deep work mornings"',
        AiActionType.whatsMostImportantToday => 'Optional: specify a deadline or energy level...',
        AiActionType.moveLowPriorityTasks => 'Optional: specify target day (defaults to +2 days)...',
        AiActionType.generateFocusBlocks => 'e.g. "Generate 50m deep work blocks today"',
        AiActionType.prepareForDeadline => 'e.g. "Prepare for my physics report due Friday"',
        AiActionType.optimizeCalendar => 'Optional: preferred deep work hours (e.g. mornings)...',
        AiActionType.generateStudySchedule => 'Subject, exam date & hours/day...',
        AiActionType.breakProjectIntoTasks => 'Describe your project or deliverable...',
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

class AiSuggestedTimeBlock {
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final bool isDeepWork;
  final String? linkedTaskId;

  const AiSuggestedTimeBlock({
    required this.title,
    required this.startTime,
    required this.endTime,
    this.isDeepWork = true,
    this.linkedTaskId,
  });

  int get durationMinutes => endTime.difference(startTime).inMinutes;
}

class AiTaskReschedule {
  final String taskId;
  final String taskTitle;
  final DateTime newDueDate;
  final bool removeFromMyDay;
  final String reason;

  const AiTaskReschedule({
    required this.taskId,
    required this.taskTitle,
    required this.newDueDate,
    this.removeFromMyDay = true,
    this.reason = 'Defer low-priority item to protect focus time',
  });
}

class AiFocusRecommendation {
  final FocusModeType mode;
  final int minutes;
  final String? taskId;
  final String taskTitle;
  final String reason;

  const AiFocusRecommendation({
    required this.mode,
    required this.minutes,
    this.taskId,
    required this.taskTitle,
    required this.reason,
  });
}

class AiAssistantResponse {
  final String text;
  final AiActionType actionType;
  final List<AiSuggestedTask> suggestedTasks;
  final List<AiSuggestedTimeBlock> suggestedTimeBlocks;
  final List<AiTaskReschedule> taskReschedules;
  final AiFocusRecommendation? recommendedFocus;
  final String providerUsed;
  final int estimatedTokens;
  final bool usedOfflineFallback;

  const AiAssistantResponse({
    required this.text,
    this.actionType = AiActionType.planMyWeek,
    this.suggestedTasks = const [],
    this.suggestedTimeBlocks = const [],
    this.taskReschedules = const [],
    this.recommendedFocus,
    required this.providerUsed,
    this.estimatedTokens = 0,
    this.usedOfflineFallback = false,
  });

  bool get hasExecutableActions =>
      suggestedTasks.isNotEmpty ||
      suggestedTimeBlocks.isNotEmpty ||
      taskReschedules.isNotEmpty ||
      recommendedFocus != null;
}

/// Abstract provider contract for Koshira's scoped productivity AI planner.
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

class AiAssistantService {
  /// Classifies a natural-language productivity command into the best
  /// orchestrator capability (returns null if the prompt is off-topic general chat).
  static AiActionType? classifyProductivityRequest(String rawInput) {
    final lower = rawInput.trim().toLowerCase();
    if (lower.isEmpty) return AiActionType.whatsMostImportantToday;

    if (RegExp(r'\bmove\b.*\blow\s+priorit|\bdefer\s+low\s+priorit|\bpush\s+low\s+priorit')
        .hasMatch(lower)) {
      return AiActionType.moveLowPriorityTasks;
    }
    if (RegExp(r"\bmost\s+important\b|\btop\s+priorit|\bfocus\s+on\s+today\b|\bwhat\s+should\s+i\s+do\s+(?:first|today|now)\b")
        .hasMatch(lower)) {
      return AiActionType.whatsMostImportantToday;
    }
    if (RegExp(r'\bfocus\s+blocks?\b|\btime\s*block|\bdeep\s+work\s+blocks?\b|\bblock\s+time\b')
        .hasMatch(lower)) {
      return AiActionType.generateFocusBlocks;
    }
    if (RegExp(r'\bdeadline\b|\bdue\s+soon\b|\bprepare\s+for\b.*\b(exam|paper|report|launch|presentation|deadline)\b')
        .hasMatch(lower)) {
      return AiActionType.prepareForDeadline;
    }
    if (RegExp(r'\boptimi[sz]e\b.*\bcalendar\b|\bclean\s+up\b.*\bschedule\b|\bfree\s+slots?\b')
        .hasMatch(lower)) {
      return AiActionType.optimizeCalendar;
    }
    if (RegExp(r'\bplan\s+my\s+week\b|\bweekly\s+plan\b|\bplan\s+this\s+week\b')
        .hasMatch(lower)) {
      return AiActionType.planMyWeek;
    }
    if (RegExp(r'\bstudy\s+schedule\b|\bstudy\s+plan\b|\bexam\s+prep\b')
        .hasMatch(lower)) {
      return AiActionType.generateStudySchedule;
    }
    if (RegExp(r'\bbreak\b.*\binto\s+tasks\b|\bproject\s+breakdown\b|\bsubtasks?\b')
        .hasMatch(lower)) {
      return AiActionType.breakProjectIntoTasks;
    }
    if (RegExp(r"\btomorrow'?s?\s+agenda\b|\bsummarize\s+tomorrow\b")
        .hasMatch(lower)) {
      return AiActionType.summarizeTomorrowsAgenda;
    }
    if (RegExp(r'\bhabit\b|\bstreak\b').hasMatch(lower)) {
      return AiActionType.suggestHabitImprovements;
    }
    if (RegExp(r'\brecurring\b|\brecurrence\b|\bevery\s+(?:day|week|month)\b')
        .hasMatch(lower)) {
      return AiActionType.suggestRecurrence;
    }
    if (RegExp(r'\bpriorit|\bschedule\b|\btask\b|\btodo\b|\bto-do\b|\bcalendar\b|\bfocus\b|\bmeeting\b|\bplan\b|\bwork\b|\bremind|\bresearch\b|\bmilestone')
        .hasMatch(lower)) {
      return AiActionType.suggestPriorities;
    }
    return null;
  }

  /// Recommends the ideal AI-assisted Focus Session (Deep Work vs Pomodoro)
  /// based on open tasks, deadlines, and today's calendar load.
  static AiFocusRecommendation recommendFocusSession({
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    DateTime? now,
  }) {
    final base = now ?? DateTime.now();
    final open = todos.where((t) => !t.isCompleted).toList()
      ..sort((a, b) => _urgencyScore(b, base).compareTo(_urgencyScore(a, base)));

    if (open.isEmpty) {
      return const AiFocusRecommendation(
        mode: FocusModeType.pomodoro,
        minutes: 25,
        taskTitle: 'Focused Planning Sprint',
        reason:
            'Your task list is clear — run a 25m Pomodoro sprint to plan your next milestone.',
      );
    }

    final top = open.first;
    final needsDeepWork = top.priority == TaskPriority.urgent ||
        top.priority == TaskPriority.high ||
        top.subTasks.length >= 2 ||
        top.estimatedMinutes >= 45;

    final mode = needsDeepWork ? FocusModeType.deepWork : FocusModeType.pomodoro;
    final mins = needsDeepWork ? 50 : 25;
    final dueText = top.dueDate != null
        ? ' (due ${DateFormat('EEE, MMM d').format(top.dueDate!)})'
        : '';

    return AiFocusRecommendation(
      mode: mode,
      minutes: mins,
      taskId: top.id,
      taskTitle: top.title,
      reason: needsDeepWork
          ? 'High-impact priority$dueText — 50m Deep Work block with notification suppression recommended.'
          : 'Quick win$dueText — 25m Pomodoro sprint will knock this out cleanly.',
    );
  }

  static int _urgencyScore(TodoItem t, DateTime now) {
    int score = (t.priority.index + 1) * 25;
    if (t.isImportant) score += 20;
    if (t.inMyDay) score += 10;
    if (t.dueDate != null) {
      final hoursLeft = t.dueDate!.difference(now).inHours;
      if (hoursLeft <= 0) {
        score += 50; // overdue
      } else if (hoursLeft <= 24) {
        score += 35;
      } else if (hoursLeft <= 72) {
        score += 20;
      }
    }
    return score;
  }

  /// Finds open 50-minute focus slots on [day] avoiding existing calendar events.
  static List<AiSuggestedTimeBlock> _findOpenFocusBlocks({
    required DateTime day,
    required List<CalendarEvent> events,
    required List<TodoItem> rankedTasks,
    int maxBlocks = 2,
  }) {
    final dayEvents = events
        .where((e) =>
            e.startTime.year == day.year &&
            e.startTime.month == day.month &&
            e.startTime.day == day.day)
        .toList();

    final candidateHours = [9, 11, 14, 16];
    final blocks = <AiSuggestedTimeBlock>[];

    for (final hour in candidateHours) {
      if (blocks.length >= maxBlocks) break;
      final start = DateTime(day.year, day.month, day.day, hour, 0);
      final end = start.add(const Duration(minutes: 50));
      final overlaps = dayEvents.any(
        (e) => start.isBefore(e.endTime) && end.isAfter(e.startTime),
      );
      if (!overlaps) {
        final task = blocks.length < rankedTasks.length
            ? rankedTasks[blocks.length]
            : null;
        blocks.add(
          AiSuggestedTimeBlock(
            title: task != null
                ? 'Deep Work: ${task.title}'
                : 'Deep Work Focus Block #${blocks.length + 1}',
            startTime: start,
            endTime: end,
            isDeepWork: true,
            linkedTaskId: task?.id,
          ),
        );
      }
    }
    return blocks;
  }

  static AiProviderClient clientFor(AiProviderType type) =>
      GeminiProviderClient();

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

    // Enforce Local Only privacy mode: never send data to cloud Gemini.
    if (privacyMode == ExecutionPrivacyMode.localOnly) {
      return AiAssistantResponse(
        text: localPlan.text,
        actionType: action,
        suggestedTasks: localPlan.suggestedTasks,
        suggestedTimeBlocks: localPlan.suggestedTimeBlocks,
        taskReschedules: localPlan.taskReschedules,
        recommendedFocus: localPlan.recommendedFocus,
        providerUsed: 'Local Only Mode (Productivity Engine)',
        estimatedTokens: 0,
        usedOfflineFallback: true,
      );
    }

    // Strictly BYOK: never read any hardcoded developer API key.
    final apiKey = settings.geminiApiKey.trim();
    if (apiKey.isEmpty) {
      return localPlan;
    }

    final contextSummary = _buildContextPrompt(
      todos: todos,
      events: events,
      habits: habits,
    );
    const systemPrompt =
        'You are the Koshira Productivity Assistant. '
        'Focus strictly on concrete productivity actions: tasks, calendar, reminders, '
        'Research Mode focus sessions, and Detox Mode. '
        'Do not engage in general chat. Give concise, structured, action-ready bullet points.';
    final fullPrompt =
        'Productivity Action: ${action.title}\nUser request: ${userInput.trim().isEmpty ? '(use current schedule)' : userInput.trim()}\n\n$contextSummary';

    try {
      final client = clientFor(settings.provider);
      final result = await client.complete(
        systemPrompt: systemPrompt,
        userPrompt: fullPrompt,
        model: settings.model,
        apiKey: apiKey,
        baseUrl: '',
      );
      if (result.text.isEmpty) return localPlan;
      return AiAssistantResponse(
        text: result.text,
        actionType: action,
        suggestedTasks: localPlan.suggestedTasks,
        suggestedTimeBlocks: localPlan.suggestedTimeBlocks,
        taskReschedules: localPlan.taskReschedules,
        recommendedFocus: localPlan.recommendedFocus,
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
    final ranked = List<TodoItem>.from(pending)
      ..sort((a, b) => _urgencyScore(b, now).compareTo(_urgencyScore(a, now)));
    final focusRec = recommendFocusSession(todos: todos, events: events, now: now);

    switch (action) {
      case AiActionType.whatsMostImportantToday:
        final topThree = ranked.take(3).toList();
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          recommendedFocus: focusRec,
          text: [
            "### What's Most Important Today (${DateFormat('EEEE, MMM d').format(now)})",
            if (topThree.isEmpty)
              '• Your schedule is completely clear — add a key goal or run a 25m planning sprint.'
            else
              ...topThree.asMap().entries.map((e) {
                final t = e.value;
                final due = t.dueDate != null
                    ? ' · Due ${DateFormat('EEE h:mm a').format(t.dueDate!)}'
                    : '';
                return '${e.key + 1}. **${t.title}** [${t.priority.label}$due]';
              }),
            '\n• **Recommended Focus Session:** ${focusRec.mode.label} (${focusRec.minutes}m) on **${focusRec.taskTitle}**.',
          ].join('\n'),
        );

      case AiActionType.moveLowPriorityTasks:
        final lowTasks = pending
            .where(
              (t) =>
                  t.priority == TaskPriority.low &&
                  (t.inMyDay ||
                      (t.dueDate != null &&
                          t.dueDate!.isBefore(
                            DateTime(now.year, now.month, now.day + 1),
                          ))),
            )
            .toList();
        final targetDate = DateTime(now.year, now.month, now.day + 2, 10, 0);
        final reschedules = lowTasks
            .map(
              (t) => AiTaskReschedule(
                taskId: t.id,
                taskTitle: t.title,
                newDueDate: targetDate,
                removeFromMyDay: true,
              ),
            )
            .toList();
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          taskReschedules: reschedules,
          text: lowTasks.isEmpty
              ? '### Day Already Streamlined\n• No low-priority tasks are cluttering your My Day view right now.'
              : [
                  '### Move Low-Priority Tasks (${lowTasks.length} found)',
                  ...lowTasks.map(
                    (t) =>
                        '• Defer **${t.title}** → **${DateFormat('EEEE, MMM d').format(targetDate)}**',
                  ),
                  '\nTap **Reschedule Low-Priority Tasks** below to protect today\'s deep work time.',
                ].join('\n'),
        );

      case AiActionType.generateFocusBlocks:
        final todayBlocks = _findOpenFocusBlocks(
          day: now,
          events: events,
          rankedTasks: ranked,
          maxBlocks: 2,
        );
        final blocks = todayBlocks.isNotEmpty
            ? todayBlocks
            : _findOpenFocusBlocks(
                day: tomorrow,
                events: events,
                rankedTasks: ranked,
                maxBlocks: 2,
              );
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          suggestedTimeBlocks: blocks,
          recommendedFocus: focusRec,
          text: [
            '### AI-Generated Deep Work Focus Blocks',
            if (blocks.isEmpty)
              '• Your calendar is tightly booked — consider rescheduling one low-priority meeting to free a 50m block.'
            else
              ...blocks.map(
                (b) =>
                    '• **${DateFormat('EEE, MMM d · h:mm a').format(b.startTime)} – ${DateFormat('h:mm a').format(b.endTime)}** — ${b.title} (${b.durationMinutes}m Deep Work)',
              ),
            '\nTap **Add Focus Blocks to Calendar** below to lock these onto your schedule.',
          ].join('\n'),
        );

      case AiActionType.prepareForDeadline:
        final dated = ranked.where((t) => t.dueDate != null).toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
        final targetName = topic.isNotEmpty
            ? topic
            : (dated.isNotEmpty ? dated.first.title : 'Upcoming Deadline');
        final deadlineDate = dated.isNotEmpty
            ? dated.first.dueDate!
            : now.add(const Duration(days: 3));
        final daysLeft = deadlineDate.difference(now).inDays.clamp(1, 14);
        final prepBlocks = _findOpenFocusBlocks(
          day: now,
          events: events,
          rankedTasks: dated.isNotEmpty ? dated : ranked,
          maxBlocks: 1,
        );
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          suggestedTimeBlocks: prepBlocks,
          recommendedFocus: AiFocusRecommendation(
            mode: FocusModeType.deepWork,
            minutes: 50,
            taskId: dated.isNotEmpty ? dated.first.id : null,
            taskTitle: targetName,
            reason:
                '$daysLeft day(s) until deadline — start a 50m Deep Work block with notifications muted.',
          ),
          text: [
            '### Deadline Prep Plan: $targetName',
            '• **Target Deadline:** ${DateFormat('EEEE, MMM d').format(deadlineDate)} ($daysLeft day(s) left)',
            '• **Step 1 (Today):** Lock a 50m Deep Work block to complete the core draft/deliverable.',
            '• **Step 2 (Midpoint):** Run quality review, verify edge cases, and clear blockers.',
            '• **Step 3 (24h Buffer):** Final polish & early submission — zero last-minute panic.',
          ].join('\n'),
          suggestedTasks: [
            AiSuggestedTask(
              title: 'Deadline Sprint: $targetName (Core Execution)',
              priority: TaskPriority.urgent,
              daysFromNow: 0,
              subtasks: const [
                'Complete highest-risk deliverable section first',
                'Check all requirements against deadline rubric',
              ],
            ),
            AiSuggestedTask(
              title: 'Final Review & Submit: $targetName',
              priority: TaskPriority.high,
              daysFromNow: (daysLeft - 1).clamp(0, 7),
              subtasks: const [
                'Proofread / QA final output',
                'Submit ahead of cutoff time',
              ],
            ),
          ],
        );

      case AiActionType.optimizeCalendar:
        final todayEvents = events
            .where((e) =>
                e.startTime.year == now.year &&
                e.startTime.month == now.month &&
                e.startTime.day == now.day)
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        final optBlocks = _findOpenFocusBlocks(
          day: now,
          events: events,
          rankedTasks: ranked,
          maxBlocks: 2,
        );
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          suggestedTimeBlocks: optBlocks,
          text: [
            '### Calendar Optimization Summary',
            '• **Meetings Today:** ${todayEvents.length} scheduled event(s).',
            '• **Open Deep Work Windows Found:** ${optBlocks.length} uninterrupted 50m slot(s).',
            if (optBlocks.isNotEmpty)
              ...optBlocks.map(
                (b) =>
                    '• Reserve **${DateFormat('h:mm a').format(b.startTime)}–${DateFormat('h:mm a').format(b.endTime)}** for ${b.title}.',
              ),
            '• **Tip:** Batch quick admin replies between meetings and protect morning focus blocks.',
          ].join('\n'),
        );

      case AiActionType.planMyWeek:
        final top = ranked.take(4).toList();
        final weekBlocks = _findOpenFocusBlocks(
          day: now,
          events: events,
          rankedTasks: ranked,
          maxBlocks: 2,
        );
        return AiAssistantResponse(
          actionType: action,
          providerUsed: 'Koshira Productivity Orchestrator',
          usedOfflineFallback: true,
          suggestedTimeBlocks: weekBlocks,
          recommendedFocus: focusRec,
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
                'Block two 50-minute focus sessions on calendar',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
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
          providerUsed: 'Koshira Smart Planner (Offline Ready)',
          usedOfflineFallback: true,
          text:
              '### Generated Task List: $listName\nTap **"Add Suggested Tasks"** below to add these directly into your Koshira To-Do list.',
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
          providerUsed: 'Koshira Smart Recurrence Advisor',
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
