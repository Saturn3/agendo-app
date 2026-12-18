import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';

class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.session, required this.id});

  final Session session;
  final String id;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  Map<String, dynamic>? _b;
  String? _error;
  bool _busy = false;
  bool _changed = false;
  final _notes = TextEditingController();

  AgendoApi get api => widget.session.api!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await api.booking(widget.id);
      if (!mounted) return;
      setState(() {
        _b = b;
        _error = null;
        _notes.text = (b['admin_notes'] ?? '').toString();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      final r = await action();
      _changed = true;
      if (r['id'] != null) setState(() => _b = {...?_b, ...r});
      await _load();
      if (mounted) toast(context, done);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmDialog(context, 'Annullare la prenotazione?',
        'Il cliente riceve l\'email di annullamento. Se aveva pagato online, il rimborso segue le regole impostate in Agendo.',
        ok: 'Annulla prenotazione', danger: true);
    if (ok) await _run(() => api.cancel(widget.id), 'Prenotazione annullata.');
  }

  Future<void> _paid() async {
    final ok = await confirmDialog(context, 'Registrare l\'incasso?', 'La prenotazione risulterà pagata in sede.', ok: 'Segna pagata');
    if (ok) await _run(() => api.markPaid(widget.id), 'Incasso registrato.');
  }

  Future<void> _reschedule() async {
    final b = _b!;
    final start = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RescheduleSheet(api: api, booking: b),
    );
    if (start == null || !mounted) return;
    final ok = await confirmDialog(context, 'Spostare l\'appuntamento?', '${isAllDay(b) ? 'Nuovo giorno' : 'Nuovo orario'}: ${whenLong(b, start)}. Il cliente riceve l\'email con il nuovo orario.', ok: 'Sposta');
    if (ok) await _run(() => api.reschedule(widget.id, start), 'Appuntamento spostato.');
  }

  Future<void> _saveNotes() async {
    FocusScope.of(context).unfocus();
    await _run(() => api.saveNotes(widget.id, _notes.text.trim()), 'Note salvate.');
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      toast(context, 'Nessuna app disponibile per questa azione.');
    }
  }

  String _waNumber(String phone) {
    var p = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (p.startsWith('+')) return p.substring(1);
    if (p.startsWith('00')) return p.substring(2);
    return p.startsWith('3') && p.length >= 9 ? '39$p' : p;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Prenotazione')),
        body: _b == null
            ? (_error != null ? ErrorView(_error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(onRefresh: _load, child: _body(_b!)),
      ),
    );
  }

  Widget _body(Map<String, dynamic> b) {
    final client = b['client'] as Map;
    final phone = client['phone']?.toString();
    final email = client['email']?.toString();
    final status = b['status'] as String;
    final answers = (b['answers'] as List? ?? []).cast<Map>();
    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Colors.black54))),
              Expanded(child: SelectableText(value)),
            ]),
          );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Text('${client['name']}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: navy, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(whenLong(b), style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          StatusChip(b['status_label'], statusColor(status)),
          if (b['payment_status_label'] != null && (b['price_cents'] ?? 0) > 0) StatusChip(b['payment_status_label'], navy),
          if (b['source'] == 'mcp') const StatusChip('Prenotata tramite assistente AI', accent),
          if (b['source'] == 'api') const StatusChip('Prenotata tramite API', accent),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          if (phone != null && phone.isNotEmpty) ...[
            _Action(icon: Icons.call_outlined, label: 'Chiama', onTap: () => _open(Uri(scheme: 'tel', path: phone))),
            _Action(icon: Icons.chat_outlined, label: 'WhatsApp', onTap: () => _open(Uri.parse('https://wa.me/${_waNumber(phone)}'))),
          ],
          if (email != null && email.isNotEmpty)
            _Action(
              icon: Icons.mail_outline,
              label: 'Email',
              onTap: () => _open(Uri(scheme: 'mailto', path: email, query: 'subject=${Uri.encodeComponent('Appuntamento del ${DateFormat('d/M/y', 'it').format(parseDt(b['start']))}')}')),
            ),
          if (b['meet_link'] != null) _Action(icon: Icons.videocam_outlined, label: 'Videochiamata', onTap: () => _open(Uri.parse(b['meet_link']))),
        ]),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              row('Servizio', (b['service'] as Map)['name']),
              row('Orario', bookingTime(b)),
              row('Modalità', b['mode_label']),
              row('Luogo', b['location']),
              row('Prezzo', b['price_label']),
              row('Pagata il', b['paid_at']),
              row('Email', email),
              row('Telefono', phone),
              row('Per un minore', b['minor']),
              row('Fattura', (b['invoice'] as Map?)?['number']),
              row('Prenotata il', b['created_at']),
            ]),
          ),
        ),
        if ((b['notes'] ?? '').toString().isNotEmpty || answers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Dal cliente', style: TextStyle(fontWeight: FontWeight.w600)),
                for (final a in answers) row('${a['label']}', '${a['answer']}'),
                if ((b['notes'] ?? '').toString().isNotEmpty) row('Note', b['notes']),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: 'Note interne',
            helperText: 'Visibili solo a te',
            suffixIcon: IconButton(tooltip: 'Salva note', onPressed: _busy ? null : _saveNotes, icon: const Icon(Icons.check)),
          ),
        ),
        const SizedBox(height: 20),
        if (status == 'confirmed') ...[
          FilledButton.icon(
            onPressed: _busy ? null : _reschedule,
            icon: const Icon(Icons.schedule),
            label: const Text('Sposta appuntamento'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          const SizedBox(height: 8),
        ],
        if (b['can_mark_paid'] == true) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _paid,
            icon: const Icon(Icons.euro),
            label: const Text('Segna come pagata in sede'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          const SizedBox(height: 8),
        ],
        if (b['can_cancel'] == true)
          TextButton.icon(
            onPressed: _busy ? null : _cancel,
            icon: const Icon(Icons.close, color: Color(0xFFB04A4A)),
            label: const Text('Annulla prenotazione', style: TextStyle(color: Color(0xFFB04A4A))),
          ),
        if (b['web_url'] != null)
          TextButton(onPressed: () => _open(Uri.parse(b['web_url'])), child: const Text('Apri nel sito')),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              CircleAvatar(backgroundColor: accent.withValues(alpha: .12), foregroundColor: accent, child: Icon(icon)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
      );
}

/// Scelta del nuovo orario: giorno e orari liberi per lo stesso servizio.
class RescheduleSheet extends StatefulWidget {
  const RescheduleSheet({super.key, required this.api, required this.booking});

  final AgendoApi api;
  final Map<String, dynamic> booking;

  @override
  State<RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<RescheduleSheet> {
  late DateTime _day;
  List<String>? _times;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = parseDt(widget.booking['start']);
    final today = DateTime.now();
    _day = d.isBefore(today) ? DateTime(today.year, today.month, today.day) : DateTime(d.year, d.month, d.day);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _times = null;
      _error = null;
    });
    try {
      final t = await widget.api.slots((widget.booking['service'] as Map)['id'], ymd(_day), ignore: widget.booking['id']);
      if (mounted) setState(() => _times = t);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _shift(int days) {
    final today = DateTime.now();
    final next = _day.add(Duration(days: days));
    if (next.isBefore(DateTime(today.year, today.month, today.day))) return;
    setState(() => _day = next);
    _load();
  }

  Future<void> _pick() async {
    final today = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 400)),
    );
    if (d != null) {
      setState(() => _day = d);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.booking['start'] as String;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(isAllDay(widget.booking) ? 'Nuovo giorno' : 'Nuovo orario', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            IconButton(tooltip: 'Giorno precedente', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(child: TextButton(onPressed: _pick, child: Text(dayLabel(_day), style: const TextStyle(fontSize: 16)))),
            IconButton(tooltip: 'Giorno successivo', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120, maxHeight: 320),
            child: _error != null
                ? Center(child: Text(_error!))
                : _times == null
                    ? const Center(child: CircularProgressIndicator())
                    : _times!.isEmpty
                        ? Center(child: Text(isAllDay(widget.booking) ? 'Questo giorno non è libero.' : 'Nessun orario libero in questo giorno.', style: const TextStyle(color: Colors.black54)))
                        : SingleChildScrollView(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _times!.map((t) {
                                final value = '${ymd(_day)} $t';
                                final isCurrent = value == current;
                                return ActionChip(
                                  label: Text(isAllDay(widget.booking) ? (isCurrent ? 'Giorno attuale' : 'Sposta a questo giorno (giornata intera)') : t),
                                  onPressed: isCurrent ? null : () => Navigator.pop(context, value),
                                );
                              }).toList(),
                            ),
                          ),
          ),
        ]),
      ),
    );
  }
}
