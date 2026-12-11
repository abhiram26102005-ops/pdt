typedef Json = Map<String, dynamic>;

const catalog = <String, List<String>>{
  'Programming': ['Python', 'Java', 'Data Structures'],
  'Artificial Intelligence': ['Machine Learning', 'Prompt Engineering'],
  'Web Development': ['Flutter', 'React', 'HTML & CSS'],
  'Graphic Designing': ['Graphic Design', 'Figma', 'Illustration'],
  'Photography': ['Portrait Photography', 'Photo Editing'],
  'Communication': ['Public Speaking', 'Storytelling'],
  'Digital Marketing': ['SEO', 'Content Strategy'],
  'Music': ['Guitar', 'Music Production'],
  'Languages': ['Spanish', 'English', 'French'],
  'Academic Subjects': ['Mathematics', 'Physics'],
  'Video Editing': ['Video Editing', 'Motion Graphics'],
  'Business Management': ['Project Management', 'Entrepreneurship'],
};
final allSkills = catalog.values.expand((skills) => skills).toList();
const availability = [
  'Weekday evenings',
  'Weekend mornings',
  'Weekend evenings',
  'Weekday mornings',
];
const formats = [
  'Guided practice',
  'Project-based',
  'Conversation',
  'Structured lessons',
];

class Person {
  Person(
    this.id,
    this.name,
    this.bio,
    this.offers,
    this.wants,
    this.slots,
    this.format, {
    this.photo = '',
    this.rating = 0,
    this.review = '',
    this.completed = 0,
    this.xp = 0,
    this.visible = true,
  });
  final String id, name, bio, format, photo, review;
  final Map<String, int> offers, wants;
  final List<String> slots;
  final double rating;
  final int completed, xp;
  final bool visible;
  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .where((s) => s.isNotEmpty)
      .map((s) => String.fromCharCode(s.runes.first))
      .join()
      .toUpperCase();
  Json toJson() => {
    'id': id,
    'name': name,
    'bio': bio,
    'offers': offers,
    'wants': wants,
    'slots': slots,
    'format': format,
    'photo': photo,
    'rating': rating,
    'review': review,
    'completed': completed,
    'xp': xp,
    'visible': visible,
  };
  factory Person.from(Json j) => Person(
    j['id'],
    j['name'],
    j['bio'],
    _skillLevels(j['offers']),
    _skillLevels(j['wants']),
    (j['slots'] as List? ?? [])
        .whereType<String>()
        .where(availability.contains)
        .toSet()
        .toList(),
    formats.contains(j['format']) ? j['format'] : formats.first,
    photo: j['photo'] ?? '',
    rating: (j['rating'] as num?)?.toDouble() ?? 0,
    review: j['review'] ?? '',
    completed: j['completed'] ?? 0,
    xp: j['xp'] ?? 0,
    visible: j['visible'] ?? true,
  );

  static Map<String, int> _skillLevels(Object? value) => {
    if (value is Map)
      for (final entry in value.entries)
        if (allSkills.contains(entry.key) && entry.value is int)
          entry.key as String: (entry.value as int).clamp(1, 5),
  };
}

class SkillMatch {
  SkillMatch(
    this.person,
    this.learn,
    this.teach,
    this.slots,
    this.aligned,
    this.score,
  );
  final Person person;
  final List<String> learn, teach, slots;
  final bool aligned;
  final int score;
  List<String> get reasons => [
    if (learn.isNotEmpty) 'You can learn ${learn.join(', ')}.',
    if (teach.isNotEmpty) 'You can teach ${teach.join(', ')}.',
    if (learn.isEmpty && teach.isEmpty) 'No shared skill goals yet.',
    if (slots.isNotEmpty) 'Shared availability: ${slots.join(', ')}.',
    if (aligned) 'You both prefer ${person.format.toLowerCase()}.',
  ];
}

List<SkillMatch> rankMatches(Person me, Iterable<Person> people) {
  final results = people.where((p) => p.id != me.id && p.visible).map((p) {
    final learn = me.wants.keys.where(p.offers.containsKey).toList();
    final teach = p.wants.keys.where(me.offers.containsKey).toList();
    final slots = me.slots.where(p.slots.contains).toList();
    final aligned = me.format == p.format;
    double proficiency(
      List<String> overlap,
      Map<String, int> offers,
      Map<String, int> wants,
    ) {
      if (overlap.isEmpty) return 0;
      return overlap
              .map((s) => (offers[s]! / wants[s]!).clamp(0, 1))
              .reduce((a, b) => a + b) /
          overlap.length;
    }

    final score =
        (learn.isEmpty ? 0 : 34) +
        (teach.isEmpty ? 0 : 26) +
        12 * proficiency(learn, p.offers, me.wants) +
        8 * proficiency(teach, me.offers, p.wants) +
        (slots.isEmpty ? 0 : 12) +
        (aligned ? 8 : 0);
    return SkillMatch(p, learn, teach, slots, aligned, score.round());
  }).toList();
  results.sort((a, b) {
    final score = b.score.compareTo(a.score);
    return score == 0 ? a.person.name.compareTo(b.person.name) : score;
  });
  return results;
}

class Exchange {
  Exchange({
    required this.id,
    required this.from,
    required this.to,
    required this.learn,
    required this.teach,
    required this.status,
    this.session,
    this.finished,
  });
  final String id, from, to, learn, teach, status;
  final DateTime? session, finished;
  bool get credit => teach.isEmpty;
  String partner(String uid) => from == uid ? to : from;
  Exchange change(String status, {DateTime? session, DateTime? finished}) =>
      Exchange(
        id: id,
        from: from,
        to: to,
        learn: learn,
        teach: teach,
        status: status,
        session: session ?? this.session,
        finished: finished ?? this.finished,
      );
  Json toJson() => {
    'id': id,
    'from': from,
    'to': to,
    'participants': [from, to],
    'learn': learn,
    'teach': teach,
    'status': status,
    'session': session?.toUtc().toIso8601String(),
    'finished': finished?.toUtc().toIso8601String(),
  };
  factory Exchange.from(Json j) => Exchange(
    id: j['id'],
    from: j['from'],
    to: j['to'],
    learn: j['learn'],
    teach: j['teach'],
    status: j['status'],
    session: DateTime.tryParse(j['session'] ?? '')?.toLocal(),
    finished: DateTime.tryParse(j['finished'] ?? '')?.toLocal(),
  );
}

class Note {
  Note(this.id, this.from, this.to, this.text, this.time);
  final String id, from, to, text;
  final DateTime time;
  Json toJson() => {
    'id': id,
    'from': from,
    'to': to,
    'participants': [from, to],
    'text': text,
    'time': time.toUtc().toIso8601String(),
  };
  factory Note.from(Json j) => Note(
    j['id'],
    j['from'],
    j['to'],
    j['text'],
    DateTime.parse(j['time']).toLocal(),
  );
}
