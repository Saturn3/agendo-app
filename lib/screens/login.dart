import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final Session session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _token = TextEditingController();
  final _server = TextEditingController(text: AgendoApi.defaultBaseUrl);
  bool _withToken = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    for (final c in [_email, _password, _token, _server]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final server = _server.text.trim().isEmpty ? AgendoApi.defaultBaseUrl : _server.text.trim();
    if (_withToken ? _token.text.trim().isEmpty : (_email.text.trim().isEmpty || _password.text.isEmpty)) {
      setState(() => _error = _withToken ? 'Incolla il token creato in App e assistenti AI.' : 'Inserisci email e password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.signIn(
        baseUrl: server,
        email: _email.text.trim(),
        password: _password.text,
        token: _withToken ? _token.text.trim() : null,
        device: _deviceName(),
      );
    } on ApiException catch (e) {
      setState(() => _error = e.unauthorized ? 'Token non valido o revocato.' : e.message);
    } catch (e) {
      setState(() => _error = 'Accesso non riuscito: controlla l\'indirizzo del server.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _deviceName() {
    try {
      return Platform.isIOS ? 'iPhone' : (Platform.isAndroid ? 'Android' : 'smartphone');
    } catch (_) {
      return 'smartphone';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.event_available_rounded, size: 56, color: navy),
                    const SizedBox(height: 12),
                    Text('Agendo', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: navy, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    const Text('La tua agenda di prenotazioni, sempre con te.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 28),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Email e password')),
                        ButtonSegment(value: true, label: Text('Token')),
                      ],
                      selected: {_withToken},
                      onSelectionChanged: (s) => setState(() {
                        _withToken = s.first;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 20),
                    if (!_withToken) ...[
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        obscureText: _hide,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _hide ? 'Mostra' : 'Nascondi',
                            icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('Se accedi ad Agendo con Google, crea un token nella tua area in App e assistenti AI e scegli «Token».',
                          style: TextStyle(fontSize: 12.5, color: Colors.black54)),
                    ] else ...[
                      TextField(
                        controller: _token,
                        decoration: const InputDecoration(labelText: 'Token personale', hintText: 'agd_…'),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 8),
                      const Text('Crealo nella tua area di Agendo, in App e assistenti AI › Token personali.', style: TextStyle(fontSize: 12.5, color: Colors.black54)),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(_error!, style: const TextStyle(color: Color(0xFFB04A4A))),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      child: _busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                          : const Text('Accedi'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse('${AgendoApi.defaultBaseUrl}/registrati'), mode: LaunchMode.externalApplication),
                      child: const Text('Non hai un account? Prova Agendo gratis'),
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Server', style: TextStyle(fontSize: 14, color: Colors.black54)),
                      children: [
                        TextField(
                          controller: _server,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(labelText: 'Indirizzo di Agendo', helperText: 'Lascia quello predefinito se usi agendoapp.it'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
