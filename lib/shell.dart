import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design.dart';
import 'discover.dart';
import 'messages.dart';
import 'profile.dart';
import 'state.dart';

class Shell extends StatefulWidget {
  const Shell(this.state, {super.key});
  final ExchangeState state;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int page = 0, inboxVersion = 0, searchVersion = 0;
  bool showExchanges = false;
  String query = '';
  void navigate(int index, {bool exchanges = false, String search = ''}) {
    setState(() {
      page = index;
      if (index == 3 && showExchanges != exchanges) {
        showExchanges = exchanges;
        inboxVersion++;
      }
      if (index == 1 && (query != search || search.isNotEmpty)) {
        query = search;
        searchVersion++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    if (s.member == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final incoming = s.exchanges
        .where((e) => e.to == s.uid && e.status == 'pending')
        .length;
    const labels = ['Home', 'Discover', 'AI Assistant', 'Messages', 'Profile'];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 21,
        title: page > 0
            ? Text(labels[page], style: Theme.of(context).textTheme.titleLarge)
            : const Row(
                children: [
                  Brand(size: 38),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Skill Exchange AI',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        letterSpacing: -.4,
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          if (page == 0)
            IconButton(
              tooltip: 'Reminders',
              onPressed: () => openPage(context, Reminders(s)),
              icon: Badge(
                isLabelVisible: s.notifications && incoming > 0,
                label: Text('$incoming'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          if (page == 4)
            IconButton(
              tooltip: 'Settings',
              onPressed: () => openPage(context, Settings(s)),
              icon: const Icon(Icons.settings_outlined),
            ),
          const SizedBox(width: 10),
        ],
      ),
      body: Column(
        children: [
          if (s.offline)
            MaterialBanner(
              content: const Text('Offline. Showing saved online activity.'),
              actions: [
                TextButton(
                  onPressed: s.syncing ? null : s.refresh,
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: IndexedStack(
              index: page,
              children: [
                Dashboard(
                  s,
                  discover: ([skill = '']) => navigate(1, search: skill),
                  exchanges: () => navigate(3, exchanges: true),
                ),
                Discover(s, key: ValueKey(searchVersion), initialQuery: query),
                AssistantPage(s),
                Inbox(
                  s,
                  key: ValueKey(inboxVersion),
                  startOnExchanges: showExchanges,
                ),
                Profile(s),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: colors.outlineVariant.withValues(alpha: .55),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: navigate,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Discover',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome_rounded),
              label: 'AI Assistant',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Messages',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard(
    this.state, {
    super.key,
    required this.discover,
    required this.exchanges,
  });
  final ExchangeState state;
  final void Function([String skill]) discover;
  final VoidCallback exchanges;
  @override
  Widget build(BuildContext context) {
    final s = state;
    final active = s.exchanges.where((e) => e.status == 'accepted').toList();
    final sessions =
        active.where((e) => e.session?.isAfter(s.now()) ?? false).toList()
          ..sort((a, b) => a.session!.compareTo(b.session!));
    final incoming = s.exchanges
        .where((e) => e.to == s.uid && e.status == 'pending')
        .length;
    final trends = <String, int>{};
    for (final person in s.people.where((p) => p.visible)) {
      for (final skill in person.wants.keys) {
        trends.update(skill, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final trending = trends.keys.toList()
      ..sort((a, b) => trends[b]!.compareTo(trends[a]!));
    final recommendations = s.matches
        .where((m) => m.learn.isNotEmpty || m.teach.isNotEmpty)
        .take(3)
        .toList();
    return PageBody(
      refresh: s.online ? s.refresh : null,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            if (!s.online)
              const Tag(
                'Offline demo',
                icon: Icons.science_outlined,
                strong: true,
              ),
            if (!s.online) const Tag('Fictional profiles'),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Hi, ${s.me.name.split(' ').first}!',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'What would you like to learn today?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 17),
        HeroCard(discover: discover),
        const SizedBox(height: 11),
        Wrap(
          spacing: 8,
          runSpacing: 7,
          children: [
            Tag('${s.credits} credits', icon: Icons.bolt_rounded, strong: true),
            Tag(
              '${s.streak}-day streak',
              icon: Icons.local_fire_department_outlined,
            ),
            Tag('Level ${s.level} · ${s.xp} XP', icon: Icons.insights_rounded),
          ],
        ),
        if (incoming > 0 && s.notifications) ...[
          const SizedBox(height: 12),
          Panel(
            onTap: exchanges,
            child: Row(
              children: [
                const Icon(Icons.notifications_active_outlined, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '$incoming pending exchange ${incoming == 1 ? 'request' : 'requests'}',
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
        SectionTitle(
          'Recommended partners',
          action: 'See all',
          onTap: discover,
        ),
        if (s.syncing && s.people.isEmpty)
          const Skeleton()
        else if (recommendations.isEmpty)
          const Empty(
            Icons.people_alt_outlined,
            'No recommendations yet',
            'Add skills to your profile or browse Discover.',
          )
        else
          for (final match in recommendations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MatchTile(s, match),
            ),
        const SectionTitle('Trending skills'),
        if (trending.isEmpty)
          const Panel(
            child: Text(
              'Popular skills will appear as members add learning interests.',
            ),
          )
        else
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final skill in trending.take(6))
                ActionChip(
                  avatar: const Icon(Icons.trending_up, size: 17),
                  label: Text(skill),
                  onPressed: () => discover(skill),
                ),
            ],
          ),
        SectionTitle(
          'Daily learning goal',
          action: 'Edit goal',
          onTap: () => setGoal(context, s),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${s.todayCount} of ${s.goal} exchanges completed today'),
              const SizedBox(height: 9),
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 420),
                tween: Tween(end: math.min(s.todayCount / s.goal, 1.0)),
                builder: (context, progress, _) => LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  semanticsLabel: 'Daily learning goal',
                ),
              ),
            ],
          ),
        ),
        SectionTitle(
          'Upcoming sessions',
          action: 'Exchanges',
          onTap: exchanges,
        ),
        if (sessions.isEmpty)
          const Empty(
            Icons.event_available_outlined,
            'No upcoming sessions',
            'Schedule your next session after an exchange is accepted.',
          )
        else
          for (final e in sessions.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                onTap: exchanges,
                child: Row(
                  children: [
                    const Icon(Icons.event_available_outlined),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${e.from == s.uid ? e.learn : (e.teach.isEmpty ? e.learn : e.teach)} with ${s.person(e.partner(s.uid))?.name ?? 'your partner'}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(dateLabel(context, e.session!)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        SectionTitle(
          'Ongoing exchanges',
          action: 'View history',
          onTap: exchanges,
        ),
        if (active.isEmpty)
          const Panel(child: Text('You have no accepted exchanges.'))
        else
          for (final e in active.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ExchangeTile(s, e),
            ),
      ],
    );
  }
}

class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.discover});
  final VoidCallback discover;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      decoration: const BoxDecoration(gradient: heroGradient),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          const Positioned(
            right: -45,
            top: -10,
            bottom: -10,
            width: 206,
            child: IgnorePointer(child: OrbitArt()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Teach a skill.\nLearn a skill.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 29,
                    letterSpacing: -1,
                    height: 1.11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 13),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xff4f31b4),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: discover,
                  icon: const Icon(Icons.arrow_outward_rounded, size: 17),
                  label: const Text('Find a partner'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> setGoal(BuildContext context, ExchangeState state) async {
  var target = state.goal;
  final value = await showDialog<int>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Daily learning goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$target ${target == 1 ? 'exchange' : 'exchanges'} per day'),
            Slider(
              value: target.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: '$target',
              onChanged: (v) => setLocal(() => target = v.round()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, target),
            child: const Text('Save goal'),
          ),
        ],
      ),
    ),
  );
  if (value != null && context.mounted) {
    await perform(context, state, () => state.dailyGoal(value));
  }
}

class Reminders extends StatelessWidget {
  const Reminders(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final items = state.exchanges
          .where(
            (e) =>
                (e.status == 'pending' && e.to == state.uid) ||
                (e.status == 'accepted' &&
                    (e.session?.isAfter(state.now()) ?? false)),
          )
          .toList();
      return Scaffold(
        appBar: AppBar(title: const Text('Reminders')),
        body: PageBody(
          children: [
            if (!state.notifications)
              Empty(
                Icons.notifications_off_outlined,
                'Reminders are off',
                'You can turn on in-app reminders in Settings.',
              )
            else if (items.isEmpty)
              const Empty(
                Icons.notifications_none,
                'All caught up',
                'New requests and upcoming sessions will appear here.',
              )
            else
              for (final e in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: ExchangeTile(state, e),
                ),
          ],
        ),
      );
    },
  );
}

class AssistantPage extends StatefulWidget {
  const AssistantPage(this.state, {super.key});
  final ExchangeState state;
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final draft = TextEditingController();
  bool pending = false;
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> ask(String value) async {
    if (value.trim().isEmpty || widget.state.busy || pending) return;
    setState(() => pending = true);
    final okay = await perform(
      context,
      widget.state,
      () => widget.state.ask(value.trim()),
    );
    if (!mounted) return;
    if (okay) draft.clear();
    setState(() => pending = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final turns = s.assistant.reversed.toList();
    const actions = [
      ('Build a roadmap', 'Build a learning roadmap'),
      ('Today’s tasks', 'Give me daily learning tasks'),
      ('Practice questions', 'Generate practice questions'),
      ('Interview prep', 'Help me prepare for an interview'),
      ('Suggest skills', 'Suggest skills based on my interests'),
    ];
    return Column(
      children: [
        Expanded(
          child: turns.isEmpty
              ? PageBody(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Tag(
                        s.aiConnected
                            ? 'Connected assistant'
                            : 'Offline · rule-based',
                        icon: Icons.auto_awesome,
                        strong: true,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Text(
                      'Make a plan.\nKeep learning.',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 9),
                    const Text(
                      'Ask for help with a skill on your profile, or name a skill in your message.',
                    ),
                    const SectionTitle('Start here'),
                    Wrap(
                      spacing: 7,
                      runSpacing: 8,
                      children: [
                        for (final action in actions)
                          ActionChip(
                            label: Text(action.$1),
                            onPressed: pending ? null : () => ask(action.$2),
                          ),
                      ],
                    ),
                    if (pending) ...[
                      const SizedBox(height: 12),
                      const Skeleton(),
                    ],
                  ],
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: turns.length + (pending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (pending && index == 0) return const Skeleton();
                    final turn = turns[index - (pending ? 1 : 0)];
                    return Column(
                      children: [
                        Bubble(turn['prompt'] as String, own: true),
                        Bubble(
                          turn['answer'] as String,
                          own: false,
                          detail: '${turn['source']}',
                        ),
                      ],
                    );
                  },
                ),
        ),
        Composer(
          controller: draft,
          busy: pending || s.busy,
          hint: 'Ask about a skill…',
          onSend: () => ask(draft.text),
        ),
      ],
    );
  }
}
