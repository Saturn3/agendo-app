import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// Stato dell'accesso: token salvato nel portachiavi del telefono.
class Session extends ChangeNotifier {
  Session({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  AgendoApi? api;
  Map<String, dynamic>? me;
  bool ready = false;

  bool get signedIn => api?.token != null && me != null;

  Future<void> restore() async {
    try {
      final token = await _storage.read(key: 'token');
      final base = await _storage.read(key: 'base_url') ?? AgendoApi.defaultBaseUrl;
      if (token != null) {
        api = AgendoApi(baseUrl: base, token: token);
        me = await api!.me();
      }
    } on ApiException catch (e) {
      // token revocato: si torna al login; senza rete si resta dentro con i dati da ricaricare
      if (e.unauthorized) {
        await _clear();
      } else if (api != null) {
        me = {'offline': true};
      }
    } catch (_) {
      await _clear();
    }
    ready = true;
    notifyListeners();
  }

  Future<void> signIn({required String baseUrl, String? email, String? password, String? token, String device = 'smartphone'}) async {
    final client = AgendoApi(baseUrl: baseUrl);
    client.token = token ?? await client.login(email!, password!, device);
    final profile = await client.me();
    await _storage.write(key: 'token', value: client.token);
    await _storage.write(key: 'base_url', value: baseUrl);
    api = client;
    me = profile;
    notifyListeners();
  }

  Future<void> refreshMe() async {
    if (api == null) return;
    me = await api!.me();
    notifyListeners();
  }

  Future<void> signOut({bool revoke = true}) async {
    if (revoke) {
      try {
        await api?.logout();
      } catch (_) {}
    }
    await _clear();
    notifyListeners();
  }

  Future<void> _clear() async {
    await _storage.delete(key: 'token');
    api = null;
    me = null;
  }
}
