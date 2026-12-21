import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.session});

  final Session session;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;
  final Set<String> _busy = {};

  AgendoApi get api => widget.session.api!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await api.services();
      if (mounted) {
        setState(() {
          _items = s;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _toggle(Map<String, dynamic> s, bool value) async {
    final id = s['id'] as String;
    setState(() => _busy.add(id));
    try {
      final r = await api.setServiceActive(id, value);
      setState(() => s['is_active'] = r['is_active'] ?? value);
      if (mounted) toast(context, value ? '«${s['name']}» ora è prenotabile.' : '«${s['name']}» non è più prenotabile.');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Servizi', style: TextStyle(fontWeight: FontWeight.w600))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ErrorView(_error!, onRetry: _load)
            : _items == null
                ? const Center(child: CircularProgressIndicator())
                : _items!.isEmpty
                    ? const EmptyView(Icons.grid_view_outlined, 'Nessun servizio: crealo dal sito, in Servizi.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _items!.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          if (i == _items!.length) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text('Disattiva un servizio per toglierlo dalla pagina di prenotazione; le prenotazioni già fatte restano valide. Prezzi, durata e orari si modificano dal sito.',
                                  style: TextStyle(fontSize: 12.5, color: Colors.black54)),
                            );
                          }
                          final s = _items![i];
                          final id = s['id'] as String;
                          return Card(
                            child: SwitchListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              title: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text([
                                s['all_day'] == true ? (((s['max_days'] as num?) ?? 1) > 1 ? 'Giornata intera, fino a ${s['max_days']} giorni' : 'Giornata intera') : '${s['duration_minutes']} min',
                                if ((s['price_label'] ?? '').toString().isNotEmpty) s['price_label'],
                                if ((s['modes_label'] ?? '').toString().isNotEmpty) s['modes_label'],
                              ].join(' · ')),
                              value: s['is_active'] == true,
                              onChanged: _busy.contains(id) ? null : (v) => _toggle(s, v),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
