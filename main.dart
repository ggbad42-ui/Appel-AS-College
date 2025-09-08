import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'services/firebase_service.dart';
import 'package:telephony/telephony.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FirebaseAuth.instance.signInAnonymously();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Appel Sport Collège',
      theme: ThemeData(useMaterial3: true),
      home: const AppelScreen(),
    );
  }
}

class AppelScreen extends StatefulWidget {
  const AppelScreen({super.key});
  @override
  State<AppelScreen> createState() => _AppelScreenState();
}

class _AppelScreenState extends State<AppelScreen> {
  final FirebaseService _svc = FirebaseService();
  final Map<String, bool> _absents = {};
  bool _loading = true;
  List<Map<String, dynamic>> _eleves = [];
  final Telephony telephony = Telephony.instance;
  bool _smsPermissionGranted = false;

  // personalization fields stored locally
  String _enseignant = '';
  String _horaire = '';
  String _lieu = '';
  String _template = "Bonjour, {prenom} était absent(e) à l'entraînement du {date}. Enseignant: {enseignant}. Horaire: {horaire}. Lieu: {lieu}.";

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final granted = await telephony.requestPhoneAndSmsPermissions ?? false;
    setState(() => _smsPermissionGranted = granted);
    await _loadSettings();
    _load();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _enseignant = prefs.getString('enseignant') ?? '';
      _horaire = prefs.getString('horaire') ?? '';
      _lieu = prefs.getString('lieu') ?? '';
      _template = prefs.getString('template') ?? _template;
    });
  }

  Future<void> _saveSettings(String enseignant, String horaire, String lieu, String template) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('enseignant', enseignant);
    await prefs.setString('horaire', horaire);
    await prefs.setString('lieu', lieu);
    await prefs.setString('template', template);
    setState(() {
      _enseignant = enseignant;
      _horaire = horaire;
      _lieu = lieu;
      _template = template;
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await _svc.seedDemoIfEmpty();
    final data = await _svc.fetchEleves();
    setState(() {
      _eleves = data;
      _absents.clear();
      for (final e in _eleves) {
        _absents[e['id']] = false;
      }
      _loading = false;
    });
  }

  String _formatMessage(Map<String, dynamic> eleve, DateTime date) {
    String msg = _template;
    final prenom = eleve['prenom'] ?? '';
    final dateStr = DateFormat('dd/MM/yyyy').format(date);
    msg = msg.replaceAll('{prenom}', prenom);
    msg = msg.replaceAll('{date}', dateStr);
    msg = msg.replaceAll('{enseignant}', _enseignant);
    msg = msg.replaceAll('{horaire}', _horaire);
    msg = msg.replaceAll('{lieu}', _lieu);
    return msg;
  }

  Future<void> _valider() async {
    final now = DateTime.now();
    final toAbsent = _absents.entries.where((e) => e.value).map((e) => e.key).toList();

    for (final id in toAbsent) {
      await _svc.addAbsence(eleveId: id, date: now);
      final eleve = _eleves.firstWhere((el) => el['id'] == id, orElse: () => null);
      if (eleve != null) {
        final prenom = eleve['prenom'] ?? '';
        final telParent = eleve['tel_parent'] ?? '';
        final message = _formatMessage(eleve, now);

        if (_smsPermissionGranted && telParent != null && telParent.toString().trim().isNotEmpty) {
          try {
            await telephony.sendSms(
              to: telParent.toString(),
              message: message,
            );
          } catch (e) {
            debugPrint('Erreur envoi SMS à $telParent : $e');
          }
        }
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Absences enregistrées (${toAbsent.length}) — SMS envoyés si permissions OK.')),
      );
    }

    setState(() {
      for (final id in toAbsent) {
        _absents[id] = false;
      }
    });
  }

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(
      enseignant: _enseignant,
      horaire: _horaire,
      lieu: _lieu,
      template: _template,
      onSave: _saveSettings,
    )));
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('dd/MM/yyyy – HH:mm').format(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appel — Association Sportive'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: _openSettings, icon: const Icon(Icons.settings)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Séance du $dateStr', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('${_eleves.length} élèves'),
                    ],
                  ),
                ),
                if (!_smsPermissionGranted)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      'Autorisation SMS refusée — l\\'appli ne pourra pas envoyer de SMS. Va dans les paramètres de l\\'appli pour autoriser.',
                      style: TextStyle(color: Colors.red[700]),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _eleves.length,
                    itemBuilder: (context, i) {
                      final e = _eleves[i];
                      final id = e['id'] as String;
                      final checked = _absents[id] ?? false;
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (val) => setState(() => _absents[id] = val ?? false),
                        title: Text('${e['prenom']} ${e['nom']}'),
                        subtitle: Text('Classe ${e['classe']} • Parent: ${e['tel_parent'] ?? ''}'),
                        secondary: const Icon(Icons.person),
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: const Text('Valider l\\'appel'),
                        onPressed: _valider,
                      ),
                    ),
                  ),
                )
              ],
            ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final String enseignant;
  final String horaire;
  final String lieu;
  final String template;
  final Future<void> Function(String, String, String, String) onSave;

  const SettingsScreen({super.key, required this.enseignant, required this.horaire, required this.lieu, required this.template, required this.onSave});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _enseignantCtrl;
  late TextEditingController _horaireCtrl;
  late TextEditingController _lieuCtrl;
  late TextEditingController _templateCtrl;

  @override
  void initState() {
    super.initState();
    _enseignantCtrl = TextEditingController(text: widget.enseignant);
    _horaireCtrl = TextEditingController(text: widget.horaire);
    _lieuCtrl = TextEditingController(text: widget.lieu);
    _templateCtrl = TextEditingController(text: widget.template);
  }

  @override
  void dispose() {
    _enseignantCtrl.dispose();
    _horaireCtrl.dispose();
    _lieuCtrl.dispose();
    _templateCtrl.dispose();
    super.dispose();
  }

  void _save() async {
    await widget.onSave(_enseignantCtrl.text.trim(), _horaireCtrl.text.trim(), _lieuCtrl.text.trim(), _templateCtrl.text.trim());
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: ListView(
          children: [
            TextField(
              controller: _enseignantCtrl,
              decoration: const InputDecoration(labelText: 'Nom de l\\'enseignant'),
            ),
            TextField(
              controller: _horaireCtrl,
              decoration: const InputDecoration(labelText: 'Horaire (ex: 16h-17h)'),
            ),
            TextField(
              controller: _lieuCtrl,
              decoration: const InputDecoration(labelText: 'Lieu (ex: Gymnase)'),
            ),
            const SizedBox(height: 12),
            Text('Template du message (utilise {prenom}, {date}, {enseignant}, {horaire}, {lieu})', style: TextStyle(fontWeight: FontWeight.bold)),
            TextField(
              controller: _templateCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Bonjour, {prenom} ...'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: const Text('Sauvegarder'),
            )
          ],
        ),
      ),
    );
  }
}