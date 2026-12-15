// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '/auth/firebase_auth/auth_util.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

// AI replies come from Gemini through Firebase AI Logic (turned on in the
// Firebase console under AI Logic, using the free Gemini Developer API).
// No Gemini key is stored in the app; it uses the app's own Firebase setup.
const String _tdModel = 'gemini-3.1-flash-lite';

Future<String> _tdCallClaude(
    String system, List<Map<String, String>> messages, int maxTokens) async {
  final opts = Firebase.app().options;
  final contents = <Map<String, dynamic>>[];
  for (final m in messages) {
    final text = (m['content'] ?? '').trim();
    if (text.isEmpty) continue;
    final role = m['role'] == 'assistant' ? 'model' : 'user';
    if (contents.isEmpty && role == 'model') continue;
    if (contents.isNotEmpty && contents.last['role'] == role) {
      (contents.last['parts'] as List).add({'text': text});
    } else {
      contents.add({
        'role': role,
        'parts': [
          {'text': text}
        ]
      });
    }
  }
  if (contents.isEmpty) throw Exception('No message to send.');
  final body = <String, dynamic>{
    'contents': contents,
    'generationConfig': {'maxOutputTokens': 2000},
  };
  if (system.isNotEmpty) {
    body['systemInstruction'] = {
      'parts': [
        {'text': system}
      ]
    };
  }
  final headers = <String, String>{
    'Content-Type': 'application/json',
    'x-goog-api-key': opts.apiKey,
  };

  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final token = await user.getIdToken().timeout(const Duration(seconds: 8));
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Firebase ' + token;
      }
    }
  } catch (_) {}
  final url = Uri.parse(
      'https://firebasevertexai.googleapis.com/v1beta/projects/' +
          opts.projectId +
          '/models/' +
          _tdModel +
          ':generateContent');
  final res = await http
      .post(url, headers: headers, body: jsonEncode(body))
      .timeout(const Duration(seconds: 45));
  Map<String, dynamic> data = {};
  try {
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is Map<String, dynamic>) data = decoded;
  } catch (_) {}
  if (res.statusCode != 200) {
    final err = data['error'];
    final msg = err is Map ? (err['message'] ?? '').toString() : '';
    throw Exception('AI error ' +
        res.statusCode.toString() +
        (msg.isEmpty ? '' : ': ' + msg));
  }
  final cands = (data['candidates'] as List?) ?? [];
  final parts = cands.isEmpty
      ? []
      : ((((cands.first as Map)['content'] as Map?) ?? {})['parts'] as List?) ??
          [];
  var text = parts
      .map((x) => (x is Map ? (x['text'] ?? '') : '').toString())
      .join()
      .trim();
  // Gemini sometimes wraps JSON in code fences; remove them.
  if (text.startsWith('```') && text.endsWith('```')) {
    text = text
        .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '');
  }
  return text;
}

DateTime? _tdDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}

double _tdNum(dynamic v) => v is num ? v.toDouble() : 0.0;

// Currency of the trip being viewed (set when the trip loads).
String _tdCurrency = 'USD';

String _tdMoney(double v) => _tdCurrency + ' ' + v.toStringAsFixed(2);

/// Equal split among members. Returns lines like "Sam owes Alex ' + _tdCurrency + ' 40.00".
List<String> _tdSettle(
    List<String> members, List<Map<String, dynamic>> expenses) {
  if (members.isEmpty) return [];
  final total = expenses.fold<double>(0, (a, e) => a + _tdNum(e['amount']));
  final share = total / members.length;
  final net = <String, double>{for (final m in members) m: -share};
  for (final e in expenses) {
    final p = (e['paid_by_name'] ?? '').toString();
    if (p.isEmpty) continue;
    net[p] = (net[p] ?? 0) + _tdNum(e['amount']);
  }
  final debtors = net.entries
      .where((e) => e.value < -0.005)
      .map((e) => MapEntry(e.key, -e.value))
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final creditors = net.entries.where((e) => e.value > 0.005).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final out = <String>[];
  var i = 0, j = 0;
  final dRem = debtors.map((e) => e.value).toList();
  final cRem = creditors.map((e) => e.value).toList();
  while (i < debtors.length && j < creditors.length) {
    final amt = dRem[i] < cRem[j] ? dRem[i] : cRem[j];
    if (amt > 0.005) {
      out.add(
          debtors[i].key + ' owes ' + creditors[j].key + ' ' + _tdMoney(amt));
    }
    dRem[i] -= amt;
    cRem[j] -= amt;
    if (dRem[i] <= 0.005) i++;
    if (cRem[j] <= 0.005) j++;
  }
  return out;
}

List<Color> _tdModeColors(String m) {
  switch (m) {
    case 'Plane':
      return const [Color(0xFF2563EB), Color(0xFF7C3AED)];
    case 'Cruise':
      return const [Color(0xFF0891B2), Color(0xFF0F766E)];
    case 'Bus':
      return const [Color(0xFFF59E0B), Color(0xFFE11D48)];
    case 'Train':
      return const [Color(0xFF8B5CF6), Color(0xFFEC4899)];
    case 'Car':
      return const [Color(0xFF10B981), Color(0xFF047857)];
    default:
      return const [Color(0xFF12A15A), Color(0xFF0E7490)];
  }
}

IconData _tdModeIcon(String m) {
  switch (m) {
    case 'Plane':
      return Icons.flight_rounded;
    case 'Cruise':
      return Icons.directions_boat_filled_rounded;
    case 'Bus':
      return Icons.directions_bus_filled_rounded;
    case 'Train':
      return Icons.train_rounded;
    case 'Car':
      return Icons.directions_car_filled_rounded;
    default:
      return Icons.luggage_rounded;
  }
}

