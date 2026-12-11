import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'design.dart';
import 'domain.dart';
import 'reviews.dart';
import 'state.dart';

class Profile extends StatelessWidget {
  const Profile(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) {
    final p = state.me;
    return PageBody(
      children: [
        Panel(
          child: Column(
            children: [
              Avatar(state, p, size: 77),
              const SizedBox(height: 11),
              Text(
                p.name,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  Tag('Level ${state.level}', strong: true),
                  Tag('${state.xp} XP'),
                  Tag('${state.credits} credits'),
                  if (!p.visible) const Tag('Hidden from Discover'),
                ],
              ),
              if (p.bio.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(p.bio, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => openPage(context, EditProfile(state)),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              ),
            ],
          ),
        ),
        const SectionTitle('Learning progress'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${state.finished.length} completed exchanges · ${state.streak}-day streak',
              ),
              const SizedBox(height: 9),
              LinearProgressIndicator(
                value: state.xp % 150 / 150,
                minHeight: 7,
                borderRadius: BorderRadius.circular(8),
                semanticsLabel: 'Progress toward next level',
              ),
              const SizedBox(height: 6),
              Text('${150 - state.xp % 150} XP to level ${state.level + 1}'),
            ],
          ),
        ),
        const SectionTitle('Achievements'),
        Panel(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(
                state.finished.isNotEmpty
                    ? 'First exchange earned'
                    : 'First exchange locked',
                icon: Icons.military_tech,
                strong: state.finished.isNotEmpty,
              ),
              Tag(
                state.streak >= 3
                    ? 'Three-day streak earned'
                    : 'Three-day streak locked',
                icon: Icons.local_fire_department,
                strong: state.streak >= 3,
              ),
              Tag(
                state.xp >= 150
                    ? 'Rising mentor earned'
                    : 'Rising mentor locked',
                icon: Icons.workspace_premium,
                strong: state.xp >= 150,
              ),
            ],
          ),
        ),
        const SectionTitle('Skills I teach'),
        SkillTags(p.offers, empty: 'Add a skill you can share.'),
        const SectionTitle('Skills I want to learn'),
        SkillTags(p.wants, empty: 'Add a skill you want to learn.'),
        const SectionTitle('Availability'),
        Panel(
          child: Text(
            p.slots.isEmpty ? 'Add your preferred times.' : p.slots.join(' · '),
          ),
        ),
        const SectionTitle('Ratings & reviews'),
        Ratings(state, p, key: ValueKey(p.id)),
        const SizedBox(height: 14),
        Panel(
          onTap: () => openPage(context, Leaderboard(state)),
          child: const Row(
            children: [
              Icon(Icons.emoji_events_outlined),
              SizedBox(width: 12),
              Expanded(child: Text('Leaderboard')),
              Icon(Icons.chevron_right),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Panel(
          onTap: () => openPage(context, Settings(state)),
          child: const Row(
            children: [
              Icon(Icons.settings_outlined),
              SizedBox(width: 12),
              Expanded(child: Text('Settings')),
              Icon(Icons.chevron_right),
            ],
          ),
        ),
      ],
    );
  }
}

class SkillTags extends StatelessWidget {
  const SkillTags(this.skills, {super.key, required this.empty});
  final Map<String, int> skills;
  final String empty;
  @override
  Widget build(BuildContext context) => Panel(
    child: skills.isEmpty
        ? Text(empty)
        : Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final skill in skills.entries)
                Tag('${skill.key} · ${skill.value}/5'),
            ],
          ),
  );
}

