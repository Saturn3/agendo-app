import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Errore restituito dall'API di Agendo, con il messaggio già in italiano.
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.data = const {}});

  final String message;
  final int status;
  final Map<String, dynamic> data;

  bool get unauthorized => status == 401;

  @override
  String toString() => message;
}

/// Client dell'API REST di Agendo (https://agendoapp.it/sviluppatori).
class AgendoApi {
  AgendoApi({required this.baseUrl, this.token, http.Client? client}) : _http = client ?? http.Client();

  static const defaultBaseUrl = 'https://agendoapp.it';

  final String baseUrl;
  String? token;
  final http.Client _http;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$base/api/v1$path').replace(queryParameters: query == null || query.isEmpty ? null : query);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final req = http.Request(method, _uri(path, query))..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 25)));
    } on SocketException {
      throw ApiException('Connessione assente: controlla la rete e riprova.');
    } on TimeoutException {
      throw ApiException('Il server non risponde: riprova tra poco.');
    } on http.ClientException {
      throw ApiException('Connessione non riuscita: riprova.');
    }
    Map<String, dynamic> data = {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) data = decoded;
      } on FormatException {
        data = {};
      }
    }
    if (res.statusCode >= 400) {
      var msg = data['message']?.toString();
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) msg = first.first.toString();
      }
      msg ??= switch (res.statusCode) {
        401 => 'Sessione scaduta: accedi di nuovo.',
        403 => 'Operazione non consentita: controlla l\'abbonamento.',
        404 => 'Elemento non trovato.',
        429 => 'Troppe richieste: attendi un minuto.',
        _ => 'Errore del server (${res.statusCode}).',
      };
      throw ApiException(msg, status: res.statusCode, data: data);
    }
    return data;
  }

  // accesso
  Future<String> login(String email, String password, String device) async {
    final r = await _send('POST', '/auth/token', body: {'email': email, 'password': password, 'device_name': device});
    return r['token'] as String;
  }

  Future<void> logout() => _send('DELETE', '/auth/token');

  // professionista
  Future<Map<String, dynamic>> me() => _send('GET', '/me');
  Future<Map<String, dynamic>> dashboard() => _send('GET', '/me/dashboard');

  Future<Map<String, dynamic>> bookings({String status = 'upcoming', int page = 1, String? q}) =>
      _send('GET', '/me/bookings', query: {'status': status, 'page': '$page', 'limit': '30', if (q != null && q.isNotEmpty) 'q': q});

  /// Prenotazioni che occupano l'agenda tra due date (vista a calendario).
  Future<List<Map<String, dynamic>>> calendar(String from, String to) async =>
      ((await _send('GET', '/me/bookings', query: {'status': 'calendar', 'from': from, 'to': to, 'limit': '500'}))['bookings'] as List? ?? [])
          .cast<Map<String, dynamic>>();

  Future<Map<String, dynamic>> booking(String id) => _send('GET', '/me/bookings/$id');
  Future<Map<String, dynamic>> cancel(String id) => _send('POST', '/me/bookings/$id/cancel');
  Future<Map<String, dynamic>> markPaid(String id) => _send('POST', '/me/bookings/$id/paid');
  Future<Map<String, dynamic>> saveNotes(String id, String notes) => _send('PATCH', '/me/bookings/$id', body: {'admin_notes': notes});
  Future<Map<String, dynamic>> reschedule(String id, String start) => _send('POST', '/me/bookings/$id/reschedule', body: {'start': start});

  Future<List<String>> slots(String service, String date, {String? ignore}) async {
    final r = await _send('GET', '/me/slots', query: {'service': service, 'date': date, 'ignore': ?ignore});
    return (r['times'] as List? ?? []).map((e) => e.toString()).toList();
  }

  Future<List<Map<String, dynamic>>> services() async =>
      ((await _send('GET', '/me/services'))['services'] as List? ?? []).cast<Map<String, dynamic>>();

  Future<Map<String, dynamic>> setServiceActive(String id, bool active) =>
      _send('PATCH', '/me/services/$id', body: {'is_active': active});

  Future<List<Map<String, dynamic>>> closures() async =>
      ((await _send('GET', '/me/closures'))['closures'] as List? ?? []).cast<Map<String, dynamic>>();

  Future<Map<String, dynamic>> addClosure(String from, String to, String note) =>
      _send('POST', '/me/closures', body: {'date_from': from, 'date_to': to, if (note.isNotEmpty) 'note': note});

  Future<Map<String, dynamic>> removeClosure(int id) => _send('DELETE', '/me/closures/$id');
}
