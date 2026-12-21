import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import 'booking_detail.dart';

class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key, required this.session});

  final Session session;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  static const filters = {'upcoming': 'Prossime', 'pending': 'Da pagare', 'past': 'Passate', 'cancelled': 'Annullate'};

  String _status = 'upcoming';
  Map<String, dynamic>? _summary;
  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  AgendoApi get api => widget.session.api!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final results = await Future.wait([api.dashboard(), api.bookings(status: _status)]);
      if (!mounted) return;
      setState(() {
        _summary = results[0];
        _items
          ..clear()
          ..addAll((results[1]['bookings'] as List).cast<Map<String, dynamic>>());
        _page = 1;
        _hasMore = results[1]['has_more'] == true;
      });
    } on ApiException catch (e) {
      if (e.unauthorized) return widget.session.signOut(revoke: false);
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _more() async {
    setState(() => _loadingMore = true);
    try {
      final r = await api.bookings(status: _status, page: _page + 1);
      setState(() {
        _items.addAll((r['bookings'] as List).cast<Map<String, dynamic>>());
        _page++;
        _hasMore = r['has_more'] == true;
      });
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(Map<String, dynamic> b) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => BookingDetailScreen(session: widget.session, id: b['id'] as String)));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final name = (widget.session.me?['professional'] as Map?)?['name'] ?? 'Agendo';
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Agenda', style: TextStyle(fontWeight: FontWeight.w600)),
          Text('$name', style: const TextStyle(fontSize: 13, color: Colors.black54)),
        ]),
        actions: [IconButton(tooltip: 'Aggiorna', onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorView(_error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      if (_summary != null) _SummaryCard(summary: _summary!, onOpen: _open),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: filters.entries
                              .map((f) => Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(f.value),
                                      selected: _status == f.key,
                                      onSelected: (_) {
                                        setState(() {
                                          _status = f.key;
                                          _items.clear();
                                        });
                                        _load();
                                      },
                                    ),
                                  ))
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Text('Nessuna prenotazione in questo elenco.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                        ),
                      ..._grouped(),
                      if (_hasMore)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Center(
                            child: OutlinedButton(onPressed: _loadingMore ? null : _more, child: Text(_loadingMore ? 'Caricamento…' : 'Carica altre')),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }

  List<Widget> _grouped() {
    final out = <Widget>[];
    String? day;
    for (final b in _items) {
      final d = (b['start'] as String).substring(0, 10);
      if (d != day) {
        day = d;
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(dayLabel(parseD(d)), style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
        ));
      }
      out.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: BookingTile(booking: b, onTap: () => _open(b))));
    }
    return out;
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.onOpen});

  final Map<String, dynamic> summary;
  final void Function(Map<String, dynamic>) onOpen;

  @override
  Widget build(BuildContext context) {
    final counts = (summary['counts'] as Map?) ?? {};
    final next = summary['next'] as Map<String, dynamic>?;
    Widget stat(String label, Object? v) => Expanded(
          child: Column(children: [
            Text('${v ?? 0}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: navy)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            stat('Oggi', counts['today']),
            stat('Prossimi 7 giorni', counts['next_7_days']),
            stat('Da incassare in sede', counts['to_collect_on_site']),
          ]),
          if (next != null) ...[
            const Divider(height: 28),
            const Text('Prossimo appuntamento', style: TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 4),
            InkWell(
              onTap: () => onOpen(next),
              child: Row(children: [
                Expanded(
                  child: Text('${dayLabel(parseDt(next['start']))}${isAllDay(next) ? ', ${fullDays(parseDt(next['start']), bookingDays(next))}' : ' alle ${(next['start'] as String).substring(11)}'} · ${(next['client'] as Map)['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

class BookingTile extends StatelessWidget {
  const BookingTile({super.key, required this.booking, required this.onTap});

  final Map<String, dynamic> booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final status = b['status'] as String;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 58,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (isAllDay(b)) ...[
                  const Text('Tutto il', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: navy)),
                  const Text('giorno', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: navy)),
                ] else ...[
                  Text((b['start'] as String).substring(11), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: navy)),
                  Text((b['end'] as String).substring(11), style: const TextStyle(fontSize: 12, color: Colors.black45)),
                ],
              ]),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${(b['client'] as Map)['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${(b['service'] as Map)['name']} · ${b['mode_label']}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (status != 'confirmed') StatusChip(b['status_label'], statusColor(status)),
                  if (b['payment_status'] == 'on_site' && status == 'confirmed') StatusChip(b['payment_status_label'], const Color(0xFFB7791F)),
                  if (b['source'] == 'mcp') const StatusChip('Assistente AI', accent),
                ]),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Colors.black26),
          ]),
        ),
      ),
    );
  }
}
