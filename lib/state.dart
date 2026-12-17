import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'assistant.dart';
import 'data.dart';
import 'demo.dart';
import 'domain.dart';

const demoEmail = 'demo@skillexchange.app';
const demoPassword = 'SkillDemo2026';

class ExchangeState extends ChangeNotifier {
  ExchangeState(this.store, {DateTime Function()? clock})
    : now = clock ?? DateTime.now;
  final DeviceStore store;
  final DateTime Function() now;
  final FirebaseGateway cloud = FirebaseGateway();
  Person? member;
  List<Person> people = [];
  List<Exchange> exchanges = [];
  List<Note> notes = [];
  List<Json> assistant = [];
  List<Json> submittedReviews = [];
  int goal = 1;
  ThemeMode theme = ThemeMode.system;
  bool notifications = true;
  bool onboardingSeen = false;
  bool busy = false;
  bool syncing = false;
  bool offline = false;
  String? error;
  Timer? _poll;
  int _recordsRevision = 0;
  final _photos = <String, Future<Uint8List?>>{};
  bool get online => cloud.signedIn;
  bool get aiConnected =>
      online && Uri.tryParse(assistantEndpoint)?.scheme == 'https';
  Person get me => member!;
  String get uid => me.id;
  Person? person(String id) => people.where((p) => p.id == id).firstOrNull;
  List<SkillMatch> get matches => rankMatches(me, people);
  List<Exchange> get finished =>
      exchanges.where((e) => e.status == 'completed').toList();
  int get xp => finished.length * 50;
  int get level => 1 + xp ~/ 150;
  int get credits =>
      finished.where((e) => !e.credit || e.to == uid).length * 2 -
      exchanges
              .where((e) => e.credit && e.from == uid && e.status != 'rejected')
              .length *
          2;
  DateTime _day(DateTime date) => DateTime.utc(date.year, date.month, date.day);
  Set<DateTime> get learningDays => finished
      .where((e) => e.finished != null)
      .map((e) => _day(e.finished!))
      .toSet();
  int get todayCount => finished
      .where((e) => e.finished != null && _day(e.finished!) == _day(now()))
      .length;
  int get streak {
    var date = _day(now());
    if (!learningDays.contains(date)) {
      date = date.subtract(const Duration(days: 1));
    }
    var count = 0;
    while (learningDays.contains(date)) {
      count++;
      date = date.subtract(const Duration(days: 1));
    }
    return count;
  }

  Future<void> restore() async {
    final prefs = await store.read('preferences') ?? {};
    theme = ThemeMode.values.byName(prefs['theme'] ?? 'system');
    notifications = prefs['notifications'] ?? true;
    onboardingSeen = prefs['onboarding'] ?? false;
    final local = (await store.read('session'))?['local'] as String?;
    if (local != null) await _openLocal(local);
  }

  Future<void> preferences({
    ThemeMode? appearance,
    bool? reminders,
    bool? onboarding,
  }) async {
    theme = appearance ?? theme;
    notifications = reminders ?? notifications;
    onboardingSeen = onboarding ?? onboardingSeen;
    notifyListeners();
    await store.write('preferences', {
      'theme': theme.name,
      'notifications': notifications,
      'onboarding': onboardingSeen,
    });
  }

