import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.i.carica();
  runApp(const InboxShieldApp());
}

ThemeData _tema(Brightness b) {
  final cs = ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5), brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class InboxShieldApp extends StatelessWidget {
  const InboxShieldApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Inbox Shield',
        debugShowCheckedModeBanner: false,
        theme: _tema(Brightness.light),
        darkTheme: _tema(Brightness.dark),
        home: Api.i.token == null ? const LoginPage() : const CasellePage(),
      );
}

// ------------------------------------------------------------------ componenti comuni

void avviso(BuildContext c, Object e) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text('$e')));

Future<bool> conferma(BuildContext c, String titolo, String testo) async =>
    (await showDialog<bool>(
      context: c,
      builder: (_) => AlertDialog(
        title: Text(titolo),
        content: Text(testo),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Conferma')),
        ],
      ),
    )) ??
    false;

InputDecoration deco(String etichetta, {IconData? icona, String? aiuto}) => InputDecoration(
      labelText: etichetta,
      helperText: aiuto,
      prefixIcon: icona == null ? null : Icon(icona),
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );

/// Scheda arrotondata, senza ombra, con il colore di superficie del tema.
class Scheda extends StatelessWidget {
  const Scheda({super.key, required this.child, this.margine = const EdgeInsets.only(bottom: 10)});
  final Widget child;
  final EdgeInsets margine;
  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        margin: margine,
        clipBehavior: Clip.antiAlias,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: child,
      );
}

class Avatar extends StatelessWidget {
  const Avatar(this.testo, {super.key, this.raggio = 22});
  final String testo;
  final double raggio;
  @override
  Widget build(BuildContext context) {
    final t = testo.trim();
    final colore = Colors.primaries[t.codeUnits.fold<int>(0, (a, b) => a + b) % Colors.primaries.length].shade600;
    return CircleAvatar(
      radius: raggio,
      backgroundColor: colore,
      child: Text(t.isEmpty ? '?' : t[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    );
  }
}

class Vuoto extends StatelessWidget {
  const Vuoto({super.key, required this.icona, required this.titolo, required this.testo});
  final IconData icona;
  final String titolo, testo;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 72, 32, 32),
      child: Column(children: [
        Icon(icona, size: 64, color: cs.outline),
        const SizedBox(height: 16),
        Text(titolo, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(testo, style: TextStyle(color: cs.onSurfaceVariant), textAlign: TextAlign.center),
      ]),
    );
  }
}

String dataBreve(dynamic v) {
  final d = DateTime.tryParse('$v')?.toLocal();
  if (d == null) return '';
  final ora = DateTime.now();
  String due(int n) => n.toString().padLeft(2, '0');
  if (d.year == ora.year && d.month == ora.month && d.day == ora.day) return '${due(d.hour)}:${due(d.minute)}';
  return '${due(d.day)}/${due(d.month)}';
}

// ------------------------------------------------------------------ login / registrazione

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _server = TextEditingController(text: Api.i.server);
  bool _registra = false, _occupato = false, _mostra = false;

  Future<void> _vai() async {
    setState(() => _occupato = true);
    try {
      await Api.i.impostaServer(_server.text);
      final e = _email.text.trim(), p = _pw.text;
      _registra ? await Api.i.registra(e, p) : await Api.i.login(e, p);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const CasellePage()));
    } catch (e) {
      if (mounted) avviso(context, e);
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(22)),
                    child: Icon(Icons.shield_outlined, size: 40, color: cs.onPrimaryContainer),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Inbox Shield', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_registra ? 'Crea il tuo account' : 'Bentornato: accedi per vedere la tua posta.', style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 28),
                TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: deco('Email', icona: Icons.alternate_email)),
                const SizedBox(height: 12),
                TextField(controller: _pw, obscureText: true, decoration: deco('Password', icona: Icons.lock_outline, aiuto: _registra ? 'Almeno 10 caratteri' : null)),
                const SizedBox(height: 12),
                if (_mostra) ...[
                  TextField(controller: _server, keyboardType: TextInputType.url, decoration: deco('Indirizzo del server', icona: Icons.dns_outlined, aiuto: 'Esempio: http://192.168.1.20:8080')),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _occupato ? null : _vai,
                  child: _occupato ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(_registra ? 'Crea account' : 'Accedi'),
                ),
                const SizedBox(height: 4),
                TextButton(onPressed: () => setState(() => _registra = !_registra), child: Text(_registra ? 'Ho già un account' : 'Crea un account')),
                TextButton.icon(
                  onPressed: () => setState(() => _mostra = !_mostra),
                  icon: Icon(_mostra ? Icons.expand_less : Icons.settings_ethernet, size: 18),
                  label: Text(_mostra ? 'Nascondi impostazioni server' : 'Impostazioni server'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ caselle

class CasellePage extends StatefulWidget {
  const CasellePage({super.key});
  @override
  State<CasellePage> createState() => _CasellePageState();
}

class _CasellePageState extends State<CasellePage> {
  List<Map<String, dynamic>> _c = [];
  bool _carico = true;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  Future<void> _ricarica() async {
    try {
      final c = await Api.i.caselle();
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) {
        avviso(context, e);
        if (Api.i.token == null) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
      }
    } finally {
      if (mounted) setState(() => _carico = false);
    }
  }

  Future<void> _aggiungi() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AggiungiCasellaPage()));
    if (ok == true) _ricarica();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Le tue caselle'), actions: [
          IconButton(icon: const Icon(Icons.rule), tooltip: 'Regole', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReglePage()))),
          IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Esci',
              onPressed: () async {
                await Api.i.esci();
                if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
              }),
        ]),
        floatingActionButton: FloatingActionButton.extended(onPressed: _aggiungi, icon: const Icon(Icons.add), label: const Text('Aggiungi casella')),
        body: _carico
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _ricarica,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    if (_c.isEmpty) const Vuoto(icona: Icons.inbox_outlined, titolo: 'Nessuna casella collegata', testo: 'Tocca "Aggiungi casella" per collegare Gmail, Outlook, Libero o un altro indirizzo.'),
                    for (final c in _c)
                      Scheda(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          leading: Avatar('${c['indirizzo']}'),
                          title: Text('${c['indirizzo']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${c['provider']}'),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostaPage(casella: c))),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'rimuovi' && await conferma(context, 'Scollegare?', 'Rimuovo ${c['indirizzo']} da Inbox Shield (la posta resta dov\'è).')) {
                                await Api.i.rimuoviCasella(c['id'] as int);
                                _ricarica();
                              }
                            },
                            itemBuilder: (_) => const [PopupMenuItem(value: 'rimuovi', child: Text('Scollega casella'))],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      );
}

