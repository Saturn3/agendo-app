import 'dart:convert';

import 'package:agendo_app/api.dart';
import 'package:agendo_app/format.dart';
import 'package:agendo_app/screens/agenda.dart';
import 'package:agendo_app/screens/login.dart';
import 'package:agendo_app/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> booking({String status = 'confirmed', String source = 'web'}) => {
      'id': 'b1',
      'start': '2030-01-15 15:00',
      'end': '2030-01-15 15:45',
      'service': {'id': 'primo-colloquio', 'name': 'Primo colloquio'},
      'mode': 'online',
      'mode_label': 'Online',
      'status': status,
      'status_label': status == 'confirmed' ? 'Confermata' : 'In attesa di pagamento',
      'client': {'name': 'Mario Rossi', 'email': 'mario@example.com', 'phone': '3331234567'},
      'price_cents': 0,
      'price_label': 'Gratuito',
      'payment_status': 'free',
      'payment_status_label': 'Gratuita',
      'source': source,
      'can_cancel': true,
      'can_mark_paid': false,
    };

void main() {
  setUpAll(() => initializeDateFormatting('it'));

  group('AgendoApi', () {
    test('invia il token e legge le prenotazioni', () async {
      late http.Request seen;
      final api = AgendoApi(
        baseUrl: 'https://agendoapp.it/',
        token: 'agd_x',
        client: MockClient((r) async {
          seen = r;
          return http.Response(jsonEncode({'bookings': [booking()], 'has_more': false}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      final r = await api.bookings(status: 'pending');
      expect(seen.headers['Authorization'], 'Bearer agd_x');
      expect(seen.url.toString(), 'https://agendoapp.it/api/v1/me/bookings?status=pending&page=1&limit=30');
      expect((r['bookings'] as List).length, 1);
    });

    test('trasforma gli errori in messaggi in italiano', () async {
      final api = AgendoApi(
        baseUrl: 'https://agendoapp.it',
        client: MockClient((_) async => http.Response(jsonEncode({'message': 'x', 'errors': {'start': ['Orario non disponibile.']}}), 422)),
      );
      expect(() => api.reschedule('b1', '2030-01-01 10:00'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Orario non disponibile.')));
      final unauth = AgendoApi(baseUrl: 'https://agendoapp.it', client: MockClient((_) async => http.Response('', 401)));
      expect(() => unauth.me(), throwsA(isA<ApiException>().having((e) => e.unauthorized, 'unauthorized', true)));
    });
  });

  test('formati delle date', () {
    expect(timeLabel('2030-01-15 15:00', '2030-01-15 15:45'), '15:00–15:45');
    expect(longDate('2030-01-15 15:00'), 'Martedì 15 gennaio 2030 alle 15:00');
    expect(dayLabel(DateTime.now()), 'Oggi');
  });

  testWidgets('la schermata di accesso chiede email e password o il token', (tester) async {
    await tester.pumpWidget(MaterialApp(home: LoginScreen(session: Session())));
    expect(find.text('Agendo'), findsOneWidget);
    await tester.tap(find.text('Accedi'));
    await tester.pump();
    expect(find.text('Inserisci email e password.'), findsOneWidget);
    await tester.tap(find.text('Token'));
    await tester.pump();
    expect(find.text('Token personale'), findsOneWidget);
  });

  testWidgets('la riga della prenotazione mostra cliente, servizio e provenienza', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BookingTile(booking: booking(source: 'mcp'), onTap: () {}))));
    expect(find.text('Mario Rossi'), findsOneWidget);
    expect(find.text('Primo colloquio · Online'), findsOneWidget);
    expect(find.text('Assistente AI'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
  });
}