  Future<bool> run(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = e is StateError
          ? e.message
          : e is TimeoutException || e is http.ClientException
          ? 'Connection unavailable. Check your network and try again.'
          : 'Unable to finish this action. Please try again.';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _openLocal(String id, {Person? profile}) async {
    final saved = await store.read('account:$id');
    if (saved == null && profile == null) return;
    final current = saved == null ? profile! : Person.from(saved['profile']);
    final activity = saved ?? demoActivity(id, now());
    member = current;
    people = demoPeople;
    _loadActivity(activity);
    if (saved == null) await _save();
    await store.write('session', {'local': id});
  }

  void _loadActivity(Json value) {
    exchanges = (value['exchanges'] as List? ?? [])
        .map((j) => Exchange.from(j as Json))
        .toList();
    notes = (value['notes'] as List? ?? [])
        .map((j) => Note.from(j as Json))
        .toList();
    assistant = (value['assistant'] as List? ?? []).cast<Json>().toList();
    submittedReviews = (value['reviews'] as List? ?? []).cast<Json>().toList();
    goal = value['goal'] ?? 1;
  }

  Future<void> _save() async {
    await store.write(online ? 'cloud:$uid' : 'account:$uid', {
      'profile': me.toJson(),
      'people': people.map((p) => p.toJson()).toList(),
      'exchanges': exchanges.map((e) => e.toJson()).toList(),
      'notes': notes.map((n) => n.toJson()).toList(),
      'assistant': assistant,
      'reviews': submittedReviews,
      'goal': goal,
    });
  }

  Future<void> enterDemo() =>
      _openLocal('demo', profile: demoPerson('demo', 'Alex Morgan'));

  static String _digest(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var digest = hmac.convert([...utf8.encode(salt), 0, 0, 0, 1]).bytes;
    final result = digest.toList();
    for (var round = 1; round < 12000; round++) {
      digest = hmac.convert(digest).bytes;
      for (var i = 0; i < result.length; i++) {
        result[i] ^= digest[i];
      }
    }
    return base64Encode(result);
  }

  Future<String?> authenticate(
    String email,
    String password, {
    String? name,
    bool useCloud = false,
  }) async {
    if (useCloud) {
      await cloud.authenticate(email, password, register: name != null);
      try {
        final cached = await store.read('cloud:${cloud.uid}');
        Json? remote;
        try {
          remote = await cloud.get('profiles', cloud.uid);
        } catch (_) {
          if (cached == null) rethrow;
        }
        final profile = remote ?? cached?['profile'];
        final user = profile == null
            ? Person(
                cloud.uid,
                name ?? email.split('@').first,
                '',
                {},
                {},
                [],
                formats.first,
              )
            : Person.from(profile);
        if (profile == null) {
          await cloud.put('profiles', user.id, user.toJson());
        }
        member = user;
        _loadActivity(cached ?? {});
        people = (cached?['people'] as List? ?? [])
            .map((p) => Person.from(p as Json))
            .toList();
        await refresh();
        _poll?.cancel();
        _poll = Timer.periodic(
          const Duration(seconds: 12),
          (_) => unawaited(refresh()),
        );
      } catch (_) {
        cloud.logout();
        member = null;
        rethrow;
      }
      return null;
    }
    if (email == demoEmail && password == demoPassword && name == null) {
      await enterDemo();
      return null;
    }
    final key = 'login:$email';
    final saved = await store.read(key);
    if (name != null) {
      if (saved != null || email == demoEmail) {
        throw StateError('An account already uses this email.');
      }
      final id = randomId();
      final salt = randomId();
      final recovery = randomId();
      await store.write(key, {
        'id': id,
        'salt': salt,
        'password': _digest(password, salt),
        'recovery': _digest(recovery, salt),
      });
      await _openLocal(id, profile: demoPerson(id, name));
      return recovery;
    }
    if (saved == null ||
        saved['password'] != _digest(password, saved['salt'])) {
      throw StateError('Check your email and password.');
    }
    await _openLocal(saved['id']);
    return null;
  }

  Future<void> resetPassword(
    String email, {
    bool useCloud = false,
    String? recovery,
    String? newPassword,
  }) async {
    if (useCloud) return cloud.reset(email);
    final key = 'login:$email';
    final value = await store.read(key);
    if (value == null ||
        recovery == null ||
        value['recovery'] != _digest(recovery, value['salt'])) {
      throw StateError('Check your email and recovery code.');
    }
    await store.write(key, {
      ...value,
      'password': _digest(newPassword!, value['salt']),
    });
  }

  Future<void> signOut() async {
    _poll?.cancel();
    cloud.logout();
    await store.write('session', {});
    member = null;
    people = [];
    _loadActivity({});
    _photos.clear();
    offline = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!online || syncing) return;
    final id = uid;
    final revision = _recordsRevision;
    syncing = true;
    notifyListeners();
    try {
      final rows = await Future.wait([
        cloud.query('profiles', visible: true),
        cloud.query('exchanges', participant: id),
        cloud.query('messages', participant: id),
      ]);
      if (member?.id != id || revision != _recordsRevision) return;
      final partners = <String>{};
      final updatedExchanges = rows[1].map(Exchange.from).toList();
      final updatedNotes = rows[2]
          .where(
            (row) =>
                row[row['from'] == id
                    ? 'hiddenFromSender'
                    : 'hiddenFromRecipient'] !=
                true,
          )
          .map(Note.from)
          .toList();
      for (final e in updatedExchanges) {
        partners.add(e.partner(id));
      }
      for (final n in updatedNotes) {
        partners.add(n.from == id ? n.to : n.from);
      }
      final users = rows.first
          .map(Person.from)
          .where((p) => p.id != id)
          .toList();
      for (final partner in partners.difference(
        users.map((p) => p.id).toSet(),
      )) {
        final profile = await cloud.get('profiles', partner);
        if (profile != null) {
          users.add(Person.from({...profile, 'visible': false}));
        }
      }
      if (member?.id != id || revision != _recordsRevision) return;
      people = users;
      exchanges = updatedExchanges;
      notes = updatedNotes;
      offline = false;
      await _save();
      final completed = finished.length;
      if (member?.id == id &&
          revision == _recordsRevision &&
          me.completed != completed) {
        final stats = {'completed': completed, 'xp': completed * 50};
        await cloud.put('profiles', id, stats, merge: true);
        if (member?.id == id) member = Person.from({...me.toJson(), ...stats});
      }
    } catch (_) {
      if (member?.id == id) offline = true;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> updateProfile(
    Person profile, {
    Uint8List? photo,
    String? mimeType,
  }) async {
    var locator = profile.photo;
    if (photo != null) {
      locator = online
          ? await cloud.uploadPhoto(photo, mimeType ?? 'image/jpeg')
          : base64Encode(photo);
    }
    final updated = Person.from({...profile.toJson(), 'photo': locator});
    if (online) await cloud.put('profiles', uid, updated.toJson());
    if (photo != null && locator.isNotEmpty) {
      _photos[locator] = Future.value(photo);
    }
    member = updated;
    await _save();
  }

  Future<Uint8List?> photo(String locator) =>
      _photos.putIfAbsent(locator, () => cloud.photo(locator));

  Future<void> request(Person partner, String learn, String teach) async {
    if (partner.id == uid ||
        !partner.offers.containsKey(learn) ||
        (teach.isNotEmpty && !me.offers.containsKey(teach))) {
      throw StateError('Choose skills from both profiles.');
    }
    if (teach.isEmpty && credits < 2) {
      throw StateError('You need 2 skill credits to book this exchange.');
    }
    if (exchanges.any(
      (e) =>
          e.from == uid &&
          e.to == partner.id &&
          e.learn == learn &&
          (e.status == 'pending' || e.status == 'accepted'),
    )) {
      throw StateError('You already have an active request for this skill.');
    }
    final exchange = Exchange(
      id: randomId(),
      from: uid,
      to: partner.id,
      learn: learn,
      teach: teach,
      status: 'pending',
    );
    if (online) await cloud.put('exchanges', exchange.id, exchange.toJson());
    _recordsRevision++;
    exchanges = [...exchanges, exchange];
    await _save();
  }

  Future<void> updateExchange(
    Exchange previous,
    String action, {
    DateTime? session,
  }) async {
    previous =
        exchanges.where((e) => e.id == previous.id).firstOrNull ?? previous;
    final active = previous.status == 'accepted';
    final incoming = previous.to == uid;
    final valid = switch (action) {
      'accepted' => previous.status == 'pending' && (incoming || !online),
      'rejected' => previous.status == 'pending',
      'schedule' => active && session != null && session.isAfter(now()),
      'completed' =>
        active &&
            previous.session != null &&
            (!online || !previous.session!.isAfter(now())),
      _ => false,
    };
    if (!valid) {
      throw StateError('That action is unavailable for this exchange.');
    }
    final next = previous.change(
      action == 'schedule' ? 'accepted' : action,
      session: session,
      finished: action == 'completed' ? now() : null,
    );
    if (online) await cloud.transition(previous, next);
    _recordsRevision++;
    exchanges = exchanges.map((e) => e.id == next.id ? next : e).toList();
    await _save();
  }

  Future<void> send(String partner, String message) async {
    final clean = message.trim();
    if (clean.isEmpty || clean.length > 2000) {
      throw StateError('Enter a message of 1–2,000 characters.');
    }
    final note = Note(randomId(), uid, partner, clean, now());
    if (online) await cloud.put('messages', note.id, note.toJson());
    _recordsRevision++;
    notes = [...notes, note];
    await _save();
  }

  Future<void> removeMessage(Note note, {required bool everyone}) async {
    final owner = uid;
    final sent = note.from == owner;
    if ((!sent && note.to != owner) || (everyone && !sent)) {
      throw StateError('You cannot remove this message.');
    }
    if (online) {
      if (everyone) {
        await cloud.unsendMessage(note.id);
      } else {
        await cloud.put('messages', note.id, {
          sent ? 'hiddenFromSender' : 'hiddenFromRecipient': true,
        }, merge: true);
      }
    }
    if (member?.id != owner) return;
    _recordsRevision++;
    notes = notes.where((n) => n.id != note.id).toList();
    await _save();
  }

  Future<void> dailyGoal(int value) async {
    goal = value.clamp(1, 5);
    await _save();
  }

  bool hasReviewed(Exchange exchange) =>
      submittedReviews.any((review) => review['exchange'] == exchange.id);

  Future<List<Json>> reviewsFor(String personId) async {
    if (online) return cloud.query('reviews', subject: personId);
    return submittedReviews
        .where((review) => review['subject'] == personId)
        .toList();
  }

  Future<void> submitReview(
    Exchange exchange,
    int stars,
    String comment,
  ) async {
    if (!finished.any((e) => e.id == exchange.id) || hasReviewed(exchange)) {
      throw StateError('You can review a partner once per completed exchange.');
    }
    if (stars < 1 ||
        stars > 5 ||
        comment.trim().isEmpty ||
        comment.length > 500) {
      throw StateError(
        'Choose a rating and enter a review of up to 500 characters.',
      );
    }
    final id = '${exchange.id}_$uid';
    final review = <String, dynamic>{
      'id': id,
      'exchange': exchange.id,
      'author': uid,
      'subject': exchange.partner(uid),
      'stars': stars,
      'text': comment.trim(),
    };
    if (online) await cloud.put('reviews', id, review, createOnly: true);
    submittedReviews = [...submittedReviews, review];
    await _save();
  }

  Future<void> ask(String prompt) async {
    var answer = offlineAnswer(prompt, me);
    var source = 'Offline guide';
    if (aiConnected) {
      try {
        final response = await http
            .post(
              Uri.parse(assistantEndpoint),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': await cloud.authorization(),
              },
              body: jsonEncode({
                'prompt': prompt,
                'skills': me.wants,
                'format': me.format,
                'history': assistant.reversed
                    .take(6)
                    .toList()
                    .reversed
                    .toList(),
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final candidate = (jsonDecode(response.body) as Json)['answer'];
          if (candidate is String && candidate.trim().isNotEmpty) {
            answer = candidate;
            source = 'Connected assistant';
          }
        }
      } catch (_) {
        // The offline answer is available even when the endpoint is unreachable.
      }
    }
    assistant = [
      ...assistant,
      {'prompt': prompt, 'answer': answer, 'source': source},
    ];
    await _save();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }
}