class AggiungiCasellaPage extends StatefulWidget {
  const AggiungiCasellaPage({super.key});
  @override
  State<AggiungiCasellaPage> createState() => _AggiungiCasellaPageState();
}

class _AggiungiCasellaPageState extends State<AggiungiCasellaPage> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  Map<String, dynamic>? _cfg;
  bool _occupato = false, _inAttesa = false;
  List<Map<String, dynamic>> _oauth = [];

  @override
  void initState() {
    super.initState();
    Api.i.providerOauth().then((p) {
      if (mounted) setState(() => _oauth = p);
    }).catchError((_) {});
  }

  Future<void> _accediCon(String provider) async {
    try {
      final url = await Api.i.avviaOauth(provider);
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok) throw ApiErrore('Non riesco ad aprire il browser.');
      if (mounted) setState(() => _inAttesa = true);
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  Future<void> _rileva() async {
    try {
      final c = await Api.i.autoconfig(_email.text.trim());
      if (mounted) setState(() => _cfg = c);
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  Future<void> _salva() async {
    setState(() => _occupato = true);
    try {
      await Api.i.aggiungiCasella(_email.text.trim(), _pw.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) avviso(context, e);
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cfg;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Aggiungi casella')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final p in _oauth)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonalIcon(onPressed: () => _accediCon('${p['provider']}'), icon: const Icon(Icons.login), label: Text('Accedi con ${p['provider'] == 'google' ? 'Google' : 'Microsoft'}')),
          ),
        if (_inAttesa)
          Scheda(
              child: ListTile(
            title: const Text('Completa l\'accesso nel browser'),
            subtitle: const Text('Quando vedi "Casella collegata", torna qui.'),
            trailing: FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Fatto')),
          )),
        if (_oauth.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Oppure con password per le app', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant))),
        TextField(controller: _email, keyboardType: TextInputType.emailAddress, onChanged: (_) => setState(() => _cfg = null), onSubmitted: (_) => _rileva(), decoration: deco('Indirizzo email', icona: Icons.alternate_email)),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _rileva, icon: const Icon(Icons.auto_fix_high), label: const Text('Rileva impostazioni')),
        if (c != null) ...[
          const SizedBox(height: 16),
          Scheda(
              child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Avatar('${c['provider']}', raggio: 16), const SizedBox(width: 10), Text('${c['provider']}', style: const TextStyle(fontWeight: FontWeight.w600))]),
              const SizedBox(height: 10),
              Text('IMAP ${c['imap']['host']}:${c['imap']['port']}', style: TextStyle(color: cs.onSurfaceVariant)),
              Text('SMTP ${c['smtp']['host']}:${c['smtp']['port']}', style: TextStyle(color: cs.onSurfaceVariant)),
              if ('${c['nota']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${c['nota']}')),
            ]),
          )),
          const SizedBox(height: 4),
          TextField(controller: _pw, obscureText: true, decoration: deco('Password (o password per le app)', icona: Icons.lock_outline)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _occupato || c['oauth'] == true ? null : _salva, child: Text(_occupato ? 'Verifico…' : 'Collega')),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------------ posta