String _tdPrefs(Map<String, dynamic> trip) {
  final mode = (trip['travel_mode'] ?? '').toString();
  final stay = (trip['stay_type'] ?? '').toString();
  final level = (trip['stay_level'] ?? '').toString();
  final types = List<String>.from(trip['trip_types'] ?? []);
  final pace = (trip['pace'] ?? '').toString();
  var out = '';
  if (mode.isNotEmpty) out += 'Mode of travel: ' + mode + '. ';
  if (stay.isNotEmpty) {
    out += 'Stay: ' + stay + (level.isEmpty ? '' : ' (' + level + ')') + '. ';
  }
  if (types.isNotEmpty) out += 'Trip interests: ' + types.join(', ') + '. ';
  if (pace.isNotEmpty) out += 'Pace: ' + pace + '. ';
  return out;
}

class TripDetailView extends StatefulWidget {
  const TripDetailView({
    super.key,
    this.width,
    this.height,
    required this.tripId,
  });

  final double? width;
  final double? height;
  final String tripId;

  @override
  State<TripDetailView> createState() => _TripDetailViewState();
}

class _TripDetailViewState extends State<TripDetailView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final _packCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();
  final _chatScroll = ScrollController();
  final _groupCtrl = TextEditingController();
  final _groupScroll = ScrollController();
  bool _groupAiBusy = false;
  bool _aiBusy = false;
  String _aiBusyLabel = '';
  bool _chatBusy = false;

  DocumentReference<Map<String, dynamic>> get _trip =>
      FirebaseFirestore.instance.collection('trips').doc(widget.tripId);

  @override
  void dispose() {
    _tabs.dispose();
    _packCtrl.dispose();
    _chatCtrl.dispose();
    _chatScroll.dispose();
    _groupCtrl.dispose();
    _groupScroll.dispose();
    super.dispose();
  }

  FlutterFlowTheme get _t => FlutterFlowTheme.of(context);

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _myName() {
    final n = currentUserDisplayName;
    if (n.isNotEmpty) return n;
    final e = currentUserEmail;
    return e.contains('@') ? e.split('@').first : 'Traveler';
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: _t.secondaryText),
        filled: true,
        fillColor: _t.primaryBackground,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _t.alternate),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _t.alternate),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _t.primary),
        ),
      );

  Widget _card({required Widget child, EdgeInsets? padding}) => Container(
        padding: padding ?? const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _t.secondaryBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: child,
      );

  Widget _smallButton(String label, IconData icon, VoidCallback? onTap,
      {bool primary = false}) {
    final bg = primary ? _t.primary : _t.alternate;
    final fg = primary ? Colors.white : _t.primaryText;
    return Material(
      color: onTap == null ? bg.withOpacity(0.5) : bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(color: _t.secondaryText, fontSize: 11)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ],
        ),
      );

  Widget _header(Map<String, dynamic> trip, double spent) {
    final start = _tdDate(trip['start_date']);
    final end = _tdDate(trip['end_date']);
    final fmt = DateFormat('MMM d');
    final dates = (start != null && end != null)
        ? fmt.format(start) +
            ' - ' +
            fmt.format(end) +
            ', ' +
            end.year.toString()
        : '';
    final members = List<String>.from(trip['member_names'] ?? []);
    final budget = _tdNum(trip['budget']);
    final left = budget - spent;
    final code = (trip['invite_code'] ?? '').toString();
    final mode = (trip['travel_mode'] ?? '').toString();
    final stay = (trip['stay_type'] ?? '').toString();
    final level = (trip['stay_level'] ?? '').toString();
    final types = List<String>.from(trip['trip_types'] ?? []);
    final colors = _tdModeColors(mode);
    final used = budget <= 0 ? 0.0 : (spent / budget).clamp(0.0, 1.0);
    Widget chip(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                  color: colors.first.withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(children: [
            Positioned(
              right: -12,
              bottom: -20,
              child: Icon(_tdModeIcon(mode),
                  size: 120, color: Colors.white.withOpacity(0.15)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((trip['destination'] ?? 'Trip').toString(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                if (dates.isNotEmpty)
                  Text(dates,
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.9), fontSize: 13)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (mode.isNotEmpty) chip(_tdModeIcon(mode), mode),
                    if (stay.isNotEmpty)
                      chip(Icons.hotel_rounded,
                          stay + (level.isEmpty ? '' : ' - ' + level)),
                    chip(
                        Icons.group_rounded,
                        members.length.toString() +
                            (members.length == 1 ? ' traveler' : ' travelers')),
                    ...types.take(3).map((x) => chip(Icons.tag_rounded, x)),
                  ],
                ),
                if (code.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: code));
                      _toast('Invite code copied: ' + code);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.share_rounded,
                            size: 14, color: colors.first),
                        const SizedBox(width: 6),
                        Text('Invite friends: ' + code,
                            style: TextStyle(
                                color: colors.first,
                                fontWeight: FontWeight.w700,
                                fontSize: 12)),
                      ]),
                    ),
                  ),
                ],
              ],
            ),
          ]),
        ),
        const SizedBox(height: 12),
        _card(
          child: Column(children: [
            Row(children: [
              _stat('Budget', _tdMoney(budget), _t.primaryText),
              _stat('Spent', _tdMoney(spent), _t.tertiary),
              _stat('Left', _tdMoney(left), left >= 0 ? _t.primary : _t.error),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: used,
                minHeight: 8,
                backgroundColor: _t.alternate,
                color: used < 0.8 ? _t.primary : _t.error,
              ),
            ),
          ]),
        ),
      ],
    );
  }

  StateSetter? _sheetSet;

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    final s = _sheetSet;
    if (s != null) {
      try {
        s(() {});
      } catch (_) {}
    }
  }

  void _openAiSheet(
      Map<String, dynamic> trip, List<Map<String, dynamic>> expenses) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _t.primaryBackground,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        _sheetSet = setS;
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.82,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: _t.alternate,
                      borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [
                        Color(0xFF0EA5E9),
                        Color(0xFF7C3AED),
                        Color(0xFFEC4899),
                        Color(0xFFF59E0B),
                        Color(0xFF0EA5E9),
                      ]),
                    ),
                    child: const Icon(Icons.auto_awesome_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Trip AI',
                            style: TextStyle(
                                color: _t.primaryText,
                                fontWeight: FontWeight.w800,
                                fontSize: 16)),
                        Text(
                            'Knows your plan for ' +
                                (trip['destination'] ?? 'this trip').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: _t.secondaryText, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close_rounded, color: _t.secondaryText),
                  ),
                ]),
                Expanded(child: _chatTab(trip, expenses)),
              ]),
            ),
          ),
        );
      }),
    ).whenComplete(() => _sheetSet = null);
  }

  // ------------------------------------------------------------- itinerary

  Future<void> _editItem(Map<String, dynamic> trip,
      {DocumentReference? ref, Map<String, dynamic>? data}) async {
    final days =
        (trip['num_days'] is num) ? (trip['num_days'] as num).toInt() : 1;
    int day = data == null
        ? 1
        : ((data['day'] is num) ? (data['day'] as num).toInt() : 1);
    final timeCtrl =
        TextEditingController(text: (data?['time'] ?? '').toString());
    final titleCtrl =
        TextEditingController(text: (data?['title'] ?? '').toString());
    final notesCtrl =
        TextEditingController(text: (data?['notes'] ?? '').toString());
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: _t.secondaryBackground,
          title: Text(ref == null ? 'Add to itinerary' : 'Edit activity',
              style: _t.titleMedium),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int>(
                value: day.clamp(1, days < 1 ? 1 : days),
                dropdownColor: _t.secondaryBackground,
                decoration: _dec('Day'),
                style: TextStyle(color: _t.primaryText),
                items: List.generate(
                    days < 1 ? 1 : days,
                    (i) => DropdownMenuItem(
                        value: i + 1,
                        child: Text('Day ' + (i + 1).toString()))),
                onChanged: (v) => setD(() => day = v ?? 1),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: timeCtrl,
                  style: TextStyle(color: _t.primaryText),
                  decoration: _dec('Time, e.g. 09:30')),
              const SizedBox(height: 10),
              TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: _t.primaryText),
                  decoration: _dec('What are you doing?')),
              const SizedBox(height: 10),
              TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  minLines: 1,
                  style: TextStyle(color: _t.primaryText),
                  decoration: _dec('Notes (optional)')),
            ]),
          ),
          actions: [
            if (ref != null)
              TextButton(
                onPressed: () async {
                  await ref.delete();
                  if (ctx.mounted) Navigator.pop(ctx, false);
                },
                child: Text('Delete', style: TextStyle(color: _t.error)),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child:
                    Text('Cancel', style: TextStyle(color: _t.secondaryText))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Save', style: TextStyle(color: _t.primary))),
          ],
        ),
      ),
    );
    if (save != true || titleCtrl.text.trim().isEmpty) return;
    final payload = {
      'day': day,
      'time': timeCtrl.text.trim(),
      'title': titleCtrl.text.trim(),
      'notes': notesCtrl.text.trim(),
    };
    if (ref == null) {
      await _trip.collection('itinerary_items').add(payload);
    } else {
      await ref.update(payload);
    }
  }

  Future<void> _aiItinerary(Map<String, dynamic> trip, bool replace) async {
    final start = _tdDate(trip['start_date']) ?? DateTime.now();
    final days =
        (trip['num_days'] is num) ? (trip['num_days'] as num).toInt() : 3;
    setState(() {
      _aiBusy = true;
      _aiBusyLabel = 'AI is drafting your itinerary...';
    });
    try {
      final prompt = 'Create a day-by-day itinerary for a group trip to ' +
          (trip['destination'] ?? '').toString() +
          ' for ' +
          days.toString() +
          ' days, starting ' +
          DateFormat('MMMM d, yyyy').format(start) +
          '. Total group budget: ' +
          _tdCurrency +
          ' ' +
          _tdNum(trip['budget']).toStringAsFixed(0) +
          ' for ' +
          List<String>.from(trip['member_names'] ?? []).length.toString() +
          ' travelers. ' +
          _tdPrefs(trip) +
          'Give 3 to 5 activities per day, in time order, mixing sights, food and rest. '
              'Return ONLY a JSON array (no other text) of objects with keys: '
              'day (integer starting at 1), time (24h HH:mm), title (short), '
              'notes (one sentence with a tip and a rough cost in ' +
          _tdCurrency +
          ').';
      final reply = await _tdCallClaude(
          'You are an expert, budget-aware travel planner. You reply with valid JSON only.',
          [
            {'role': 'user', 'content': prompt}
          ],
          6000);
      final s = reply.indexOf('[');
      final e = reply.lastIndexOf(']');
      if (s < 0 || e <= s) throw Exception('The AI reply could not be read.');
      final list = jsonDecode(reply.substring(s, e + 1)) as List;
      final batch = FirebaseFirestore.instance.batch();
      if (replace) {
        final old = await _trip.collection('itinerary_items').get();
        for (final d in old.docs) {
          batch.delete(d.reference);
        }
      }
      for (final item in list) {
        if (item is! Map) continue;
        final day = int.tryParse((item['day'] ?? 1).toString()) ?? 1;
        batch.set(_trip.collection('itinerary_items').doc(), {
          'day': day.clamp(1, days < 1 ? 1 : days),
          'time': (item['time'] ?? '').toString(),
          'title': (item['title'] ?? '').toString(),
          'notes': (item['notes'] ?? '').toString(),
        });
      }
      await batch.commit();
      _toast('Itinerary drafted. Tap any activity to edit it.');
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Widget _itineraryTab(Map<String, dynamic> trip) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _trip.collection('itinerary_items').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Center(child: CircularProgressIndicator(color: _t.primary));
        }
        final docs = snap.data!.docs.toList()
          ..sort((a, b) {
            final da = _tdNum(a.data()['day']);
            final db = _tdNum(b.data()['day']);
            if (da != db) return da.compareTo(db);
            return (a.data()['time'] ?? '')
                .toString()
                .compareTo((b.data()['time'] ?? '').toString());
          });
        final start = _tdDate(trip['start_date']);
        final children = <Widget>[
          Wrap(spacing: 8, runSpacing: 8, children: [
            _smallButton(
                'Add activity', Icons.add_rounded, () => _editItem(trip),
                primary: true),
            _smallButton(
                docs.isEmpty ? 'Draft with AI' : 'Redraft with AI',
                Icons.auto_awesome_rounded,
                _aiBusy
                    ? null
                    : () async {
                        if (docs.isNotEmpty) {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: _t.secondaryBackground,
                              title: Text('Replace the itinerary?',
                                  style: _t.titleMedium),
                              content: Text(
                                  'The AI will write a new plan and delete the current activities.',
                                  style: TextStyle(color: _t.secondaryText)),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel')),
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Replace')),
                              ],
                            ),
                          );
                          if (ok != true) return;
                        }
                        await _aiItinerary(trip, docs.isNotEmpty);
                      }),
          ]),
          if (_aiBusy) ...[
            const SizedBox(height: 12),
            Row(children: [
              SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _t.primary)),
              const SizedBox(width: 8),
              Text(_aiBusyLabel, style: TextStyle(color: _t.secondaryText)),
            ]),
          ],
          const SizedBox(height: 12),
        ];
        if (docs.isEmpty) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
                'No activities yet. Add one, or let the AI draft the whole trip.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _t.secondaryText)),
          ));
        }
        int? lastDay;
        for (final d in docs) {
          final data = d.data();
          final day = _tdNum(data['day']).toInt();
          if (day != lastDay) {
            lastDay = day;
            final date = start?.add(Duration(days: day - 1));
            children.add(Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Text(
                  'Day ' +
                      day.toString() +
                      (date != null
                          ? '  ·  ' + DateFormat('EEE, MMM d').format(date)
                          : ''),
                  style: TextStyle(
                      color: _t.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
            ));
          }
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: _t.secondaryBackground,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _editItem(trip, ref: d.reference, data: data),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text((data['time'] ?? '').toString(),
                            style: TextStyle(
                                color: _t.secondary,
                                fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((data['title'] ?? '').toString(),
                                style: TextStyle(
                                    color: _t.primaryText,
                                    fontWeight: FontWeight.w600)),
                            if ((data['notes'] ?? '').toString().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text((data['notes']).toString(),
                                    style: TextStyle(
                                        color: _t.secondaryText, fontSize: 12)),
                              ),
                          ],
                        ),
                      ),
                      Icon(Icons.edit_rounded,
                          size: 16, color: _t.secondaryText),
                    ],
                  ),
                ),
              ),
            ),
          ));
        }
        return ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            children: children);
      },
    );
  }

  // --------------------------------------------------------------- packing

  Future<void> _addPacking(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    await _trip.collection('packing_items').add({
      'name': n,
      'packed': false,
      'added_by': _myName(),
    });
  }

  Future<void> _aiPacking(Map<String, dynamic> trip, List<String> have) async {
    setState(() => _aiBusy = true);
    try {
      final prompt = 'Suggest a packing list for a trip to ' +
          (trip['destination'] ?? '').toString() +
          ' for ' +
          (trip['num_days'] ?? 3).toString() +
          ' days starting ' +
          DateFormat('MMMM d')
              .format(_tdDate(trip['start_date']) ?? DateTime.now()) +
          '. Think about the season and activities there. Already on the list: ' +
          (have.isEmpty ? 'nothing' : have.join(', ')) +
          '. Return ONLY a JSON array of 10 to 15 short item names that are not already on the list.';
      final reply = await _tdCallClaude(
          'You are a practical travel packing assistant. You reply with valid JSON only.',
          [
            {'role': 'user', 'content': prompt}
          ],
          1000);
      final s = reply.indexOf('[');
      final e = reply.lastIndexOf(']');
      if (s < 0 || e <= s) throw Exception('The AI reply could not be read.');
      final list = jsonDecode(reply.substring(s, e + 1)) as List;
      final batch = FirebaseFirestore.instance.batch();
      for (final item in list) {
        final name = item.toString().trim();
        if (name.isEmpty) continue;
        batch.set(_trip.collection('packing_items').doc(), {
          'name': name,
          'packed': false,
          'added_by': 'AI suggestion',
        });
      }
      await batch.commit();
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Widget _packingTab(Map<String, dynamic> trip) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _trip.collection('packing_items').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Center(child: CircularProgressIndicator(color: _t.primary));
        }
        final docs = snap.data!.docs.toList()
          ..sort((a, b) {
            final pa = a.data()['packed'] == true ? 1 : 0;
            final pb = b.data()['packed'] == true ? 1 : 0;
            if (pa != pb) return pa.compareTo(pb);
            return (a.data()['name'] ?? '')
                .toString()
                .toLowerCase()
                .compareTo((b.data()['name'] ?? '').toString().toLowerCase());
          });
        final packed = docs.where((d) => d.data()['packed'] == true).length;
        return ListView(
          padding: const EdgeInsets.only(top: 12, bottom: 24),
          children: [
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _packCtrl,
                  style: TextStyle(color: _t.primaryText),
                  decoration: _dec('Add an item, e.g. Passport'),
                  onSubmitted: (v) {
                    _addPacking(v);
                    _packCtrl.clear();
                  },
                ),
              ),
              const SizedBox(width: 8),
              _SendBtn(
                style: IconButton.styleFrom(backgroundColor: _t.primary),
                onPressed: () {
                  _addPacking(_packCtrl.text);
                  _packCtrl.clear();
                },
                icon: const Icon(Icons.add_rounded, color: Colors.white),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text(
                    packed.toString() +
                        ' of ' +
                        docs.length.toString() +
                        ' packed',
                    style: TextStyle(color: _t.secondaryText)),
              ),
              _smallButton(
                  'Suggest with AI',
                  Icons.auto_awesome_rounded,
                  _aiBusy
                      ? null
                      : () => _aiPacking(
                          trip,
                          docs
                              .map((d) => (d.data()['name'] ?? '').toString())
                              .toList())),
            ]),
            if (docs.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: docs.isEmpty ? 0 : packed / docs.length,
                  minHeight: 6,
                  color: _t.primary,
                  backgroundColor: _t.alternate,
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (docs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                    'Nothing on the list yet. Everyone on the trip sees changes live.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _t.secondaryText)),
              ),
            ...docs.map((d) {
              final data = d.data();
              final isPacked = data['packed'] == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: _t.secondaryBackground,
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    leading: Checkbox(
                      value: isPacked,
                      activeColor: _t.primary,
                      onChanged: (v) =>
                          d.reference.update({'packed': v ?? false}),
                    ),
                    title: Text((data['name'] ?? '').toString(),
                        style: TextStyle(
                          color: isPacked ? _t.secondaryText : _t.primaryText,
                          decoration:
                              isPacked ? TextDecoration.lineThrough : null,
                        )),
                    subtitle: Text(
                        'Added by ' + (data['added_by'] ?? '').toString(),
                        style:
                            TextStyle(color: _t.secondaryText, fontSize: 11)),
                    trailing: IconButton(
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: _t.secondaryText),
                      onPressed: () => d.reference.delete(),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------- expenses

  Future<void> _addExpense(List<String> members) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final me = _myName();
    String payer =
        members.contains(me) ? me : (members.isNotEmpty ? members.first : me);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: _t.secondaryBackground,
          title: Text('Add shared expense', style: _t.titleMedium),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: titleCtrl,
                style: TextStyle(color: _t.primaryText),
                decoration: _dec('What was it? e.g. Dinner')),
            const SizedBox(height: 10),
            TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: _t.primaryText),
                decoration: _dec('Amount in ' + _tdCurrency + '')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: payer,
              dropdownColor: _t.secondaryBackground,
              style: TextStyle(color: _t.primaryText),
              decoration: _dec('Paid by'),
              items: (members.contains(payer) ? members : [payer, ...members])
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setD(() => payer = v ?? payer),
            ),
            const SizedBox(height: 8),
            Text('Split equally between everyone on the trip.',
                style: TextStyle(color: _t.secondaryText, fontSize: 12)),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child:
                    Text('Cancel', style: TextStyle(color: _t.secondaryText))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Add', style: TextStyle(color: _t.primary))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amount =
        double.tryParse(amountCtrl.text.replaceAll(',', '').trim()) ?? 0;
    if (titleCtrl.text.trim().isEmpty || amount <= 0) {
      _toast('Enter a name and an amount above zero.');
      return;
    }
    await _trip.collection('expenses').add({
      'title': titleCtrl.text.trim(),
      'amount': amount,
      'paid_by_name': payer,
      'paid_by_id': payer == me ? currentUserUid : '',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Widget _expensesTab(
      Map<String, dynamic> trip,
      List<Map<String, dynamic>> expenses,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final members = List<String>.from(trip['member_names'] ?? []);
    final lines = _tdSettle(members, expenses);
    final total = expenses.fold<double>(0, (a, e) => a + _tdNum(e['amount']));
    final each = members.isEmpty ? 0.0 : total / members.length;
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      children: [
        Row(children: [
          Expanded(
            child: Text(
                'Total ' + _tdMoney(total) + '  ·  ' + _tdMoney(each) + ' each',
                style: TextStyle(color: _t.secondaryText)),
          ),
          _smallButton(
              'Add expense', Icons.add_rounded, () => _addExpense(members),
              primary: true),
        ]),
        const SizedBox(height: 12),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.swap_horiz_rounded, color: _t.primary, size: 20),
                const SizedBox(width: 6),
                Text('Who owes whom', style: _t.titleSmall),
              ]),
              const SizedBox(height: 8),
              if (lines.isEmpty)
                Text(
                    expenses.isEmpty
                        ? 'Add an expense to see balances.'
                        : 'Everyone is settled up.',
                    style: TextStyle(color: _t.secondaryText))
              else
                ...lines.map((l) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(children: [
                        Icon(Icons.arrow_right_alt_rounded,
                            size: 18, color: _t.tertiary),
                        const SizedBox(width: 4),
                        Expanded(
                            child: Text(l,
                                style: TextStyle(color: _t.primaryText))),
                      ]),
                    )),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (docs.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('No expenses yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _t.secondaryText)),
          ),
        ...docs.map((d) {
          final e = d.data();
          final when = _tdDate(e['created_at']);
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: _t.secondaryBackground,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                leading: CircleAvatar(
                  backgroundColor: _t.alternate,
                  child: Icon(Icons.receipt_long_rounded,
                      size: 18, color: _t.tertiary),
                ),
                title: Text((e['title'] ?? '').toString(),
                    style: TextStyle(
                        color: _t.primaryText, fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Paid by ' +
                        (e['paid_by_name'] ?? '').toString() +
                        (when != null
                            ? '  ·  ' + DateFormat('MMM d').format(when)
                            : ''),
                    style: TextStyle(color: _t.secondaryText, fontSize: 12)),
                trailing: Text(_tdMoney(_tdNum(e['amount'])),
                    style: TextStyle(
                        color: _t.primaryText, fontWeight: FontWeight.w700)),
                onLongPress: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: _t.secondaryBackground,
                      title:
                          Text('Delete this expense?', style: _t.titleMedium),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel')),
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text('Delete',
                                style: TextStyle(color: _t.error))),
                      ],
                    ),
                  );
                  if (ok == true) await d.reference.delete();
                },
              ),
            ),
          );
        }),
        if (docs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Long-press an expense to delete it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _t.secondaryText, fontSize: 11)),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------ chat

  Future<void> _sendChat(Map<String, dynamic> trip, String text,
      List<Map<String, dynamic>> expenses) async {
    final msg = text.trim();
    if (msg.isEmpty || _chatBusy) return;
    _chatCtrl.clear();
    setState(() => _chatBusy = true);
    final chat = _trip.collection('chat_messages');
    try {
      await chat.add({
        'role': 'user',
        'content': msg,
        'created_at': FieldValue.serverTimestamp(),
      });
      final hist = await chat.orderBy('created_at').limitToLast(12).get();
      final messages = <Map<String, String>>[];
      for (final d in hist.docs) {
        final role = d.data()['role'] == 'assistant' ? 'assistant' : 'user';
        final content = (d.data()['content'] ?? '').toString();
        if (content.isEmpty) continue;
        if (messages.isNotEmpty && messages.last['role'] == role) {
          messages.last['content'] = messages.last['content']! + '\n' + content;
        } else {
          messages.add({'role': role, 'content': content});
        }
      }
      while (messages.isNotEmpty && messages.first['role'] != 'user') {
        messages.removeAt(0);
      }
      if (messages.isEmpty) {
        messages.add({'role': 'user', 'content': msg});
      }
      final items = await _trip.collection('itinerary_items').get();
      final plan = items.docs.map((d) {
        final x = d.data();
        return 'Day ' +
            (x['day'] ?? '').toString() +
            ' ' +
            (x['time'] ?? '').toString() +
            ' ' +
            (x['title'] ?? '').toString();
      }).toList()
        ..sort();
      final spent = expenses.fold<double>(0, (a, e) => a + _tdNum(e['amount']));
      final start = _tdDate(trip['start_date']);
      final end = _tdDate(trip['end_date']);
      final system =
          'You are the friendly AI travel assistant inside the Trip Planner app. '
                  'Give concise, practical suggestions (short paragraphs or dash bullet points, under 180 words, plain text only with no markdown or asterisks). '
                  'Be budget-aware and specific to the destination. Trip details: destination ' +
              (trip['destination'] ?? '').toString() +
              (start != null && end != null
                  ? '; dates ' +
                      DateFormat('MMM d, yyyy').format(start) +
                      ' to ' +
                      DateFormat('MMM d, yyyy').format(end)
                  : '') +
              '; ' +
              _tdPrefs(trip) +
              'travelers: ' +
              List<String>.from(trip['member_names'] ?? []).join(', ') +
              '; group budget ' +
              _tdCurrency +
              ' ' +
              _tdNum(trip['budget']).toStringAsFixed(0) +
              ', spent so far ' +
              _tdCurrency +
              ' ' +
              spent.toStringAsFixed(0) +
              '. Current itinerary: ' +
              (plan.isEmpty ? 'none yet' : plan.take(40).join('; ')) +
              '.';
      final reply = await _tdCallClaude(system, messages, 1200);
      await chat.add({
        'role': 'assistant',
        'content': reply.trim(),
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _chatBusy = false);
    }
  }

  Widget _bubble(String role, String text) {
    text =
        text.replaceAll('**', '').replaceAll('### ', '').replaceAll('## ', '');
    final mine = role != 'assistant';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: mine ? _t.primary : _t.secondaryBackground,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: SelectableText(text,
            style: TextStyle(
                color: mine ? Colors.white : _t.primaryText, height: 1.35)),
      ),
    );
  }

  Widget _chatTab(
      Map<String, dynamic> trip, List<Map<String, dynamic>> expenses) {
    const suggestions = [
      'Best local food to try',
      'Rainy day ideas',
      'Ways to save money',
      'Hidden gems nearby',
      'What should we book in advance?',
    ];
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _trip
                .collection('chat_messages')
                .orderBy('created_at')
                .snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return Center(
                    child: CircularProgressIndicator(color: _t.primary));
              }
              final docs = snap.data!.docs;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_chatScroll.hasClients) {
                  _chatScroll.animateTo(_chatScroll.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut);
                }
              });
              return ListView(
                controller: _chatScroll,
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                children: [
                  if (docs.isEmpty)
                    _bubble(
                        'assistant',
                        'Hi! I am your AI trip assistant. Ask me anything about ' +
                            (trip['destination'] ?? 'your trip').toString() +
                            ': food, things to do, getting around, or how to stay on budget.'),
                  ...docs.map((d) => _bubble(
                      (d.data()['role'] ?? 'user').toString(),
                      (d.data()['content'] ?? '').toString())),
                  if (_chatBusy)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('AI is typing...',
                            style: TextStyle(
                                color: _t.secondaryText,
                                fontStyle: FontStyle.italic)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: suggestions
                .map((s) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(s),
                        avatar: Icon(Icons.auto_awesome_rounded,
                            size: 14, color: _t.primary),
                        backgroundColor: _t.alternate,
                        labelStyle:
                            TextStyle(color: _t.primaryText, fontSize: 12),
                        shape: const StadiumBorder(),
                        side: BorderSide.none,
                        onPressed: _chatBusy
                            ? null
                            : () => _sendChat(trip, s, expenses),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _chatCtrl,
              minLines: 1,
              maxLines: 4,
              style: TextStyle(color: _t.primaryText),
              decoration: _dec('Ask the AI about your trip...'),
              onSubmitted: (v) => _sendChat(trip, v, expenses),
            ),
          ),
          const SizedBox(width: 8),
          _SendBtn(
            style: IconButton.styleFrom(backgroundColor: _t.primary),
            onPressed: _chatBusy
                ? null
                : () => _sendChat(trip, _chatCtrl.text, expenses),
            icon: const Icon(Icons.send_rounded, color: Colors.white),
          ),
        ]),
        const SizedBox(height: 8),
      ],
    );
  }

  // ------------------------------------------------------------ group chat

  CollectionReference<Map<String, dynamic>> get _group =>
      _trip.collection('group_messages');

  Future<void> _sendGroup(Map<String, dynamic> trip, String text,
      List<Map<String, dynamic>> expenses) async {
    final msg = text.trim();
    if (msg.isEmpty) return;
    if (msg.length > 1000) {
      _toast('Message is too long (max 1000 characters).');
      return;
    }
    _groupCtrl.clear();
    try {
      await _group.add({
        'sender_id': currentUserUid,
        'sender_name': _myName(),
        'text': msg,
        'is_ai': false,
        'created_at': FieldValue.serverTimestamp(),
      });
      if (msg.toLowerCase().contains('@ai')) {
        await _askGroupAi(trip, expenses,
            'A group member just mentioned @ai. Reply to their latest message.');
      }
    } catch (e) {
      _toast('Could not send: ' + e.toString());
    }
  }

  Future<void> _askGroupAi(Map<String, dynamic> trip,
      List<Map<String, dynamic>> expenses, String task) async {
    if (_groupAiBusy) return;
    setState(() => _groupAiBusy = true);
    try {
      final recent =
          await _group.orderBy('created_at', descending: true).limit(30).get();
      final lines = recent.docs.reversed.map((d) {
        final x = d.data();
        final who = x['is_ai'] == true
            ? 'Trip AI'
            : (x['sender_name'] ?? 'Someone').toString();
        return who + ': ' + (x['text'] ?? '').toString();
      }).join('\n');
      final items = await _trip.collection('itinerary_items').get();
      final plan = items.docs.map((d) {
        final x = d.data();
        return 'Day ' +
            (x['day'] ?? '').toString() +
            ' ' +
            (x['time'] ?? '').toString() +
            ' ' +
            (x['title'] ?? '').toString();
      }).toList()
        ..sort();
      final spent = expenses.fold<double>(0, (a, e) => a + _tdNum(e['amount']));
      final members = List<String>.from(trip['member_names'] ?? []);
      final settle = _tdSettle(members, expenses);
      final system = 'You are "Trip AI", a friendly helper inside a group chat of friends planning a trip together '
              'in the Trip Planner app. Keep replies short (under 120 words), warm and practical. '
              'Use simple dash bullet points when listing options, plain text only with no markdown or asterisks. Address people by name when it helps. '
              'Never invent bookings or prices as facts; give rough estimates only. Trip: ' +
          (trip['destination'] ?? '').toString() +
          '; members: ' +
          members.join(', ') +
          '; group budget ' +
          _tdCurrency +
          ' ' +
          _tdNum(trip['budget']).toStringAsFixed(0) +
          ', spent ' +
          _tdCurrency +
          ' ' +
          spent.toStringAsFixed(0) +
          '; settle-up: ' +
          (settle.isEmpty ? 'everyone is even' : settle.join('; ')) +
          '; itinerary: ' +
          (plan.isEmpty ? 'none yet' : plan.take(30).join('; ')) +
          '.';
      final user = 'Recent group chat (oldest first):\n' +
          (lines.isEmpty ? '(no messages yet)' : lines) +
          '\n\nTask: ' +
          task;
      final reply = await _tdCallClaude(
          system,
          [
            {'role': 'user', 'content': user}
          ],
          700);
      await _group.add({
        'sender_id': 'ai',
        'sender_name': 'Trip AI',
        'text': reply.trim(),
        'is_ai': true,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _groupAiBusy = false);
    }
  }

  Color _nameColor(String name) {
    const palette = [
      Color(0xFF2E9E6B),
      Color(0xFF3B82F6),
      Color(0xFFE07A2E),
      Color(0xFF9B5DE5),
      Color(0xFFD94B6A),
      Color(0xFF1FA2B8),
    ];
    var h = 0;
    for (final c in name.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return palette[h % palette.length];
  }

  Widget _groupBubble(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final x = d.data();
    final isAi = x['is_ai'] == true;
    final mine = !isAi && x['sender_id'] == currentUserUid;
    final name = (x['sender_name'] ?? 'Someone').toString();
    final text = (x['text'] ?? '')
        .toString()
        .replaceAll('**', '')
        .replaceAll('### ', '')
        .replaceAll('## ', '');
    final at = _tdDate(x['created_at']);
    final time = at == null ? '' : DateFormat('h:mm a').format(at);
    final bg = mine
        ? _t.primary
        : isAi
            ? _t.primary.withOpacity(0.12)
            : _t.secondaryBackground;
    final fg = mine ? Colors.white : _t.primaryText;
    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      constraints: const BoxConstraints(maxWidth: 290),
      decoration: BoxDecoration(
        color: bg,
        border: isAi ? Border.all(color: _t.primary.withOpacity(0.4)) : null,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (isAi)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(Icons.auto_awesome_rounded,
                        size: 13, color: _t.primary),
                  ),
                Text(name,
                    style: TextStyle(
                        color: isAi ? _t.primary : _nameColor(name),
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ]),
            ),
          SelectableText(text, style: TextStyle(color: fg, height: 1.35)),
          if (time.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(time,
                  style: TextStyle(
                      color: mine
                          ? Colors.white.withOpacity(0.75)
                          : _t.secondaryText,
                      fontSize: 10)),
            ),
        ],
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: mine
            ? () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: _t.secondaryBackground,
                    title: Text('Delete message?',
                        style: TextStyle(color: _t.primaryText)),
                    content: Text('This removes it for everyone in the trip.',
                        style: TextStyle(color: _t.secondaryText)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Delete',
                              style: TextStyle(color: _t.error))),
                    ],
                  ),
                );
                if (ok == true) await d.reference.delete();
              }
            : null,
        child: bubble,
      ),
    );
  }

  Widget _groupTab(
      Map<String, dynamic> trip, List<Map<String, dynamic>> expenses) {
    final members = List<String>.from(trip['member_names'] ?? []);
    final code = (trip['invite_code'] ?? '').toString();
    const aiPrompts = <List<String>>[
      [
        'Plan for today',
        'Suggest a simple plan for the group for today based on the itinerary and budget.'
      ],
      [
        'Where to eat?',
        'Suggest 3 places or types of food the group could try, with rough cost per person, as a quick poll.'
      ],
      [
        'Summarize chat',
        'Summarize what the group has decided and what is still open, in 3 to 5 bullets.'
      ],
      [
        'Settle up',
        'Remind everyone who owes whom right now in a friendly way.'
      ],
      [
        'Fun idea',
        'Suggest one fun, low-cost group activity that fits this trip.'
      ],
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _card(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(Icons.groups_rounded, color: _t.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        members.length.toString() +
                            (members.length == 1 ? ' member' : ' members'),
                        style: TextStyle(
                            color: _t.primaryText,
                            fontWeight: FontWeight.w700)),
                    Text(
                        members.length <= 1
                            ? 'Share code ' +
                                code +
                                ' so friends can tap Join with code.'
                            : members.join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            TextStyle(color: _t.secondaryText, fontSize: 12)),
                  ],
                ),
              ),
              if (code.isNotEmpty)
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    _toast('Invite code ' + code + ' copied');
                  },
                  icon: Icon(Icons.copy_rounded, size: 16, color: _t.primary),
                  label: Text(code,
                      style: TextStyle(
                          color: _t.primary, fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _group.orderBy('created_at').limitToLast(200).snapshots(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Could not load the group chat. Check that you are signed in and a member of this trip.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _t.secondaryText)),
                  ),
                );
              }
              if (!snap.hasData) {
                return Center(
                    child: CircularProgressIndicator(color: _t.primary));
              }
              final docs = snap.data!.docs;
              if (docs.isEmpty && !_groupAiBusy) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.forum_rounded,
                          size: 44, color: _t.secondaryText),
                      const SizedBox(height: 10),
                      Text('No messages yet',
                          style: TextStyle(
                              color: _t.primaryText,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                          'Say hi to your travel group. Type @ai in a message, or tap a suggestion below, to get help from Trip AI.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: _t.secondaryText, fontSize: 12)),
                    ]),
                  ),
                );
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_groupScroll.hasClients) {
                  _groupScroll.animateTo(_groupScroll.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut);
                }
              });
              return ListView(
                controller: _groupScroll,
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                children: [
                  ...docs.map(_groupBubble),
                  if (_groupAiBusy)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('Trip AI is typing...',
                            style: TextStyle(
                                color: _t.secondaryText,
                                fontStyle: FontStyle.italic)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: aiPrompts
                .map((p) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(p[0]),
                        avatar: Icon(Icons.auto_awesome_rounded,
                            size: 14, color: _t.primary),
                        backgroundColor: _t.alternate,
                        labelStyle:
                            TextStyle(color: _t.primaryText, fontSize: 12),
                        shape: const StadiumBorder(),
                        side: BorderSide.none,
                        onPressed: _groupAiBusy
                            ? null
                            : () => _askGroupAi(
                                trip, expenses, _myName() + ' asked: ' + p[1]),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _groupCtrl,
              minLines: 1,
              maxLines: 4,
              style: TextStyle(color: _t.primaryText),
              decoration: _dec('Message the group (type @ai for help)'),
              onSubmitted: (v) => _sendGroup(trip, v, expenses),
            ),
          ),
          const SizedBox(width: 8),
          _SendBtn(
            style: IconButton.styleFrom(backgroundColor: _t.primary),
            onPressed: () => _sendGroup(trip, _groupCtrl.text, expenses),
            icon: const Icon(Icons.send_rounded, color: Colors.white),
          ),
        ]),
        const SizedBox(height: 8),
      ],
    );
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _trip.snapshots(),
        builder: (context, tripSnap) {
          if (tripSnap.hasError) {
            return Center(
                child: Text('Could not load this trip.',
                    style: TextStyle(color: _t.error)));
          }
          if (!tripSnap.hasData) {
            return Center(child: CircularProgressIndicator(color: _t.primary));
          }
          if (!tripSnap.data!.exists) {
            return Center(
                child: Text('This trip no longer exists.',
                    style: TextStyle(color: _t.secondaryText)));
          }
          final trip = tripSnap.data!.data() ?? {};
          _tdCurrency = (trip['currency'] ?? 'USD').toString();
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _trip
                .collection('expenses')
                .orderBy('created_at', descending: true)
                .snapshots(),
            builder: (context, expSnap) {
              final expDocs = expSnap.data?.docs ?? [];
              final expenses = expDocs.map((d) => d.data()).toList();
              final spent =
                  expenses.fold<double>(0, (a, e) => a + _tdNum(e['amount']));
              return Stack(children: [
                NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(child: _header(trip, spent)),
                    SliverToBoxAdapter(child: const SizedBox(height: 8)),
                  ],
                  body: Column(
                    children: [
                      TabBar(
                        controller: _tabs,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        labelColor: _t.primary,
                        unselectedLabelColor: _t.secondaryText,
                        indicatorColor: _t.primary,
                        dividerColor: _t.alternate,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                        tabs: const [
                          Tab(text: 'Itinerary'),
                          Tab(text: 'Packing'),
                          Tab(text: 'Expenses'),
                          Tab(text: 'Group'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabs,
                          children: [
                            _itineraryTab(trip),
                            _packingTab(trip),
                            _expensesTab(trip, expenses, expDocs),
                            _groupTab(trip, expenses),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 64,
                  child: _AiBubble(onTap: () => _openAiSheet(trip, expenses)),
                ),
              ]);
            },
          );
        },
      ),
    );
  }
}

