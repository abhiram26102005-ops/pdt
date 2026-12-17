import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skill_exchange_ai/assistant.dart';
import 'package:skill_exchange_ai/data.dart';
import 'package:skill_exchange_ai/demo.dart';
import 'package:skill_exchange_ai/domain.dart';
import 'package:skill_exchange_ai/main.dart';
import 'package:skill_exchange_ai/state.dart';

class MemoryStore implements DeviceStore {
  final documents = <String, Json>{};
  @override
  Future<Json?> read(String key) async => documents[key];
  @override
  Future<void> write(String key, Json value) async {
    documents[key] = value;
  }
}

void main() {
  final now = DateTime(2026, 12, 11, 9);

  test(
    'matching ranks reciprocal skills, proficiency and shared availability',
    () {
      final me = demoPerson('me', 'Alex Morgan');
      final results = rankMatches(me, demoPeople);
      expect(results, hasLength(22));
      expect(results.first.person.name, 'Maya Chen');
      expect(results.first.score, 100);
      expect(results.first.reasons, contains('You can learn Graphic Design.'));
      final limited = Person(
        'limited',
        'Limited',
        '',
        {'Graphic Design': 1},
        {'Python': 5},
        [],
        formats.first,
      );
      expect(
        rankMatches(me, [limited]).single.score,
        lessThan(results.first.score),
      );
    },
  );

  test(
    'only sent messages can be unsent and removals survive restart',
    () async {
      final store = MemoryStore();
      final state = ExchangeState(store);
      await state.enterDemo();
      final received = state.notes.firstWhere((note) => note.to == state.uid);
      await expectLater(
        state.removeMessage(received, everyone: true),
        throwsStateError,
      );
      await state.removeMessage(received, everyone: false);
      await state.send(received.from, 'temporary');
      final sent = state.notes.last;
      await state.removeMessage(sent, everyone: true);
      final restored = ExchangeState(store);
      await restored.restore();
      expect(
        restored.notes.where((n) => n.id == sent.id || n.id == received.id),
        isEmpty,
      );
    },
  );

  test('demo exchange progression and credits survive restart', () async {
    final store = MemoryStore();
    final state = ExchangeState(store, clock: () => now);
    await state.enterDemo();
    expect(state.credits, 2);
    final incoming = state.exchanges.singleWhere((e) => e.status == 'pending');
    await state.updateExchange(incoming, 'accepted');
    await state.updateExchange(
      incoming,
      'schedule',
      session: now.add(const Duration(days: 1)),
    );
    await state.updateExchange(incoming, 'completed');
    expect(state.todayCount, 1);
    expect(state.streak, 2);
    expect(state.credits, 4);
    await expectLater(
      state.updateExchange(incoming, 'completed'),
      throwsStateError,
    );
    await state.request(demoPeople[2], 'Figma', '');
    expect(state.credits, 2);
    final reserved = state.exchanges.last;
    await state.updateExchange(reserved, 'rejected');
    expect(state.credits, 4);
    await state.send('fiction-0', 'I have the notes ready.');
    final completed = state.finished.singleWhere(
      (exchange) => exchange.id == incoming.id,
    );
    await state.submitReview(
      completed,
      5,
      'We got through the whole practice session.',
    );
    await expectLater(
      state.submitReview(completed, 4, 'A second review.'),
      throwsStateError,
    );
    await state.ask('Make a Python roadmap');
    await state.dailyGoal(3);
    final restored = ExchangeState(store, clock: () => now);
    await restored.restore();
    expect(restored.notes.last.text, 'I have the notes ready.');
    expect(
      restored.assistant.single['answer'],
      contains('functions and lists'),
    );
    expect(restored.goal, 3);
    expect(restored.xp, 100);
    expect((await restored.reviewsFor('fiction-1')).single['stars'], 5);
    state.dispose();
    restored.dispose();
  });

  test(
    'local credentials can be recovered using the registration code',
    () async {
      final store = MemoryStore();
      final state = ExchangeState(store, clock: () => now);
      const email = 'learner@example.test';
      final code = await state.authenticate(
        email,
        'testPassword123',
        name: 'A Learner',
      );
      expect(code, isNotEmpty);
      await state.signOut();
      await expectLater(
        state.authenticate(email, 'incorrect'),
        throwsStateError,
      );
      await state.resetPassword(
        email,
        recovery: code,
        newPassword: 'replacementPass',
      );
      await state.authenticate(email, 'replacementPass');
      expect(state.me.name, 'A Learner');
      expect(
        store.documents['login:$email']!['password'],
        isNot('replacementPass'),
      );
      state.dispose();
    },
  );

  test('offline assistant gives different exercises for different goals', () {
    final person = demoPerson('demo', 'Alex');
    expect(
      offlineAnswer('Interview about Flutter', person),
      contains('state and navigation'),
    );
    expect(
      offlineAnswer('Spanish practice questions', person),
      contains('pronunciation'),
    );
    expect(offlineAnswer('Daily learning task', person), contains('15 min'));
    expect(offlineAnswer('Suggest skills', person), contains('Figma'));
  });

  testWidgets('offline entry, navigation, search and assistant interaction', (
    tester,
  ) async {
    final state = ExchangeState(MemoryStore(), clock: () => now);
    await tester.pumpWidget(SkillApp(state));
    await tester.ensureVisible(find.text('Explore offline demo'));
    await tester.tap(find.text('Explore offline demo'));
    await tester.pumpAndSettle();
    expect(find.text('Hi, Alex!'), findsOneWidget);
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Maya');
    await tester.pumpAndSettle();
    expect(find.text('1 partner'), findsOneWidget);
    await tester.tap(find.text('Maya Chen'));
    await tester.pumpAndSettle();
    expect(find.text('Why you matched'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI Assistant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build a roadmap'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Graphic Design roadmap'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
