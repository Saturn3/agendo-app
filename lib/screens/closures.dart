import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';

class ClosuresScreen extends StatefulWidget {
  const ClosuresScreen({super.key, required this.session});

  final Session session;

  @override
  State<ClosuresScreen> createState() => _ClosuresScreenState();
}

class _ClosuresScreenState extends State<ClosuresScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  AgendoApi get api => widget.session.api!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await api.closures();
      if (mounted) {
        setState(() {
          _items = c;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final today = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 730)),
      helpText: 'Giorni di chiusura',
      saveText: 'Avanti',
    );
    if (range == null || !mounted) return;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Chiudi l\'agenda'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(range.start == range.end ? shortDate(ymd(range.start)) : 'Dal ${shortDate(ymd(range.start))} al ${shortDate(ymd(range.end))}'),
          const SizedBox(height: 12),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Nota (facoltativa)', hintText: 'Ad esempio Ferie')),
          const SizedBox(height: 8),
          const Text('In questi giorni non si potrà prenotare. Le prenotazioni già fatte restano: spostale o annullale dall\'agenda.',
              style: TextStyle(fontSize: 12.5, color: Colors.black54)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chiudi')),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true) return;
    try {
      final r = await api.addClosure(ymd(range.start), ymd(range.end), text);
      await _load();
      if (mounted) toast(context, (r['message'] ?? 'Chiusura aggiunta.').toString());
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _remove(Map<String, dynamic> c) async {
    final ok = await confirmDialog(context, 'Riaprire il giorno?', '${shortDate(c['date'])} tornerà prenotabile secondo gli orari settimanali.', ok: 'Riapri');
    if (!ok) return;
    try {
      await api.removeClosure(c['id'] as int);
      await _load();
      if (mounted) toast(context, 'Giorno riaperto.');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chiusure e orari speciali', style: TextStyle(fontWeight: FontWeight.w600))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Chiudi giorni'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ErrorView(_error!, onRetry: _load)
            : _items == null
                ? const Center(child: CircularProgressIndicator())
                : _items!.isEmpty
                    ? const EmptyView(Icons.event_available_outlined, 'Nessuna chiusura in programma.\nAggiungi ferie, festivi o giorni di assenza.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: _items!.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final c = _items![i];
                          final closed = c['closed'] == true;
                          return Card(
                            child: ListTile(
                              leading: Icon(closed ? Icons.block : Icons.access_time, color: closed ? const Color(0xFFB04A4A) : accent),
                              title: Text(shortDate(c['date'])),
                              subtitle: Text([
                                closed ? 'Chiuso tutto il giorno' : 'Orario speciale ${c['start_time'] ?? ''}–${c['end_time'] ?? ''}',
                                if ((c['note'] ?? '').toString().isNotEmpty) c['note'],
                              ].join(' · ')),
                              trailing: IconButton(tooltip: 'Rimuovi', icon: const Icon(Icons.delete_outline), onPressed: () => _remove(c)),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
