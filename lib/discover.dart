import 'package:flutter/material.dart';

import 'design.dart';
import 'domain.dart';
import 'messages.dart';
import 'reviews.dart';
import 'state.dart';

class Discover extends StatefulWidget {
  const Discover(this.state, {super.key, this.initialQuery = ''});
  final ExchangeState state;
  final String initialQuery;
  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  late final search = TextEditingController(text: widget.initialQuery);
  String? category;
  bool reciprocal = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final query = search.text.trim().toLowerCase();
    final results = s.matches.where((m) {
      final person = m.person;
      final skills = [...person.offers.keys, ...person.wants.keys];
      return (!reciprocal || (m.learn.isNotEmpty && m.teach.isNotEmpty)) &&
          (category == null || skills.any(catalog[category]!.contains)) &&
          (query.isEmpty ||
              [
                person.name,
                ...skills,
              ].any((text) => text.toLowerCase().contains(query)));
    }).toList();
    return PageBody(
      refresh: s.online ? s.refresh : null,
      children: [
        Text(
          'Find your people.',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 7),
        const Text('Find partners who teach the skills you want to learn.'),
        const SizedBox(height: 17),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search people or skills',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All categories'),
                  ),
                  for (final title in catalog.keys)
                    DropdownMenuItem(
                      value: title,
                      child: Text(title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => category = value == '' ? null : value),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('Mutual skills'),
              selected: reciprocal,
              onSelected: (value) => setState(() => reciprocal = value),
            ),
          ],
        ),
        SectionTitle(
          '${results.length} ${results.length == 1 ? 'partner' : 'partners'}',
        ),
        if (s.syncing && s.people.isEmpty) ...[
          const Skeleton(),
          const SizedBox(height: 9),
          const Skeleton(),
        ] else if (results.isEmpty)
          const Empty(
            Icons.person_search_outlined,
            'No partners found',
            'Try a different category or change your search.',
          )
        else
          for (final result in results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MatchTile(s, result),
            ),
      ],
    );
  }
}

class MatchTile extends StatelessWidget {
  const MatchTile(this.state, this.match, {super.key});
  final ExchangeState state;
  final SkillMatch match;
  @override
  Widget build(BuildContext context) {
    final p = match.person;
    return Panel(
      onTap: () => openPage(context, PartnerPage(state, match)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(state, p),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      state.online
                          ? p.offers.keys.take(2).join(' · ')
                          : 'Fictional demo partner',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Tag('${match.score}% match', strong: true),
            ],
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final skill in p.offers.keys.take(3))
                Tag(skill, icon: Icons.school_outlined),
              if (match.teach.isNotEmpty)
                Tag('Wants ${match.teach.first}', icon: Icons.swap_horiz),
            ],
          ),
        ],
      ),
    );
  }
}

class PartnerPage extends StatelessWidget {
  const PartnerPage(this.state, this.match, {super.key});
  final ExchangeState state;
  final SkillMatch match;
  @override
  Widget build(BuildContext context) {
    final p = match.person;
    return Scaffold(
      appBar: AppBar(title: const Text('Partner profile')),
      body: PageBody(
        children: [
          Panel(
            child: Column(
              children: [
                Avatar(state, p, size: 80),
                const SizedBox(height: 12),
                Text(p.name, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 7),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Tag(
                      '${match.score}% match',
                      icon: Icons.auto_awesome,
                      strong: true,
                    ),
                    if (!state.online) const Tag('Fictional demo partner'),
                  ],
                ),
                const SizedBox(height: 12),
                if (p.bio.isNotEmpty) Text(p.bio, textAlign: TextAlign.center),
              ],
            ),
          ),
          const SectionTitle('Why you matched'),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final reason in match.reasons)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text('•  $reason'),
                  ),
              ],
            ),
          ),
          const SectionTitle('Skills this partner teaches'),
          Panel(
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final row in p.offers.entries)
                  Tag('${row.key} · ${row.value}/5'),
              ],
            ),
          ),
          const SectionTitle('Learning interests'),
          Panel(
            child: p.wants.isEmpty
                ? const Text('No learning interests shared.')
                : Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final row in p.wants.entries)
                        Tag('${row.key} · ${row.value}/5'),
                    ],
                  ),
          ),
          const SectionTitle('Availability'),
          Panel(
            child: Text(
              p.slots.isEmpty ? 'No times shared.' : p.slots.join(' · '),
            ),
          ),
          const SectionTitle('Ratings & reviews'),
          Ratings(state, p),
          const SizedBox(height: 15),
          FilledButton.icon(
            onPressed: p.offers.isEmpty
                ? null
                : () => exchangeRequest(context, state, match),
            icon: const Icon(Icons.swap_horiz_rounded),
            label: const Text('Request exchange'),
          ),
          const SizedBox(height: 7),
          OutlinedButton.icon(
            onPressed: () => openPage(context, Conversation(state, p)),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: const Text('Message'),
          ),
        ],
      ),
    );
  }
}

Future<void> exchangeRequest(
  BuildContext context,
  ExchangeState state,
  SkillMatch match,
) async {
  var learn = match.learn.firstOrNull ?? match.person.offers.keys.first;
  var teach = match.teach.firstOrNull ?? state.me.offers.keys.firstOrNull ?? '';
  final result = await showDialog<(String, String)>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Request an exchange'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: learn,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'I want to learn'),
                items: [
                  for (final skill in match.person.offers.keys)
                    DropdownMenuItem(value: skill, child: Text(skill)),
                ],
                onChanged: (v) => setLocal(() => learn = v!),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: teach,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'I can offer'),
                items: [
                  for (final skill in state.me.offers.keys)
                    DropdownMenuItem(value: skill, child: Text(skill)),
                  const DropdownMenuItem(
                    value: '',
                    child: Text('2 skill credits'),
                  ),
                ],
                onChanged: (v) => setLocal(() => teach = v!),
              ),
              if (teach.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Text(
                    '${state.credits} credits available. Declined requests return the credits.',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: teach.isEmpty && state.credits < 2
                ? null
                : () => Navigator.pop(dialog, (learn, teach)),
            child: const Text('Send request'),
          ),
        ],
      ),
    ),
  );
  if (result == null || !context.mounted) return;
  final okay = await perform(
    context,
    state,
    () => state.request(match.person, result.$1, result.$2),
  );
  if (okay && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Request sent. Find it in Messages → Exchanges.'),
      ),
    );
  }
}