/// Floating AI chat bubble (lower right), animated like Meta AI in Messenger.
class _AiBubble extends StatefulWidget {
  const _AiBubble({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_AiBubble> createState() => _AiBubbleState();
}

class _AiBubbleState extends State<_AiBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ask Trip AI',
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final pulse = (math.sin(t * 2 * math.pi) + 1) / 2;
            return SizedBox(
              width: 74,
              height: 74,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 62 + pulse * 10,
                    height: 62 + pulse * 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF7C3AED)
                          .withOpacity(0.10 + (1 - pulse) * 0.12),
                    ),
                  ),
                  Transform.rotate(
                    angle: t * 2 * math.pi,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(colors: [
                          Color(0xFF0EA5E9),
                          Color(0xFF7C3AED),
                          Color(0xFFEC4899),
                          Color(0xFFF59E0B),
                          Color(0xFF12A15A),
                          Color(0xFF0EA5E9),
                        ]),
                        boxShadow: [
                          BoxShadow(
                              color: Color(0x557C3AED),
                              blurRadius: 16,
                              offset: Offset(0, 6)),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    width: 50,
                    height: 50,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1E1B4B), Color(0xFF3730A3)],
                      ),
                    ),
                    child: Transform.scale(
                      scale: 0.92 + pulse * 0.12,
                      child: const Icon(Icons.auto_awesome_rounded,
                          color: Colors.white, size: 24),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SendBtn extends StatelessWidget {
  const _SendBtn({this.style, required this.onPressed, required this.icon});
  final ButtonStyle? style;
  final VoidCallback? onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    const c = Color(0xFF12A15A);
    return Material(
      color: onPressed == null ? c.withOpacity(0.5) : c,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(width: 44, height: 44, child: Center(child: icon)),
      ),
    );
  }
}
