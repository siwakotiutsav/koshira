import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class _TourSlideData {
  final String badge;
  final String title;
  final String subtitle;
  final List<String> highlights;
  final IconData icon;

  const _TourSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.highlights,
    required this.icon,
  });
}

/// Interactive 7-slide Product Tour replacing pre-seeded sample data.
/// Supports touch swipe, desktop mouse/trackpad drag, arrow buttons, and
/// Left/Right/Escape keyboard shortcuts.
class ProductTourScreen extends StatefulWidget {
  final bool isModal;

  const ProductTourScreen({super.key, this.isModal = false});

  @override
  State<ProductTourScreen> createState() => _ProductTourScreenState();
}

class _ProductTourScreenState extends State<ProductTourScreen> {
  static const List<_TourSlideData> _slides = [
    _TourSlideData(
      badge: 'WELCOME TO KOSHIRA',
      title: 'Koshira Overview',
      subtitle:
          'Daily Todo & AI Companion — Plan. Focus. Achieve. Morning weather & agenda briefings, unified calendars, tasks, habits, Focus Mode, and a Productivity Assistant in one purple workspace.',
      highlights: [
        'Privacy-first, local-first & GPL v3.0',
        'Dynamic purple themes & Material 3',
        'Windows, Android, iOS, Linux & macOS',
      ],
      icon: Icons.auto_awesome_rounded,
    ),
    _TourSlideData(
      badge: 'UNIFIED SCHEDULE',
      title: 'Calendar Integration',
      subtitle:
          'Combine Google Calendar, Microsoft Outlook, and .ics imports in one color-coded monthly view — and turn any meeting into a task in one tap.',
      highlights: [
        'Google Calendar & Outlook sync',
        'Custom calendar colors & .ics import',
        'Guided Calendar Setup Wizard',
      ],
      icon: Icons.calendar_month_rounded,
    ),
    _TourSlideData(
      badge: 'SMART ORGANIZATION',
      title: 'Task Management',
      subtitle:
          'Add tasks in natural language, break big goals into subtasks with the Smart To-Do Wizard, organize custom projects, and automate recurring schedules.',
      highlights: [
        'Subtasks, priorities & My Day focus',
        'Natural language & custom recurrence',
        'Guided Smart To-Do Wizard',
      ],
      icon: Icons.checklist_rounded,
    ),
    _TourSlideData(
      badge: 'CONSISTENCY & FLOW',
      title: 'Habits and Reminders',
      subtitle:
          'Track daily habits with 7-day streak pulses, stay locked in with the Pomodoro Focus timer, and get smart reminders that respect your Quiet Hours.',
      highlights: [
        '7-day habit streaks & Pomodoro timer',
        'Task, meeting, habit & briefing alerts',
        'Quiet Hours smart deferral',
      ],
      icon: Icons.local_fire_department_rounded,
    ),
    _TourSlideData(
      badge: 'PRODUCTIVITY COORDINATOR',
      title: 'AI Assistant',
      subtitle:
          'Koshira Productivity Assistant is built strictly for action — plan your week, break projects into tasks, create habits & reminders, and protect focus time directly inside Koshira.',
      highlights: [
        'Direct actions on Tasks, Calendar, Research & Detox',
        'Google Gemini (BYOK) + built-in offline planner',
        'Local-first privacy — zero developer cloud storage',
      ],
      icon: Icons.psychology_rounded,
    ),
    _TourSlideData(
      badge: 'MORNING BRIEFING & FOCUS',
      title: 'Briefings & Deep Focus',
      subtitle:
          'Start every morning with a clean notification showing weather, meetings, tasks, habits, and overdue counts — then lock in with Pomodoro or Deep Work focus blocks.',
      highlights: [
        'Custom wake-up, briefing time & weekdays',
        '6 smart reminder types + Quiet Hours',
        'Minimal permissions — no broad file access',
      ],
      icon: Icons.wb_sunny_rounded,
    ),
    _TourSlideData(
      badge: 'CLEAN WORKSPACE',
      title: 'Getting Started',
      subtitle:
          'Your workspace starts completely clean — no example clutter. Personalize your setup in 60 seconds or jump straight in and replay this tour anytime from Settings.',
      highlights: [
        'Zero pre-filled sample data',
        'Personalize weather, theme & accounts',
        'Restart this tour anytime in Settings',
      ],
      icon: Icons.rocket_launch_rounded,
    ),
  ];

