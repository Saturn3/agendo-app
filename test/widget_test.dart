import 'dart:convert';

import 'package:agendo_app/api.dart';
import 'package:agendo_app/format.dart';
import 'package:agendo_app/screens/agenda.dart';
import 'package:agendo_app/screens/calendar.dart';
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

  test('servizi a giornata intera', () {
    final b = {...booking(), 'start': '2030-01-15 00:00', 'end': '2030-01-16 00:00', 'all_day': true, 'service': {'id': 'campus', 'name': 'Campus', 'color': '#B5654A'}};
    expect(bookingTime(b), 'Giornata intera');
    expect(whenLong(b), 'Martedì 15 gennaio 2030, giornata intera');
    expect(serviceColor(b), const Color(0xFFB5654A));
    final m = {...b, 'end': '2030-01-18 00:00', 'days': 3};
    expect(bookingTime(m), '3 giornate intere fino al 17 gennaio');
    expect(whenLong(m), 'Martedì 15 gennaio 2030, 3 giornate intere fino al 17 gennaio');
    expect(bookingDates(m), ['2030-01-15', '2030-01-16', '2030-01-17']);
    expect(bookingDates(booking()), ['2030-01-15']);
    expect(bookingTime(booking()), '15:00–15:45');
  });

  testWidgets('il calendario mostra i giorni del mese e gli appuntamenti del giorno scelto', (tester) async {
    final now = DateTime.now();
    final d = ymd(DateTime(now.year, now.month, now.day));
    final seen = <Uri>[];
    final session = Session()
      ..api = AgendoApi(
        baseUrl: 'https://agendoapp.it',
        token: 'agd_x',
        client: MockClient((r) async {
          seen.add(r.url);
          final body = r.url.path.endsWith('/me/closures')
              ? {'closures': []}
              : {
                  'bookings': [
                    {...booking(), 'start': '$d 10:00', 'end': '$d 11:00'},
                    {...booking(), 'id': 'b2', 'start': '$d 00:00', 'end': '$d 00:00', 'all_day': true, 'client': {'name': 'Famiglia Moretti'}, 'service': {'id': 'campus', 'name': 'Campus', 'color': '#B5654A'}},
                  ],
                  'has_more': false,
                };
          return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
        }),
      );
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: CalendarScreen(session: session)));
    await tester.pumpAndSettle();
    expect(seen.first.queryParameters['status'], 'calendar');
    expect(find.text('Famiglia Moretti'), findsOneWidget);
    expect(find.text('Tutto il'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('2 appuntamenti'), findsOneWidget);
  });
}
