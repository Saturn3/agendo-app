import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.session});

  final Session session;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Future<void> _refresh() async {
    try {
      await widget.session.refreshMe();
    } on ApiException catch (e) {
      if (e.unauthorized) return widget.session.signOut(revoke: false);
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _open(String? url) async {
    if (url == null) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, 'Uscire?', 'Il token di questo telefono viene revocato. Per rientrare servono di nuovo email e password.', ok: 'Esci');
    if (ok) await widget.session.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.session.me ?? {};
    final user = (me['user'] as Map?) ?? {};
    final pro = (me['professional'] as Map?) ?? {};
    final sub = (me['subscription'] as Map?) ?? {};
    final pageUrl = pro['page_url']?.toString();
    final base = widget.session.api?.baseUrl ?? AgendoApi.defaultBaseUrl;
    return Scaffold(
      appBar: AppBar(title: const Text('Account', style: TextStyle(fontWeight: FontWeight.w600))),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: CircleAvatar(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  child: Text(((pro['name'] ?? user['name'] ?? 'A').toString()).characters.first.toUpperCase()),
                ),
                title: Text('${pro['name'] ?? user['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([if (pro['title'] != null) pro['title'], if (user['email'] != null) user['email']].join('\n')),
              ),
            ),
            const SizedBox(height: 12),
            if (pageUrl != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('La tua pagina di prenotazione', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    SelectableText(pageUrl, style: const TextStyle(color: accent)),
                    const SizedBox(height: 10),
                    Row(children: [
                      FilledButton.icon(
                        onPressed: () => SharePlus.instance.share(ShareParams(text: 'Prenota un appuntamento con ${pro['name']}: $pageUrl')),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Condividi'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(onPressed: () => _open(pageUrl), child: const Text('Apri')),
                    ]),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            if (sub.isNotEmpty)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Icon(sub['has_access'] == true ? Icons.verified_outlined : Icons.warning_amber_rounded, color: sub['has_access'] == true ? const Color(0xFF2E7D5B) : const Color(0xFFB04A4A)),
                  title: Text('Abbonamento: ${sub['status_label'] ?? ''}'),
                  subtitle: Text(sub['ends_at'] != null ? 'Valido fino al ${shortDate(sub['ends_at'])}' : (sub['has_access'] == true ? 'Attivo' : 'Rinnova per continuare a ricevere prenotazioni')),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _open(sub['billing_url']?.toString()),
                ),
              ),
            const SizedBox(height: 12),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.dashboard_outlined),
                  title: const Text('Apri la tua area sul sito'),
                  subtitle: const Text('Orari, aspetto della pagina, pagamenti, integrazioni'),
                  onTap: () => _open('$base/app'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Assistenti AI'),
                  subtitle: const Text('Collega Agendo a ChatGPT, Claude o Perplexity'),
                  onTap: () => _open('$base/sviluppatori#collega'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: const Text('Guida'),
                  onTap: () => _open('$base/guida'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy'),
                  onTap: () => _open('$base/privacy'),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Esci'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: const Color(0xFFB04A4A)),
            ),
            const SizedBox(height: 16),
            const Text('Agendo 1.0.0 · Acidsoft srl', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black38)),
          ],
        ),
      ),
    );
  }
}
