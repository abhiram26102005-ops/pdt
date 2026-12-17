import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import 'call_invite.dart' if (dart.library.js_interop) 'call_invite_web.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'data.dart' show randomId;
import 'design.dart';
import 'domain.dart';
import 'reviews.dart';
import 'state.dart';

class Inbox extends StatelessWidget {
  const Inbox(this.state, {super.key, this.startOnExchanges = false});
  final ExchangeState state;
  final bool startOnExchanges;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    initialIndex: startOnExchanges ? 1 : 0,
    length: 2,
    child: Column(
      children: [
        const TabBar(
          tabs: [
            Tab(text: 'Chats'),
            Tab(text: 'Exchanges'),
          ],
        ),
        Expanded(
          child: TabBarView(children: [_Chats(state), ExchangeList(state)]),
        ),
      ],
    ),
  );
}

class _Chats extends StatelessWidget {
  const _Chats(this.state);
  final ExchangeState state;
  @override
  Widget build(BuildContext context) {
    final notes = [...state.notes]..sort((a, b) => b.time.compareTo(a.time));
    final threads = <String, Note>{};
    for (final note in notes) {
      threads.putIfAbsent(
        note.from == state.uid ? note.to : note.from,
        () => note,
      );
    }
    return PageBody(
      refresh: state.online ? state.refresh : null,
      children: [
        if (!state.online)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Tag(
                'Fictional demo conversations',
                icon: Icons.science_outlined,
              ),
            ),
          ),
        if (threads.isEmpty)
          const Empty(
            Icons.chat_bubble_outline,
            'No conversations yet',
            'Open a partner profile to send a message.',
          ),
        for (final thread in threads.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Panel(
              onTap: () => openPage(
                context,
                Conversation(
                  state,
                  state.person(thread.key),
                  partnerId: thread.key,
                ),
              ),
              child: Row(
                children: [
                  Avatar(state, state.person(thread.key)),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.person(thread.key)?.name ?? 'Partner',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          thread.value.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class ExchangeList extends StatelessWidget {
  const ExchangeList(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) {
    final pending = state.exchanges.where((e) => e.status == 'pending');
    final active = state.exchanges.where((e) => e.status == 'accepted');
    final history =
        state.exchanges
            .where((e) => e.status == 'completed' || e.status == 'rejected')
            .toList()
          ..sort(
            (a, b) => (b.finished ?? DateTime(0)).compareTo(
              a.finished ?? DateTime(0),
            ),
          );
    return PageBody(
      refresh: state.online ? state.refresh : null,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tag(
              '${state.credits} skill credits',
              icon: Icons.bolt,
              strong: true,
            ),
            if (!state.online) const Tag('Fictional demo exchanges'),
          ],
        ),
        if (state.exchanges.isEmpty) ...[
          const SizedBox(height: 14),
          const Empty(
            Icons.swap_horiz,
            'No exchanges yet',
            'Request an exchange from a partner profile.',
          ),
        ],
        if (pending.isNotEmpty) const SectionTitle('Requests'),
        for (final e in pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ExchangeTile(state, e),
          ),
        if (active.isNotEmpty) const SectionTitle('In progress'),
        for (final e in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ExchangeTile(state, e),
          ),
        if (history.isNotEmpty) const SectionTitle('History'),
        for (final e in history)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ExchangeTile(state, e),
          ),
      ],
    );
  }
}

class ExchangeTile extends StatelessWidget {
  const ExchangeTile(this.state, this.exchange, {super.key});
  final ExchangeState state;
  final Exchange exchange;
  @override
  Widget build(BuildContext context) {
    final e = exchange;
    final incoming = e.to == state.uid;
    final partner = state.person(e.partner(state.uid));
    final pending = e.status == 'pending';
    final accepted = e.status == 'accepted';
    final banner = switch (e.status) {
      'pending' => incoming ? 'Incoming request' : 'Request sent',
      'accepted' => e.session == null ? 'Accepted' : 'Scheduled',
      'completed' => 'Completed',
      _ => 'Closed',
    };
    final learning = incoming ? e.teach : e.learn;
    final teaching = incoming ? e.learn : e.teach;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(state, partner, size: 39),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  partner?.name ?? 'Exchange partner',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 5),
              Tag(banner, strong: accepted),
            ],
          ),
          const SizedBox(height: 8),
          if (learning.isNotEmpty) Text('Learn $learning'),
          if (teaching.isNotEmpty) Text('Teach $teaching'),
          if (e.credit) const Text('2 skill credits'),
          if (e.session != null) ...[
            const SizedBox(height: 6),
            Text(
              dateLabel(context, e.session!),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
          if (pending || accepted) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                if (pending && (incoming || !state.online))
                  FilledButton.tonal(
                    onPressed: state.busy
                        ? null
                        : () => perform(
                            context,
                            state,
                            () => state.updateExchange(e, 'accepted'),
                          ),
                    child: Text(incoming ? 'Accept' : 'Simulate accept'),
                  ),
                if (pending)
                  TextButton(
                    onPressed: state.busy
                        ? null
                        : () => perform(
                            context,
                            state,
                            () => state.updateExchange(e, 'rejected'),
                          ),
                    child: Text(incoming ? 'Decline' : 'Withdraw'),
                  ),
                if (accepted)
                  FilledButton.tonal(
                    onPressed: state.busy
                        ? null
                        : () => scheduleSession(context, state, e),
                    child: Text(
                      e.session == null ? 'Schedule session' : 'Reschedule',
                    ),
                  ),
                if (accepted &&
                    e.session != null &&
                    (!state.online || !e.session!.isAfter(state.now())))
                  TextButton(
                    onPressed: state.busy
                        ? null
                        : () => perform(
                            context,
                            state,
                            () => state.updateExchange(e, 'completed'),
                          ),
                    child: const Text('Mark completed'),
                  ),
              ],
            ),
          ],
          if (e.status == 'completed' && !state.hasReviewed(e))
            TextButton(
              onPressed: state.busy
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) => ReviewEditor(state, e),
                    ),
              child: const Text('Leave a review'),
            ),
        ],
      ),
    );
  }
}

