import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import 'domain.dart';

abstract class DeviceStore {
  Future<Json?> read(String key);
  Future<void> write(String key, Json value);
}

class SqliteStore implements DeviceStore {
  SqliteStore(this.db);
  final Database db;
  static Future<SqliteStore> open() async => SqliteStore(
    await openDatabase(
      '${await getDatabasesPath()}/skill_exchange.db',
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE documents (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      ),
    ),
  );
  @override
  Future<Json?> read(String key) async {
    final rows = await db.query(
      'documents',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : jsonDecode(rows.single['value'] as String) as Json;
  }

  @override
  Future<void> write(String key, Json value) async {
    await db.insert('documents', {
      'key': key,
      'value': jsonEncode(value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

String randomId() {
  final random = Random.secure();
  return base64UrlEncode(
    List.generate(18, (_) => random.nextInt(256)),
  ).replaceAll('=', '');
}

class FirebaseGateway {
  static const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const bucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static bool get configured => project.isNotEmpty && apiKey.isNotEmpty;
  final http.Client _http = http.Client();
  String _token = '', _refresh = '';
  DateTime _expiry = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? _refreshing;
  String uid = '';
  bool get signedIn => uid.isNotEmpty;
  String get _documents =>
      'https://firestore.googleapis.com/v1/projects/$project/databases/(default)/documents';

  Future<dynamic> _request(
    String method,
    Uri uri, {
    Object? body,
    bool authenticated = false,
    String type = 'application/json',
    Map<String, String> headers = const {},
  }) async {
    if (authenticated) await _ensureToken();
    final request = http.Request(method, uri);
    request.headers['Content-Type'] = type;
    if (authenticated) {
      final scheme = uri.host == 'firebasestorage.googleapis.com'
          ? 'Firebase'
          : 'Bearer';
      request.headers['Authorization'] = '$scheme $_token';
    }
    request.headers.addAll(headers);
    if (body is Uint8List) {
      request.bodyBytes = body;
    } else if (body is String) {
      request.body = body;
    } else if (body != null) {
      request.body = jsonEncode(body);
    }
    final response = await _http
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    final payload = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final details = payload is Map ? payload['error'] : null;
      final code = details is Map ? details['message']?.toString() : null;
      throw StateError(switch (code) {
        'EMAIL_EXISTS' => 'An account already uses this email.',
        'INVALID_LOGIN_CREDENTIALS' ||
        'EMAIL_NOT_FOUND' ||
        'INVALID_PASSWORD' => 'Check your email and password.',
        'TOO_MANY_ATTEMPTS_TRY_LATER' => 'Too many attempts. Try again later.',
        _ => 'The online service returned an error (${response.statusCode}).',
      });
    }
    return payload;
  }

  void _applyAuth(Json payload) {
    uid = payload['localId'] ?? payload['user_id'];
    _token = payload['idToken'] ?? payload['id_token'];
    _refresh = payload['refreshToken'] ?? payload['refresh_token'];
    _expiry = DateTime.now().add(
      Duration(
        seconds:
            int.parse(
              (payload['expiresIn'] ?? payload['expires_in']).toString(),
            ) -
            60,
      ),
    );
  }

  Future<void> _ensureToken() async {
    if (DateTime.now().isBefore(_expiry)) return;
    if (_refreshing != null) return _refreshing!;
    final token = _refresh;
    if (token.isEmpty) throw StateError('Sign in to continue.');
    _refreshing = () async {
      final payload = await _request(
        'POST',
        Uri.https('securetoken.googleapis.com', '/v1/token', {'key': apiKey}),
        body:
            'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(token)}',
        type: 'application/x-www-form-urlencoded',
      );
      if (_refresh != token) throw StateError('This session has ended.');
      _applyAuth(payload as Json);
    }();
    try {
      await _refreshing;
    } finally {
      _refreshing = null;
    }
  }

  Future<void> authenticate(
    String email,
    String password, {
    required bool register,
  }) async {
    final action = register ? 'signUp' : 'signInWithPassword';
    final payload = await _request(
      'POST',
      Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:$action', {
        'key': apiKey,
      }),
      body: {'email': email, 'password': password, 'returnSecureToken': true},
    );
    _applyAuth(payload as Json);
  }

  Future<void> reset(String email) async {
    await _request(
      'POST',
      Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:sendOobCode', {
        'key': apiKey,
      }),
      body: {'email': email, 'requestType': 'PASSWORD_RESET'},
    );
  }

  void logout() {
    uid = '';
    _token = '';
    _refresh = '';
    _expiry = DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<Json?> get(String collection, String id) async {
    await _ensureToken();
    final response = await _http
        .get(
          Uri.parse('$_documents/$collection/$id'),
          headers: {'Authorization': 'Bearer $_token'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw StateError(
        'Could not load the online record (${response.statusCode}).',
      );
    }
    final json = jsonDecode(response.body) as Json;
    return _decodeFields(json['fields'] as Json);
  }

  Future<List<Json>> query(
    String collection, {
    String? participant,
    bool visible = false,
    String? subject,
  }) async {
    final response = await _request(
      'POST',
      Uri.parse('$_documents:runQuery'),
      authenticated: true,
      body: {
        'structuredQuery': {
          'from': [
            {'collectionId': collection},
          ],
          if (participant != null || visible || subject != null)
            'where': {
              'fieldFilter': {
                'field': {
                  'fieldPath': visible
                      ? 'visible'
                      : subject != null
                      ? 'subject'
                      : 'participants',
                },
                'op': participant != null ? 'ARRAY_CONTAINS' : 'EQUAL',
                'value': _encode(visible ? true : subject ?? participant),
              },
            },
        },
      },
    );
    return (response as List)
        .where((row) => row['document'] != null)
        .map((row) => _decodeFields(row['document']['fields'] as Json))
        .toList();
  }

  Future<void> put(
    String collection,
    String id,
    Json value, {
    String? expectedUpdateTime,
    bool merge = false,
    bool createOnly = false,
  }) async {
    await _request(
      'PATCH',
      Uri.parse('$_documents/$collection/$id').replace(
        queryParameters: {
          'currentDocument.updateTime': ?expectedUpdateTime,
          if (createOnly) 'currentDocument.exists': 'false',
          if (merge) 'updateMask.fieldPaths': value.keys.toList(),
        },
      ),
      authenticated: true,
      body: {'fields': value.map((k, v) => MapEntry(k, _encode(v)))},
    );
  }

  Future<void> unsendMessage(String id) async {
    await _request(
      'DELETE',
      Uri.parse('$_documents/messages/$id'),
      authenticated: true,
    );
  }

  Future<void> transition(Exchange previous, Exchange next) async {
    final doc =
        await _request(
              'GET',
              Uri.parse('$_documents/exchanges/${previous.id}'),
              authenticated: true,
            )
            as Json;
    final current = _decodeFields(doc['fields'] as Json);
    final expected = previous.toJson();
    if (current['status'] != expected['status'] ||
        current['session'] != expected['session']) {
      throw StateError('This exchange changed. Refresh and try again.');
    }
    await put(
      'exchanges',
      previous.id,
      next.toJson(),
      expectedUpdateTime: doc['updateTime'] as String,
    );
  }

  Future<String> uploadPhoto(Uint8List bytes, String mimeType) async {
    if (bucket.isEmpty) {
      throw StateError('Firebase Storage is unavailable for this build.');
    }
    final path = 'avatars/$uid';
    final boundary = randomId();
    final data = BytesBuilder()
      ..add(
        utf8.encode(
          '--$boundary\r\nContent-Type: application/json; charset=utf-8\r\n\r\n'
          '${jsonEncode({'name': path, 'contentType': mimeType})}\r\n'
          '--$boundary\r\nContent-Type: $mimeType\r\n\r\n',
        ),
      )
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    await _request(
      'POST',
      Uri.https('firebasestorage.googleapis.com', '/v0/b/$bucket/o', {
        'name': path,
      }),
      body: data.takeBytes(),
      authenticated: true,
      type: 'multipart/related; boundary=$boundary',
      headers: {'X-Goog-Upload-Protocol': 'multipart'},
    );
    return 'storage:$path';
  }

  Future<Uint8List?> photo(String locator) async {
    if (locator.isEmpty) return null;
    if (!locator.startsWith('storage:')) return base64Decode(locator);
    await _ensureToken();
    final path = Uri.encodeComponent(locator.substring(8));
    final response = await _http
        .get(
          Uri.parse(
            'https://firebasestorage.googleapis.com/v0/b/$bucket/o/$path?alt=media',
          ),
          headers: {'Authorization': 'Firebase $_token'},
        )
        .timeout(const Duration(seconds: 12));
    return response.statusCode == 200 ? response.bodyBytes : null;
  }

  Future<String> authorization() async {
    await _ensureToken();
    return 'Bearer $_token';
  }

  static Json _encode(Object? value) => switch (value) {
    null => {'nullValue': null},
    final bool v => {'booleanValue': v},
    final int v => {'integerValue': v.toString()},
    final double v => {'doubleValue': v},
    final String v => {'stringValue': v},
    final List v => {
      'arrayValue': {'values': v.map(_encode).toList()},
    },
    final Map v => {
      'mapValue': {'fields': v.map((k, val) => MapEntry(k, _encode(val)))},
    },
    _ => throw ArgumentError.value(value),
  };

  static Json _decodeFields(Json fields) =>
      fields.map((k, v) => MapEntry(k, _decode(v as Json)));

  static Object? _decode(Json value) {
    final entry = value.entries.single;
    return switch (entry.key) {
      'integerValue' => int.parse(entry.value.toString()),
      'mapValue' => _decodeFields(
        (entry.value['fields'] ?? <String, dynamic>{}) as Json,
      ),
      'arrayValue' =>
        ((entry.value['values'] ?? []) as List)
            .map((v) => _decode(v as Json))
            .toList(),
      _ => entry.value,
    };
  }
}
