import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import 'agenda.dart';
import 'booking_detail.dart';

/// Vista a calendario: griglia del mese con gli appuntamenti di ogni giorno
/// (punti colorati per servizio, barra per quelli a giornata intera) e
/// l'elenco del giorno selezionato.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.session});

  final Session session;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month;
  late DateTime _selected;
  Map<String, List<Map<String, dynamic>>> _byDay = {};
  Map<String, String> _closed = {};
  bool _loading = true;
  String? _error;

  AgendoApi get api => widget.session.api!;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _selected = _today();
    _month = DateTime(_selected.year, _selected.month);
    _load();
  }

  /// Primo lunedì della griglia e numero di settimane mostrate.
  DateTime get _gridStart => _month.subtract(Duration(days: _month.weekday - 1));
  int get _weeks {
    final last = DateTime(_month.year, _month.month + 1, 0);
    final days = last.difference(_gridStart).inDays + 1;
    return (days / 7).ceil();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _byDay.isEmpty;
      _error = null;
    });
    final from = _gridStart;
    final to = from.add(Duration(days: _weeks * 7 - 1));
    try {
      final results = await Future.wait([api.calendar(ymd(from), ymd(to)), api.closures().catchError((_) => <Map<String, dynamic>>[])]);
      if (!mounted) return;
      final map = <String, List<Map<String, dynamic>>>{};
      for (final b in results[0]) {
        // più giorni consecutivi: la prenotazione compare in ciascun giorno
        for (final d in bookingDates(b)) {
          map.putIfAbsent(d, () => []).add(b);
        }
      }
      for (final l in map.values) {
        l.sort((a, b) => isAllDay(a) != isAllDay(b) ? (isAllDay(a) ? -1 : 1) : (a['start'] as String).compareTo(b['start'] as String));
      }
      setState(() {
        _byDay = map;
        _closed = {for (final c in results[1]) '${c['date']}': ((c['note'] ?? '').toString().isEmpty ? 'Chiuso' : c['note'].toString())};
      });
    } on ApiException catch (e) {
      if (e.unauthorized) return widget.session.signOut(revoke: false);
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _go(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      final t = _today();
      _selected = t.year == _month.year && t.month == _month.month ? t : _month;
      _byDay = {};
    });
    _load();
  }

  void _goToday() {
    final t = _today();
    final sameMonth = t.year == _month.year && t.month == _month.month;
    setState(() {
      _selected = t;
      _month = DateTime(t.year, t.month);
      if (!sameMonth) _byDay = {};
    });
    if (!sameMonth) _load();
  }

  Future<void> _open(Map<String, dynamic> b) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => BookingDetailScreen(session: widget.session, id: b['id'] as String)));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final sel = _byDay[ymd(_selected)] ?? const [];
    final closedNote = _closed[ymd(_selected)];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          TextButton(onPressed: _goToday, child: const Text('Oggi')),
          IconButton(tooltip: 'Aggiorna', onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ErrorView(_error!, onRetry: _load)
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                children: [
                  Row(children: [
                    IconButton(tooltip: 'Mese precedente', onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left)),
                    Expanded(
                      child: Text(cap(DateFormat('MMMM y', 'it').format(_month)),
                          textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: navy)),
                    ),
                    IconButton(tooltip: 'Mese successivo', onPressed: () => _go(1), icon: const Icon(Icons.chevron_right)),
                  ]),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                      child: Column(children: [
                        Row(
                          children: const ['L', 'M', 'M', 'G', 'V', 'S', 'D']
                              .map((d) => Expanded(child: Center(child: Text(d, style: TextStyle(fontSize: 12, color: Colors.black45, fontWeight: FontWeight.w600)))))
                              .toList(),
                        ),
                        const SizedBox(height: 4),
                        if (_loading)
                          const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
                        else
                          for (var w = 0; w < _weeks; w++)
                            Row(children: [
                              for (var i = 0; i < 7; i++) Expanded(child: _dayCell(_gridStart.add(Duration(days: w * 7 + i)))),
                            ]),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                    child: Row(children: [
                      Expanded(child: Text(dayLabel(_selected), style: const TextStyle(fontWeight: FontWeight.w600, color: navy, fontSize: 15))),
                      if (sel.isNotEmpty) Text(sel.length == 1 ? '1 appuntamento' : '${sel.length} appuntamenti', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                    ]),
                  ),
                  if (closedNote != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Row(children: [
                        const Icon(Icons.event_busy_outlined, size: 16, color: Colors.black45),
                        const SizedBox(width: 6),
                        Text('Giorno chiuso · $closedNote', style: const TextStyle(color: Colors.black54)),
                      ]),
                    ),
                  if (!_loading && sel.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('Nessun appuntamento in questo giorno.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                    ),
                  for (final b in sel)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Stack(children: [
                        BookingTile(booking: b, onTap: () => _open(b)),
                        Positioned(
                          left: 0,
                          top: 12,
                          bottom: 12,
                          child: IgnorePointer(
                            child: Container(width: 4, decoration: BoxDecoration(color: serviceColor(b), borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)))),
                          ),
                        ),
                      ]),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _dayCell(DateTime d) {
    final key = ymd(d);
    final list = _byDay[key] ?? const [];
    final inMonth = d.month == _month.month;
    final isToday = d == _today();
    final isSel = d == _selected;
    final closed = _closed.containsKey(key);
    final allDay = list.where(isAllDay).toList();
    final timed = list.where((b) => !isAllDay(b)).toList();
    return InkWell(
      key: ValueKey('day-$key'),
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        if (!inMonth) _go(d.isBefore(_month) ? -1 : 1);
        setState(() => _selected = d);
      },
      child: Container(
        height: 58,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: isSel ? navy.withValues(alpha: .08) : (closed ? Colors.black.withValues(alpha: .035) : null),
          border: isSel ? Border.all(color: navy, width: 1.4) : null,
        ),
        child: Column(children: [
          const SizedBox(height: 4),
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: isToday ? const BoxDecoration(color: navy, shape: BoxShape.circle) : null,
            child: Text(
              '${d.day}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isToday ? Colors.white : (inMonth ? (closed ? Colors.black38 : Colors.black87) : Colors.black26),
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (allDay.isNotEmpty)
            Container(
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(color: serviceColor(allDay.first), borderRadius: BorderRadius.circular(3)),
            ),
          if (allDay.isNotEmpty && timed.isNotEmpty) const SizedBox(height: 3),
          if (timed.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final b in timed.take(3))
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(color: serviceColor(b), shape: BoxShape.circle),
                  ),
                if (timed.length > 3) const Text('+', style: TextStyle(fontSize: 10, height: 1, color: Colors.black54)),
              ],
            ),
        ]),
      ),
    );
  }
}