Future<void> scheduleSession(
  BuildContext context,
  ExchangeState state,
  Exchange exchange,
) async {
  final today = DateUtils.dateOnly(state.now());
  final end = today.add(const Duration(days: 365));
  final previous = exchange.session;
  final date = await showDatePicker(
    context: context,
    initialDate:
        previous != null && !previous.isBefore(today) && !previous.isAfter(end)
        ? previous
        : today,
    firstDate: today,
    lastDate: end,
  );
  if (date == null || !context.mounted) return;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(
      previous ?? state.now().add(const Duration(hours: 1)),
    ),
  );
  if (time == null || !context.mounted) return;
  final session = DateTime(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  );
  await perform(
    context,
    state,
    () => state.updateExchange(exchange, 'schedule', session: session),
  );
}

class Conversation extends StatefulWidget {
  const Conversation(this.state, this.partner, {super.key, this.partnerId});
  final ExchangeState state;
  final Person? partner;
  final String? partnerId;
  @override
  State<Conversation> createState() => _ConversationState();
}

const callPrefix = 'Call invitation: https://meet.jit.si/SkillExchange';
final callId = RegExp(r'^[A-Za-z0-9_-]{24}$');

Future<void> joinCall(BuildContext context, Uri room) async {
  try {
    if (await launchUrl(room, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // The device may have no browser able to open the room.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the call in your browser.')),
    );
  }
}

class _ConversationState extends State<Conversation> {
  final draft = TextEditingController();
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final s = widget.state;
      final id = widget.partner?.id ?? widget.partnerId!;
      final partner = s.person(id) ?? widget.partner;
      final messages =
          s.notes
              .where(
                (n) =>
                    (n.from == s.uid && n.to == id) ||
                    (n.to == s.uid && n.from == id),
              )
              .toList()
            ..sort((a, b) => b.time.compareTo(a.time));
      final active = s.exchanges
          .where((e) => e.partner(s.uid) == id && e.status == 'accepted')
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: Text(partner?.name ?? 'Conversation'),
          actions: [
            IconButton(
              tooltip: 'Invite to a call',
              icon: const Icon(Icons.call_outlined),
              onPressed: !s.online || s.busy
                  ? null
                  : () async {
                      final invite = '$callPrefix${randomId()}';
                      final room = Uri.parse(
                        invite.substring('Call invitation: '.length),
                      );
                      final manualJoin = await sendCallInvite(
                        room,
                        () => perform(context, s, () => s.send(id, invite)),
                      );
                      if (manualJoin && kIsWeb && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'Invitation sent. Tap Join call to open the room.',
                            ),
                            action: SnackBarAction(
                              label: 'Join call',
                              onPressed: () => joinCall(context, room),
                            ),
                          ),
                        );
                      }
                    },
            ),
            IconButton(
              tooltip: 'Schedule learning session',
              icon: const Icon(Icons.event_available_outlined),
              onPressed: () async {
                if (active.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Accept an exchange with this partner to schedule a session.',
                      ),
                    ),
                  );
                } else if (active.length == 1) {
                  await scheduleSession(context, s, active.first);
                } else {
                  final selected = await showDialog<Exchange>(
                    context: context,
                    builder: (dialog) => SimpleDialog(
                      title: const Text('Choose an exchange'),
                      children: [
                        for (final e in active)
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(dialog, e),
                            child: Text(e.learn),
                          ),
                      ],
                    ),
                  );
                  if (selected != null && context.mounted) {
                    await scheduleSession(context, s, selected);
                  }
                }
              },
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (!s.online)
                const Padding(
                  padding: EdgeInsets.all(7),
                  child: Tag('Fictional demo conversation'),
                ),
              Expanded(
                child: messages.isEmpty
                    ? const Center(
                        child: Text('Say hello to start the conversation.'),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final item = messages[index];
                          final Widget content;
                          if (s.online &&
                              item.text.startsWith(callPrefix) &&
                              callId.hasMatch(
                                item.text.substring(callPrefix.length),
                              )) {
                            final room = Uri.parse(
                              item.text.substring('Call invitation: '.length),
                            );
                            content = Align(
                              alignment: item.from == s.uid
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.call),
                                label: const Text('Join call · Jitsi Meet'),
                                onPressed: () => joinCall(context, room),
                              ),
                            );
                          } else {
                            content = Bubble(
                              item.text,
                              own: item.from == s.uid,
                              detail: dateLabel(context, item.time),
                            );
                          }
                          final sent = item.from == s.uid;
                          return Row(
                            children: [
                              Expanded(child: content),
                              PopupMenuButton<bool>(
                                tooltip: 'Message options',
                                enabled: !s.busy,
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: false,
                                    child: Text('Delete for me'),
                                  ),
                                  if (sent)
                                    const PopupMenuItem(
                                      value: true,
                                      child: Text('Delete for everyone'),
                                    ),
                                ],
                                onSelected: (everyone) async {
                                  final label = everyone
                                      ? 'Delete for everyone'
                                      : 'Delete for me';
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (dialog) => AlertDialog(
                                      title: Text('$label?'),
                                      content: Text(
                                        everyone
                                            ? 'Remove this message from both sides of the chat?'
                                            : 'Remove this message from your view only?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog, false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog, true),
                                          child: Text(label),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true && context.mounted) {
                                    await perform(
                                      context,
                                      s,
                                      () => s.removeMessage(
                                        item,
                                        everyone: everyone,
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          );
                        },
                      ),
              ),
              Composer(
                controller: draft,
                busy: s.busy,
                hint: 'Write a message…',
                onSend: () async {
                  final value = draft.text.trim();
                  if (value.isEmpty) return;
                  if (await perform(context, s, () => s.send(id, value))) {
                    draft.clear();
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.busy,
    required this.hint,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool busy;
  final String hint;
  final VoidCallback onSend;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(13, 8, 13, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: hint, counterText: ''),
            ),
          ),
          const SizedBox(width: 7),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: busy ? null : onSend,
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    ),
  );
}

class Bubble extends StatelessWidget {
  const Bubble(this.text, {super.key, required this.own, this.detail});
  final String text;
  final bool own;
  final String? detail;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .83,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
        decoration: BoxDecoration(
          color: own ? colors.primary : colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (detail != null)
              Text(
                detail!,
                style: TextStyle(
                  fontSize: 10,
                  color: own
                      ? colors.onPrimary.withValues(alpha: .83)
                      : colors.primary,
                ),
              ),
            SelectableText(
              text,
              style: TextStyle(
                color: own ? colors.onPrimary : colors.onSurface,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