  final PageController _pageController = PageController();
  final FocusNode _focusNode = FocusNode();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    final target = index.clamp(0, _slides.length - 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleSkip(AuraProvider provider) async {
    if (widget.isModal) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await provider.completeProductTour();
  }

  Future<void> _handleFinish(
    AuraProvider provider, {
    bool skipSetupWizard = false,
  }) async {
    if (widget.isModal) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await provider.completeProductTour(alsoSkipSetup: skipSetupWizard);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 760;
    final isLast = _currentIndex == _slides.length - 1;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (!isLast) _goToPage(_currentIndex + 1);
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (_currentIndex > 0) _goToPage(_currentIndex - 1);
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          _handleSkip(provider);
        },
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isDesktop ? 860 : 540,
                    maxHeight: isDesktop ? 680 : double.infinity,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(isDesktop ? 24 : 16),
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          // Top Header Bar: Brand, Slide Counter & Skip
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.asset(
                                    'assets/icon/koshira_icon.png',
                                    width: 30,
                                    height: 30,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  'Koshira Tour',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${_currentIndex + 1} / ${_slides.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () => _handleSkip(provider),
                                  child: Text(
                                    widget.isModal ? 'Close' : 'Skip',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Thin progress bar
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: (_currentIndex + 1) / _slides.length,
                                minHeight: 5,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.16),
                                valueColor: const AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            ),
                          ),

                          // Swipeable Slides (Touch + Mouse + Trackpad)
                          Expanded(
                            child: ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context).copyWith(
                                dragDevices: const {
                                  PointerDeviceKind.touch,
                                  PointerDeviceKind.mouse,
                                  PointerDeviceKind.trackpad,
                                  PointerDeviceKind.stylus,
                                },
                              ),
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: _slides.length,
                                onPageChanged: (idx) =>
                                    setState(() => _currentIndex = idx),
                                itemBuilder: (context, idx) => _buildSlide(
                                  context,
                                  slide: _slides[idx],
                                  index: idx,
                                  isDesktop: isDesktop,
                                  aura: aura,
                                ),
                              ),
                            ),
                          ),

                          // Bottom Dots + Prev/Next/Start Controls
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Interactive Page Dots
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(_slides.length, (i) {
                                    final active = i == _currentIndex;
                                    return GestureDetector(
                                      onTap: () => _goToPage(i),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 220),
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        height: 8,
                                        width: active ? 26 : 8,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? Colors.white
                                              : Colors.white
                                                  .withValues(alpha: 0.32),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    if (_currentIndex > 0)
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.4),
                                          ),
                                        ),
                                        onPressed: () =>
                                            _goToPage(_currentIndex - 1),
                                        icon: const Icon(
                                          Icons.arrow_back_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Back'),
                                      )
                                    else
                                      const SizedBox.shrink(),
                                    const Spacer(),
                                    if (!isLast)
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor:
                                              const Color(0xFF2E1065),
                                        ),
                                        onPressed: () =>
                                            _goToPage(_currentIndex + 1),
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Next'),
                                      )
                                    else
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.end,
                                        children: [
                                          if (!widget.isModal &&
                                              !provider.hasCompletedWelcome)
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.white,
                                                side: BorderSide(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.45),
                                                ),
                                              ),
                                              onPressed: () => _handleFinish(
                                                provider,
                                                skipSetupWizard: true,
                                              ),
                                              child: const Text(
                                                'Start Clean Now',
                                              ),
                                            ),
                                          FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              foregroundColor:
                                                  const Color(0xFF2E1065),
                                            ),
                                            onPressed: () =>
                                                _handleFinish(provider),
                                            icon: const Icon(
                                              Icons.rocket_launch_rounded,
                                              size: 18,
                                            ),
                                            label: Text(
                                              widget.isModal ||
                                                      provider
                                                          .hasCompletedWelcome
                                                  ? 'Done'
                                                  : 'Continue to Setup',
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlide(
    BuildContext context, {
    required _TourSlideData slide,
    required int index,
    required bool isDesktop,
    required AuraPalette aura,
  }) {
    final illustration = _buildIllustration(index, aura);
    final textBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isDesktop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            slide.badge,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          slide.title,
          textAlign: isDesktop ? TextAlign.left : TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          slide.subtitle,
          textAlign: isDesktop ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            height: 1.4,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 14),
        ...slide.highlights.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisSize: isDesktop ? MainAxisSize.max : MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: Color(0xFFD8B4FE),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    item,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (isDesktop) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Expanded(flex: 5, child: Center(child: illustration)),
            const SizedBox(width: 24),
            Expanded(
              flex: 6,
              child: SingleChildScrollView(child: textBlock),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Column(
        children: [
          illustration,
          const SizedBox(height: 18),
          textBlock,
        ],
      ),
    );
  }

  /// Crisp, theme-aware illustrated preview cards for each of the 7 tour topics.
  Widget _buildIllustration(int index, AuraPalette aura) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white.withValues(alpha: 0.12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: switch (index) {
        0 => _illustOverview(),
        1 => _illustCalendar(aura),
        2 => _illustTasks(),
        3 => _illustHabitsReminders(),
        4 => _illustAiAssistant(),
        5 => _illustVoiceAssistant(),
        _ => _illustGettingStarted(),
      },
    );
  }

  Widget _illustOverview() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(
            'assets/icon/koshira_icon.png',
            width: 68,
            height: 68,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _miniTile(
                icon: Icons.wb_sunny_rounded,
                title: 'Weather',
                subtitle: 'Live briefing',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniTile(
                icon: Icons.calendar_month_rounded,
                title: 'Calendars',
                subtitle: 'Unified view',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _miniTile(
                icon: Icons.checklist_rounded,
                title: 'Tasks',
                subtitle: 'Smart wizards',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _miniTile(
                icon: Icons.auto_awesome_rounded,
                title: 'AI Planner',
                subtitle: 'Action-first',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _illustCalendar(AuraPalette aura) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _mockRow(
          color: aura.googleBadge,
          icon: Icons.event_available_rounded,
          title: 'Google Calendar',
          trailing: 'Live Sync',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: aura.outlookBadge,
          icon: Icons.mail_outline_rounded,
          title: 'Outlook Calendar',
          trailing: 'Live Sync',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFFC084FC),
          icon: Icons.file_upload_outlined,
          title: 'Import .ics Schedules',
          trailing: 'Any App',
        ),
      ],
    );
  }

  Widget _illustTasks() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(Icons.bolt_rounded, color: Color(0xFFFBBF24), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '"Review notes every weekday at 8 AM"',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _mockRow(
          color: const Color(0xFFD8B4FE),
          icon: Icons.auto_awesome_rounded,
          title: 'Smart To-Do Wizard',
          trailing: 'Auto Steps',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFF34D399),
          icon: Icons.repeat_rounded,
          title: 'Custom Recurrence',
          trailing: 'Flexible',
        ),
      ],
    );
  }

  Widget _illustHabitsReminders() {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(days.length, (i) {
            final lit = i < 5;
            return Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: lit
                        ? const Color(0xFFC084FC)
                        : Colors.white.withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    lit ? Icons.check_rounded : Icons.circle_outlined,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  days[i],
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 12),
        _mockRow(
          color: const Color(0xFFFBBF24),
          icon: Icons.bedtime_rounded,
          title: 'Quiet Hours Protection',
          trailing: '10 PM – 7 AM',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFF34D399),
          icon: Icons.timer_rounded,
          title: 'Pomodoro Focus Flow',
          trailing: '25:00',
        ),
      ],
    );
  }

  Widget _illustAiAssistant() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: const [
            _TourTag('Plan my week'),
            _TourTag('Break project'),
            _TourTag('Study schedule'),
            _TourTag('Prioritize'),
          ],
        ),
        const SizedBox(height: 12),
        _mockRow(
          color: const Color(0xFFD8B4FE),
          icon: Icons.auto_awesome_rounded,
          title: 'Google Gemini (BYOK)',
          trailing: 'Productivity',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFF34D399),
          icon: Icons.memory_rounded,
          title: 'Built-in Offline Planner',
          trailing: 'Offline',
        ),
      ],
    );
  }

  Widget _illustVoiceAssistant() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _TourTag('Weather'),
            _TourTag('Meetings'),
            _TourTag('Tasks'),
            _TourTag('Focus'),
          ],
        ),
        const SizedBox(height: 12),
        _mockRow(
          color: const Color(0xFF34D399),
          icon: Icons.wb_sunny_rounded,
          title: 'Morning Briefing Notification',
          trailing: 'Custom Days',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFFC084FC),
          icon: Icons.verified_user_rounded,
          title: 'Minimal Permissions Only',
          trailing: 'Privacy-First',
        ),
      ],
    );
  }

  Widget _illustGettingStarted() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.16),
          ),
          child: const Icon(
            Icons.rocket_launch_rounded,
            size: 36,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        _mockRow(
          color: const Color(0xFF34D399),
          icon: Icons.cleaning_services_rounded,
          title: 'Clean Slate Workspace',
          trailing: '0 Sample Items',
        ),
        const SizedBox(height: 8),
        _mockRow(
          color: const Color(0xFFD8B4FE),
          icon: Icons.replay_rounded,
          title: 'Replay Tour Anytime',
          trailing: 'In Settings',
        ),
      ],
    );
  }

  Widget _miniTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mockRow({
    required Color color,
    required IconData icon,
    required String title,
    required String trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              trailing,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TourTag extends StatelessWidget {
  final String label;

  const _TourTag(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