class EditProfile extends StatefulWidget {
  const EditProfile(this.state, {super.key});
  final ExchangeState state;
  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  final form = GlobalKey<FormState>();
  late final p = widget.state.me;
  late final name = TextEditingController(text: p.name);
  late final bio = TextEditingController(text: p.bio);
  late final offers = {...p.offers}, wants = {...p.wants};
  late final slots = p.slots.toSet();
  late String format = p.format;
  Uint8List? image;
  String? mime;
  bool remove = false;
  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 700,
        maxHeight: 700,
        imageQuality: 83,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 2 * 1024 * 1024) {
        throw StateError('Choose a photo smaller than 2 MB.');
      }
      setState(() {
        image = bytes;
        mime =
            file.mimeType ??
            (file.name.toLowerCase().endsWith('.png')
                ? 'image/png'
                : 'image/jpeg');
        remove = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError ? e.message : 'Could not open this photo.',
            ),
          ),
        );
      }
    }
  }

  Future<void> addSkill(Map<String, int> target, [String? existing]) async {
    var skill =
        existing ??
        allSkills.firstWhere((s) => !target.containsKey(s), orElse: () => '');
    if (skill.isEmpty) return;
    var level = target[skill] ?? 3;
    final selected = await showDialog<(String, int)>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add a skill' : 'Proficiency'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: skill,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Skill'),
                  items: [
                    for (final option in allSkills.where(
                      (s) => !target.containsKey(s) || s == existing,
                    ))
                      DropdownMenuItem(value: option, child: Text(option)),
                  ],
                  onChanged: (v) => setLocal(() => skill = v!),
                ),
                const SizedBox(height: 10),
                Text('Level $level of 5'),
                Slider(
                  value: level.toDouble(),
                  min: 1,
                  max: 5,
                  divisions: 4,
                  label: '$level',
                  onChanged: (v) => setLocal(() => level = v.round()),
                ),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () => Navigator.pop(dialog, (existing, 0)),
                child: const Text('Remove'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, (skill, level)),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (existing != null) target.remove(existing);
      if (selected.$2 > 0) target[selected.$1] = selected.$2;
    });
  }

  Widget editor(String label, Map<String, int> values) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(label, action: 'Add skill', onTap: () => addSkill(values)),
      Panel(
        child: values.isEmpty
            ? const Text('No skills added.')
            : Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final row in values.entries)
                    ActionChip(
                      onPressed: () => addSkill(values, row.key),
                      label: Text('${row.key} · ${row.value}/5'),
                    ),
                ],
              ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: form,
        child: PageBody(
          children: [
            Center(
              child: image == null
                  ? (remove
                        ? Avatar(widget.state, null, size: 74)
                        : Avatar(widget.state, p, size: 74))
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.memory(
                        image!,
                        width: 74,
                        height: 74,
                        fit: BoxFit.cover,
                      ),
                    ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: widget.state.busy ? null : pick,
                  icon: const Icon(Icons.photo_outlined),
                  label: const Text('Choose photo'),
                ),
                if (image != null || (p.photo.isNotEmpty && !remove))
                  TextButton(
                    onPressed: () => setState(() {
                      image = null;
                      remove = true;
                    }),
                    child: const Text('Remove photo'),
                  ),
              ],
            ),
            TextFormField(
              controller: name,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v ?? '').trim().length < 2 ? 'Enter your name.' : null,
            ),
            TextFormField(
              controller: bio,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'Biography'),
            ),
            editor('I can teach', offers),
            editor('I want to learn', wants),
            const SectionTitle('Availability'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final slot in availability)
                  FilterChip(
                    label: Text(slot),
                    selected: slots.contains(slot),
                    onSelected: (v) => setState(() {
                      if (v) {
                        slots.add(slot);
                      } else {
                        slots.remove(slot);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: format,
              decoration: const InputDecoration(
                labelText: 'Learning preference',
              ),
              items: [
                for (final f in formats)
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) => setState(() => format = v!),
            ),
            const SizedBox(height: 15),
            FilledButton(
              onPressed: widget.state.busy
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) return;
                      final updated = Person.from({
                        ...p.toJson(),
                        'name': name.text.trim(),
                        'bio': bio.text.trim(),
                        'offers': offers,
                        'wants': wants,
                        'slots': slots.toList(),
                        'format': format,
                        'photo': remove ? '' : p.photo,
                      });
                      if (await perform(
                            context,
                            widget.state,
                            () => widget.state.updateProfile(
                              updated,
                              photo: image,
                              mimeType: mime,
                            ),
                          ) &&
                          context.mounted) {
                        Navigator.pop(context);
                      }
                    },
              child: const Text('Save profile'),
            ),
          ],
        ),
      ),
    ),
  );
}

class Leaderboard extends StatelessWidget {
  const Leaderboard(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final players = [
        (state.me, state.xp),
        ...state.people.where((p) => p.visible).map((p) => (p, p.xp)),
      ]..sort((a, b) => b.$2.compareTo(a.$2));
      return Scaffold(
        appBar: AppBar(title: const Text('Leaderboard')),
        body: PageBody(
          children: [
            if (!state.online)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Demo leaderboard with fictional partners.'),
              ),
            for (final (index, row) in players.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Panel(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 27,
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Avatar(state, row.$1, size: 37),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          row.$1.id == state.uid
                              ? '${row.$1.name} (you)'
                              : row.$1.name,
                        ),
                      ),
                      Tag('${row.$2} XP', strong: index < 3),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class Settings extends StatelessWidget {
  const Settings(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        children: [
          const SectionTitle('Appearance'),
          DropdownButtonFormField<ThemeMode>(
            initialValue: state.theme,
            decoration: const InputDecoration(labelText: 'App theme'),
            items: const [
              DropdownMenuItem(
                value: ThemeMode.system,
                child: Text('System setting'),
              ),
              DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
              DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
            ],
            onChanged: (value) => perform(
              context,
              state,
              () => state.preferences(appearance: value),
            ),
          ),
          const SectionTitle('Notifications'),
          Panel(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('In-app reminders'),
              subtitle: const Text(
                'Show pending requests and upcoming sessions in the app.',
              ),
              value: state.notifications,
              onChanged: (v) => perform(
                context,
                state,
                () => state.preferences(reminders: v),
              ),
            ),
          ),
          const SectionTitle('Privacy'),
          Panel(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('Show me in Discover'),
              subtitle: Text(
                state.online
                    ? 'People you’ve exchanged messages or requests with can still open your profile.'
                    : 'Saved on this device. Demo profiles are fictional.',
              ),
              value: state.me.visible,
              onChanged: state.busy
                  ? null
                  : (v) => perform(
                      context,
                      state,
                      () => state.updateProfile(
                        Person.from({...state.me.toJson(), 'visible': v}),
                      ),
                    ),
            ),
          ),
          const SectionTitle('About'),
          const Panel(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Brand(),
              title: Text('Skill Exchange AI'),
              subtitle: Text(
                'Version 1.0.0 · Learn together through skill exchanges.',
              ),
            ),
          ),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            onPressed: state.busy
                ? null
                : () {
                    final route = Navigator.of(context);
                    route.pop();
                    perform(route.context, state, state.signOut);
                  },
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
    ),
  );
}
