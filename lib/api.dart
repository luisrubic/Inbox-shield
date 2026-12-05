import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiErrore implements Exception {
  ApiErrore(this.messaggio);
  final String messaggio;
  @override
  String toString() => messaggio;
}

class Api {
  Api._();
  static final Api i = Api._();

  String server = 'http://192.168.1.10:8080';
  String? token;
  late SharedPreferences _p;

  Future<void> carica() async {
    _p = await SharedPreferences.getInstance();
    server = _p.getString('server') ?? server;
    token = _p.getString('token');
  }

  Future<void> impostaServer(String s) async {
    server = normalizzaServer(s);
    await _p.setString('server', server);
  }

  /// Accetta "192.168.1.20", "192.168.1.20:8080" o "http://192.168.1.20:8080/":
  /// aggiunge http:// e la porta 8080 se mancano e toglie spazi e barre finali.
  static String normalizzaServer(String s) {
    var u = s.replaceAll(RegExp(r'\s'), '');
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    u = u.replaceAll(RegExp(r'/+$'), '');
    final host = u.substring(u.indexOf('://') + 3).split('/').first;
    if (u.startsWith('http://') && !host.contains(':')) u = u.replaceFirst(host, '$host:8080');
    return u;
  }

  Future<void> esci() async {
    token = null;
    await _p.remove('token');
  }

  Future<dynamic> _chiama(String metodo, String percorso, {Map<String, dynamic>? corpo, Map<String, String>? query}) async {
    final Uri uri;
    try {
      uri = Uri.parse('$server$percorso').replace(queryParameters: query);
      if (!uri.hasAuthority || uri.host.isEmpty) throw const FormatException();
    } on FormatException {
      throw ApiErrore('Indirizzo del server non valido: "$server". Esempio: http://192.168.1.20:8080');
    }
    final h = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    try {
      final req = http.Request(metodo, uri)..headers.addAll(h);
      if (corpo != null) req.body = jsonEncode(corpo);
      final r = await http.Response.fromStream(await req.send()).timeout(const Duration(seconds: 60));
      final d = r.body.isEmpty ? {} : jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode >= 200 && r.statusCode < 300) return d;
      if (r.statusCode == 401 && token != null) await esci();
      throw ApiErrore(d is Map && d['errore'] != null ? '${d['errore']}' : 'Errore ${r.statusCode}');
    } on TimeoutException {
      throw ApiErrore('Il server non risponde.');
    } on SocketException {
      throw ApiErrore('Server non raggiungibile ($server): controlla indirizzo e porta, che il server sia acceso e che telefono e PC siano sulla stessa Wi-Fi.');
    } on FormatException {
      throw ApiErrore('Risposta non valida da $server: non sembra il server di Inbox Shield (porta o indirizzo sbagliati?).');
    } on http.ClientException {
      throw ApiErrore('Server non raggiungibile.');
    }
  }

  Future<void> _accedi(String percorso, String email, String password) async {
    final d = await _chiama('POST', percorso, corpo: {'email': email, 'password': password});
    token = d['token'] as String;
    await _p.setString('token', token!);
  }

  Future<void> login(String e, String p) => _accedi('/auth/login', e, p);
  Future<void> registra(String e, String p) => _accedi('/auth/registra', e, p);

  Future<Map<String, dynamic>> autoconfig(String email) async =>
      Map<String, dynamic>.from(await _chiama('GET', '/caselle/autoconfig', query: {'email': email}));

  Future<List<Map<String, dynamic>>> caselle() async =>
      ((await _chiama('GET', '/caselle'))['caselle'] as List).map((e) => Map<String, dynamic>.from(e)).toList();

  Future<List<Map<String, dynamic>>> providerOauth() async =>
      ((await _chiama('GET', '/caselle/oauth/provider'))['provider'] as List).map((e) => Map<String, dynamic>.from(e)).toList();

  /// URL di Google/Microsoft da aprire nel browser: il collegamento si chiude da solo sul server.
  Future<String> avviaOauth(String provider) async =>
      '${(await _chiama('POST', '/caselle/oauth/avvia', corpo: {'provider': provider}))['url']}';

  Future<void> aggiungiCasella(String indirizzo, String password) =>
      _chiama('POST', '/caselle', corpo: {'indirizzo': indirizzo, 'password': password});

  Future<void> rimuoviCasella(int id) => _chiama('DELETE', '/caselle/$id');

  Future<List<Map<String, dynamic>>> mail(int id, {bool nonLette = false}) async =>
      ((await _chiama('GET', '/caselle/$id/mail', query: {if (nonLette) 'nonLette': '1'}))['mail'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  Future<Map<String, dynamic>> leggi(int id, int uid) async =>
      Map<String, dynamic>.from(await _chiama('GET', '/caselle/$id/mail/$uid'));

  Future<void> rispondi(int id, int uid, String testo) =>
      _chiama('POST', '/caselle/$id/rispondi/$uid', corpo: {'testo': testo});

  Future<void> invia(int id, String a, String oggetto, String testo) =>
      _chiama('POST', '/caselle/$id/invia', corpo: {'a': a, 'oggetto': oggetto, 'testo': testo});

  Future<List<Map<String, dynamic>>> regole() async =>
      ((await _chiama('GET', '/regole'))['regole'] as List).map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> nuovaRegola(Map<String, dynamic> r) => _chiama('POST', '/regole', corpo: r);
  Future<void> eliminaRegola(int id) => _chiama('DELETE', '/regole/$id');
  Future<void> attivaRegola(int id, bool on) => _chiama('PATCH', '/regole/$id', corpo: {'attiva': on});

  Future<List<Map<String, dynamic>>> applicaRegole(int id) async =>
      ((await _chiama('POST', '/caselle/$id/regole/applica', corpo: {}))['fatte'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
}
