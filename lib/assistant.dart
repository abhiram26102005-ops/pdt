import 'domain.dart';

const assistantEndpoint = String.fromEnvironment('AI_ASSISTANT_URL');

String offlineAnswer(String prompt, Person person) {
  final request = prompt.toLowerCase();
  final skill =
      allSkills.where((s) => request.contains(s.toLowerCase())).firstOrNull ??
      person.wants.keys.firstOrNull ??
      person.offers.keys.firstOrNull ??
      'a new skill';
  final topics = <String, List<String>>{
    'Python': [
      'variables and control flow',
      'functions and lists',
      'a command-line habit tracker',
    ],
    'Graphic Design': [
      'hierarchy, alignment, and contrast',
      'type scales and color palettes',
      'a one-page event poster',
    ],
    'Spanish': [
      'greetings and pronunciation',
      'present-tense verbs and common questions',
      'a two-minute conversation about your routine',
    ],
    'Flutter': [
      'widgets and layout constraints',
      'state and navigation',
      'a skill tracker with two screens',
    ],
    'Figma': [
      'frames and auto layout',
      'components and variants',
      'a clickable mobile onboarding flow',
    ],
    'Public Speaking': [
      'audience, purpose, and structure',
      'pacing and signposting',
      'a recorded three-minute talk',
    ],
    'Machine Learning': [
      'features and train/test splits',
      'baseline models and evaluation',
      'a small classification experiment',
    ],
    'React': [
      'components and JSX',
      'state, effects, and forms',
      'a searchable directory',
    ],
    'Guitar': [
      'open chords and tuning',
      'strumming and clean transitions',
      'a complete song at a steady tempo',
    ],
    'SEO': [
      'search intent and page titles',
      'internal links and crawlability',
      'a three-page site audit',
    ],
    'Video Editing': [
      'cuts and shot continuity',
      'pacing, sound, and transitions',
      'a 30-second edited sequence',
    ],
    'Mathematics': [
      'worked examples and definitions',
      'multi-step problems and error checks',
      'a written solution with a second method',
    ],
  };
  final parts =
      topics[skill] ??
      [
        'core concepts in $skill',
        'common techniques and mistakes',
        'a small $skill project that you can explain to a partner',
      ];
  final target = person.wants[skill] ?? 2;
  final practice = switch (person.format) {
    'Project-based' => 'Save a small artifact you can show a partner.',
    'Conversation' =>
      'Explain what you learned aloud and ask one follow-up question.',
    'Structured lessons' =>
      'Write a checklist and tick off each step after practicing.',
    _ => 'Work from an example, then repeat the exercise without it.',
  };
  if (request.contains('interview')) {
    return '$skill interview practice\n\n1. Explain ${parts[0]} in plain language.\n2. Walk through a mistake you made while practicing ${parts[1]} and how you fixed it.\n3. Present ${parts[2]}. Describe your choices and what you would change.\n\nRecord a 90-second response and practice one follow-up question.';
  }
  if (request.contains('question') || request.contains('quiz')) {
    return '$skill practice questions\n\n1. Explain ${parts[0]} in your own words.\n2. Demonstrate one technique from ${parts[1]} and describe a common mistake.\n3. What would you check first to assess ${parts[2]}?\n\nTry answering before referring to your notes.';
  }
  if (request.contains('suggest') ||
      request.contains('recommend') ||
      request.contains('interest')) {
    final learning = person.wants.keys.toSet();
    final related = catalog.values
        .where((group) => group.any(learning.contains))
        .expand((g) => g)
        .where((s) => !learning.contains(s) && !person.offers.containsKey(s))
        .take(3)
        .toList();
    final suggested = related.isEmpty
        ? {skill, 'Public Speaking', 'Project Management'}.join(', ')
        : related.join(', ');
    return 'Explore $suggested alongside $skill. Start with one 20-minute introduction, then choose the topic you can apply in a small project. Look for a partner with availability on ${person.slots.isEmpty ? 'a day you can set aside' : person.slots.first.toLowerCase()}.';
  }
  if (request.contains('daily') ||
      request.contains('today') ||
      request.contains('task')) {
    return 'Today’s $skill practice\n\n5 min · Recall what you know about ${parts[0]}.\n15 min · Work through one example of ${parts[1]}.\n5 min · Write down what surprised you and one question for a partner.\n\n$practice';
  }
  if (request.contains('roadmap') ||
      request.contains('plan') ||
      request.contains('learn') ||
      request.contains(skill.toLowerCase())) {
    return '$skill roadmap · Target level $target/5\n\nWeek 1 · Practice ${parts[0]}.\nWeek 2 · Work through ${parts[1]}.\nWeek 3 · Build ${parts[2]}.\nWeek 4 · Get peer feedback and repeat your weakest exercise.\n\n$practice';
  }
  return 'I can help you work on $skill. Ask for a roadmap, today’s tasks, practice questions, interview prep, or related skills. You can include a skill name to change the topic.';
}