class PostaPage extends StatefulWidget {
  const PostaPage({super.key, required this.casella});
  final Map<String, dynamic> casella;
  @override
  State<PostaPage> createState() => _PostaPageState();
}

class _PostaPageState extends State<PostaPage> {
  List<Map<String, dynamic>> _m = [];
  bool _carico = true, _soloNuove = false;
  int get _id => widget.casella['id'] as int;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  Future<void> _ricarica() async {
    setState(() => _carico = true);
    try {
      final m = await Api.i.mail(_id, nonLette: _soloNuove);
      if (mounted) setState(() => _m = m);
    } catch (e) {
      if (mounted) avviso(context, e);
    } finally {
      if (mounted) setState(() => _carico = false);
    }
  }

  Future<void> _applicaRegole() async {
    try {
      final f = await Api.i.applicaRegole(_id);
      if (mounted) {
        avviso(context, f.isEmpty ? 'Nessuna regola applicata.' : f.map((x) => '${x['regola']}: ${x['oggetto']}').join('\n'));
        _ricarica();
      }
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  Future<void> _scrivi() async {
    final a = TextEditingController(), o = TextEditingController(), t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nuova mail'),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, keyboardType: TextInputType.emailAddress, decoration: deco('A')),
          const SizedBox(height: 10),
          TextField(controller: o, decoration: deco('Oggetto')),
          const SizedBox(height: 10),
          TextField(controller: t, maxLines: 5, decoration: deco('Testo')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Invia')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.i.invia(_id, a.text, o.text, t.text);
      if (mounted) avviso(context, 'Mail inviata.');
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.casella['indirizzo']}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      floatingActionButton: FloatingActionButton(onPressed: _scrivi, tooltip: 'Nuova mail', child: const Icon(Icons.edit)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            FilterChip(
              label: const Text('Non lette'),
              selected: _soloNuove,
              onSelected: (v) {
                _soloNuove = v;
                _ricarica();
              },
            ),
            const SizedBox(width: 8),
            ActionChip(avatar: const Icon(Icons.auto_awesome, size: 18), label: const Text('Applica regole'), onPressed: _applicaRegole),
          ]),
        ),
        Expanded(
          child: _carico
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _ricarica,
                  child: _m.isEmpty
                      ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                          Vuoto(icona: Icons.mark_email_read_outlined, titolo: _soloNuove ? 'Nessuna mail da leggere' : 'Nessuna mail', testo: 'Trascina verso il basso per aggiornare.'),
                        ])
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 96),
                          itemCount: _m.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                          itemBuilder: (_, i) {
                            final m = _m[i];
                            final letto = m['letto'] == true;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              leading: Avatar('${m['da']}'),
                              title: Text('${m['oggetto']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: letto ? FontWeight.normal : FontWeight.w700)),
                              subtitle: Text('${m['da']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(dataBreve(m['data']), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                                if (!letto) Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 10, color: cs.primary)),
                              ]),
                              onTap: () async {
                                await Navigator.push(context, MaterialPageRoute(builder: (_) => MailPage(idCasella: _id, uid: m['uid'] as int)));
                                _ricarica();
                              },
                            );
                          },
                        ),
                ),
        ),
      ]),
    );
  }
}

class MailPage extends StatefulWidget {
  const MailPage({super.key, required this.idCasella, required this.uid});
  final int idCasella, uid;
  @override
  State<MailPage> createState() => _MailPageState();
}

class _MailPageState extends State<MailPage> {
  Map<String, dynamic>? _m;
  final _risposta = TextEditingController();
  bool _invio = false;

  @override
  void initState() {
    super.initState();
    Api.i.leggi(widget.idCasella, widget.uid).then((m) {
      if (mounted) setState(() => _m = m);
    }).catchError((e) {
      if (mounted) avviso(context, e);
    });
  }

  Future<void> _rispondi() async {
    final m = _m!;
    if (_risposta.text.trim().isEmpty) return;
    if (!await conferma(context, 'Inviare la risposta?', 'A: ${m['da']}\n\n${_risposta.text}')) return;
    setState(() => _invio = true);
    try {
      await Api.i.rispondi(widget.idCasella, widget.uid, _risposta.text);
      if (mounted) {
        avviso(context, 'Risposta inviata.');
        _risposta.clear();
      }
    } catch (e) {
      if (mounted) avviso(context, e);
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Messaggio')),
      body: m == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${m['oggetto']}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              Row(children: [
                Avatar('${m['da']}'),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Da', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    Text('${m['da']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
                Text(dataBreve(m['data']), style: TextStyle(color: cs.onSurfaceVariant)),
              ]),
              const SizedBox(height: 16),
              Scheda(
                margine: EdgeInsets.zero,
                child: Padding(padding: const EdgeInsets.all(16), child: SizedBox(width: double.infinity, child: SelectableText('${m['testo']}'.isEmpty ? '(nessun testo)' : '${m['testo']}', style: const TextStyle(height: 1.4)))),
              ),
              const SizedBox(height: 24),
              Text('Rispondi', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              TextField(controller: _risposta, maxLines: 5, decoration: deco('Scrivi la risposta…')),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _invio ? null : _rispondi, icon: const Icon(Icons.send), label: const Text('Invia risposta')),
            ]),
    );
  }
}

