import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF1F3A5F);
const accent = Color(0xFF6E59A0);
const paper = Color(0xFFF6F3EE);

DateTime parseDt(String s) => DateFormat('yyyy-MM-dd HH:mm').parse(s);
DateTime parseD(String s) => DateFormat('yyyy-MM-dd').parse(s);
String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String dayLabel(DateTime d) {
  final today = DateTime.now();
  final t = DateTime(today.year, today.month, today.day);
  final x = DateTime(d.year, d.month, d.day);
  final diff = x.difference(t).inDays;
  if (diff == 0) return 'Oggi';
  if (diff == 1) return 'Domani';
  if (diff == -1) return 'Ieri';
  return cap(DateFormat(d.year == today.year ? 'EEEE d MMMM' : 'EEEE d MMMM y', 'it').format(d));
}

String timeLabel(String start, String end) => '${start.substring(11)}–${end.substring(11)}';

String longDate(String s) => cap(DateFormat("EEEE d MMMM y 'alle' HH:mm", 'it').format(parseDt(s)));

String shortDate(String s) => cap(DateFormat('EEE d MMM y', 'it').format(parseD(s)));

Color statusColor(String status) => switch (status) {
      'confirmed' => const Color(0xFF2E7D5B),
      'pending_payment' => const Color(0xFFB7791F),
      _ => const Color(0xFFB04A4A),
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.color, {super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

Future<bool> confirmDialog(BuildContext context, String title, String body, {String ok = 'Conferma', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: const Color(0xFFB04A4A)) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.message, {super.key, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 60),
          const Icon(Icons.cloud_off_outlined, size: 48, color: Colors.black38),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            Center(child: OutlinedButton(onPressed: onRetry, child: const Text('Riprova'))),
          ],
        ],
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.icon, this.message, {super.key});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 60),
          Icon(icon, size: 48, color: Colors.black26),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
        ],
      );
}

/// Servizi a giornata intera: l'appuntamento occupa tutto il giorno (start alle 00:00).
bool isAllDay(Map b) => b['all_day'] == true;

/// Giorni consecutivi prenotati (1 se l'appuntamento è a orario).
int bookingDays(Map b) => isAllDay(b) ? ((b['days'] as num?)?.toInt() ?? 1).clamp(1, 366) : 1;

/// "giornata intera" oppure "3 giornate intere fino al 17 gennaio".
String fullDays(DateTime start, int days) {
  if (days <= 1) return 'giornata intera';
  final last = DateTime(start.year, start.month, start.day + days - 1);
  final to = last.day == 8 || last.day == 11 ? "all'" : 'al ';
  return '$days giornate intere fino $to${last.day == 1 ? '1°' : last.day} ${DateFormat('MMMM', 'it').format(last)}';
}

/// Giorni di calendario occupati dalla prenotazione, in formato yyyy-MM-dd.
List<String> bookingDates(Map b) {
  final s = parseDt(b['start'] as String);
  return [for (var i = 0; i < bookingDays(b); i++) ymd(DateTime(s.year, s.month, s.day + i))];
}

/// "Giornata intera" oppure "15:00–15:45".
String bookingTime(Map b) => isAllDay(b) ? cap(fullDays(parseDt(b['start']), bookingDays(b))) : timeLabel(b['start'], b['end']);

/// "Martedì 15 gennaio 2030 alle 15:00" oppure "Martedì 15 gennaio 2030, giornata intera".
String whenLong(Map b, [String? start]) {
  final s = start ?? b['start'] as String;
  return isAllDay(b) ? '${cap(DateFormat('EEEE d MMMM y', 'it').format(parseDt(s)))}, ${fullDays(parseDt(s), bookingDays(b))}' : longDate(s);
}

/// Colore del servizio ("#B5654A"), con il blu dell'app come ripiego.
Color serviceColor(Map b) {
  final c = ((b['service'] as Map?)?['color'] ?? '').toString().replaceFirst('#', '');
  final v = int.tryParse(c.length == 6 ? 'FF$c' : '', radix: 16);
  return v == null ? navy : Color(v);
}