// ------------------------------------------------------------------ regole

const _nomiCampo = {'da': 'il mittente', 'oggetto': 'l\'oggetto', 'a': 'il destinatario'};
const _nomiAzione = {'sposta': 'Sposta in', 'segna_letto': 'Segna come letta', 'importante': 'Contrassegna importante', 'cestina': 'Cestina'};
const _iconeAzione = {'sposta': Icons.drive_file_move_outline, 'segna_letto': Icons.mark_email_read_outlined, 'importante': Icons.star_outline, 'cestina': Icons.delete_outline};

class ReglePage extends StatefulWidget {
  const ReglePage({super.key});
  @override
  State<ReglePage> createState() => _ReglePageState();
}

class _ReglePageState extends State<ReglePage> {
  List<Map<String, dynamic>> _r = [];

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  Future<void> _ricarica() async {
    try {
      final r = await Api.i.regole();
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  Future<void> _nuova() async {
    final nome = TextEditingController(), valore = TextEditingController(), cartella = TextEditingController();
    String campo = 'da', azione = 'sposta';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Nuova regola'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nome, decoration: deco('Nome')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
                initialValue: campo,
                decoration: deco('Se il campo'),
                items: const [DropdownMenuItem(value: 'da', child: Text('Mittente')), DropdownMenuItem(value: 'oggetto', child: Text('Oggetto')), DropdownMenuItem(value: 'a', child: Text('Destinatario'))],
                onChanged: (v) => set(() => campo = v!)),
            const SizedBox(height: 10),
            TextField(controller: valore, decoration: deco('contiene', aiuto: 'Anche solo una parte, es. @shop.it')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
                initialValue: azione,
                decoration: deco('Allora'),
                items: const [
                  DropdownMenuItem(value: 'sposta', child: Text('Sposta in cartella')),
                  DropdownMenuItem(value: 'segna_letto', child: Text('Segna come letta')),
                  DropdownMenuItem(value: 'importante', child: Text('Contrassegna importante')),
                  DropdownMenuItem(value: 'cestina', child: Text('Cestina')),
                ],
                onChanged: (v) => set(() => azione = v!)),
            if (azione == 'sposta') ...[
              const SizedBox(height: 10),
              TextField(controller: cartella, decoration: deco('Cartella', aiuto: 'Se non esiste viene creata')),
            ],
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salva')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.i.nuovaRegola({'nome': nome.text, 'campo': campo, 'operatore': 'contiene', 'valore': valore.text, 'azione': azione, 'cartella': cartella.text});
      _ricarica();
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Regole')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _nuova, icon: const Icon(Icons.add), label: const Text('Nuova regola')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        Scheda(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.bolt, color: cs.primary),
              const SizedBox(width: 12),
              const Expanded(child: Text('Le regole scattano da sole ogni pochi minuti sulle mail non lette. Puoi anche usare "Applica regole" dentro una casella per farle partire subito.')),
            ]),
          ),
        ),
        if (_r.isEmpty) const Vuoto(icona: Icons.rule, titolo: 'Nessuna regola', testo: 'Crea una regola per spostare, cestinare o segnare come lette le mail in arrivo.'),
        for (final r in _r)
          Scheda(
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              leading: CircleAvatar(backgroundColor: cs.primaryContainer, child: Icon(_iconeAzione['${r['azione']}'] ?? Icons.rule, color: cs.onPrimaryContainer)),
              title: Text('${r['nome']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Se ${_nomiCampo['${r['campo']}'] ?? r['campo']} contiene “${r['valore']}” → ${_nomiAzione['${r['azione']}'] ?? r['azione']}${'${r['cartella']}'.isEmpty ? '' : ' ${r['cartella']}'}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Switch(
                  value: r['attiva'] == 1,
                  onChanged: (v) async {
                    await Api.i.attivaRegola(r['id'] as int, v);
                    _ricarica();
                  },
                ),
                IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Elimina',
                    onPressed: () async {
                      if (await conferma(context, 'Eliminare la regola?', '${r['nome']}')) {
                        await Api.i.eliminaRegola(r['id'] as int);
                        _ricarica();
                      }
                    }),
              ]),
            ),
          ),
      ]),
    );
  }
}
