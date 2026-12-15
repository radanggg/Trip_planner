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
import 'package:go_router/go_router.dart';
import '/auth/firebase_auth/auth_util.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

// AI replies come from Gemini through Firebase AI Logic (turned on in the
// Firebase console under AI Logic, using the free Gemini Developer API).
// No Gemini key is stored in the app; it uses the app's own Firebase setup.
const String _aaModel = 'gemini-3.1-flash-lite';

Future<String> _aaCallClaude(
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
          _aaModel +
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

/// Full-screen AI travel assistant (the AI Assistant page).
class AiAssistantChat extends StatefulWidget {
  const AiAssistantChat({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<AiAssistantChat> createState() => _AiAssistantChatState();
}

class _AiAssistantChatState extends State<AiAssistantChat>
    with SingleTickerProviderStateMixin {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, String>> _msgs = [];
  bool _busy = false;
  String _tripContext = '';
  late final AnimationController _dots = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat();

  static const _suggestions = [
    [
      'Weekend under USD 300',
      'Plan a 3-day weekend getaway for 3 friends under USD 300 total.',
      'savings'
    ],
    [
      'Plane, cruise or bus?',
      'How do I choose between plane, cruise and bus for a group trip? Compare cost, time and comfort.',
      'compare'
    ],
    [
      'Beach packing list',
      'Give me a short packing checklist for a 4-day beach trip.',
      'luggage'
    ],
    [
      'Where to stay',
      'What should we look for when choosing a hotel, resort, hostel or rental for a group?',
      'hotel'
    ],
    [
      'Split costs fairly',
      'What is the fairest way for friends to split shared trip costs?',
      'split'
    ],
    [
      'Hidden gems in Asia',
      'Suggest 5 underrated destinations in Southeast Asia for a budget group trip.',
      'explore'
    ],
  ];

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    _dots.dispose();
    super.dispose();
  }

  FlutterFlowTheme get _t => FlutterFlowTheme.of(context);

  String _myName() {
    final n = currentUserDisplayName;
    if (n.isNotEmpty) return n;
    final e = currentUserEmail;
    return e.contains('@') ? e.split('@').first : 'Traveler';
  }

  IconData _icon(String k) {
    switch (k) {
      case 'savings':
        return Icons.savings_rounded;
      case 'compare':
        return Icons.compare_arrows_rounded;
      case 'luggage':
        return Icons.luggage_rounded;
      case 'hotel':
        return Icons.hotel_rounded;
      case 'split':
        return Icons.call_split_rounded;
      default:
        return Icons.travel_explore_rounded;
    }
  }

  Future<void> _loadTrips() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('trips')
          .where('member_ids', arrayContains: currentUserUid)
          .get();
      final parts = snap.docs.map((d) {
        final x = d.data();
        final s = x['start_date'];
        final date = s is Timestamp
            ? DateFormat('MMM d, yyyy').format(s.toDate())
            : 'no date';
        return (x['destination'] ?? 'Trip').toString() +
            ' (' +
            date +
            ', ' +
            (x['num_days'] ?? '?').toString() +
            ' days, by ' +
            (x['travel_mode'] ?? 'any mode').toString() +
            ', stay: ' +
            (x['stay_type'] ?? 'not set').toString() +
            ', budget ' +
            (x['currency'] ?? 'USD').toString() +
            ' ' +
            (x['budget'] ?? 0).toString() +
            ')';
      }).toList();
      _tripContext = parts.isEmpty ? 'none yet' : parts.join('; ');
    } catch (_) {
      _tripContext = 'unknown';
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    final msg = text.trim();
    if (msg.isEmpty || _busy) return;
    _ctrl.clear();
    setState(() {
      _msgs.add({'role': 'user', 'content': msg});
      _busy = true;
    });
    _scrollDown();
    try {
      final system = 'You are Trip AI, the friendly travel assistant inside the Trip Planner app. '
              'Help groups of friends and families plan trips: destinations, mode of travel (plane, cruise, bus, train, car), '
              'where to stay, itineraries, packing, budgets and fair cost splitting. '
              'Keep answers short and practical (under 180 words), use simple dash bullet points, plain text only (no markdown, no asterisks, no headings), and give rough estimates when useful. '
              'The user is ' +
          _myName() +
          '. Their trips in the app: ' +
          _tripContext +
          '.';
      final history = _msgs
          .where((m) => (m['content'] ?? '').isNotEmpty)
          .toList()
          .reversed
          .take(16)
          .toList()
          .reversed
          .toList();
      while (history.isNotEmpty && history.first['role'] != 'user') {
        history.removeAt(0);
      }
      final reply = await _aaCallClaude(system, history, 1200);
      if (!mounted) return;
      setState(() => _msgs.add({'role': 'assistant', 'content': reply.trim()}));
    } catch (e) {
      if (!mounted) return;
      setState(() => _msgs.add({
            'role': 'assistant',
            'content': 'Sorry, I could not answer just now. ' + e.toString()
          }));
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollDown();
    }
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.goNamed('TripspageHomeListingPage');
    }
  }

  Widget _avatar(double size) {
    return Container(
      width: size,
      height: size,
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
      padding: const EdgeInsets.all(3),
      child: Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient:
              LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF3730A3)]),
        ),
        child: Icon(Icons.auto_awesome_rounded,
            color: Colors.white, size: size * 0.45),
      ),
    );
  }

  Widget _bubble(Map<String, String> m) {
    final mine = m['role'] == 'user';
    final text = (m['content'] ?? '')
        .replaceAll('**', '')
        .replaceAll('### ', '')
        .replaceAll('## ', '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[_avatar(28), const SizedBox(width: 8)],
          Flexible(
            child: GestureDetector(
              onLongPress: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Copied')));
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: mine
                      ? const LinearGradient(
                          colors: [Color(0xFF12A15A), Color(0xFF0E7490)])
                      : null,
                  color: mine ? null : _t.secondaryBackground,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 18 : 4),
                    bottomRight: Radius.circular(mine ? 4 : 18),
                  ),
                  border: mine ? null : Border.all(color: _t.alternate),
                ),
                child: SelectableText(text,
                    style: TextStyle(
                        color: mine ? Colors.white : _t.primaryText,
                        height: 1.4)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typing() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        _avatar(28),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _t.secondaryBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _t.alternate),
          ),
          child: AnimatedBuilder(
            animation: _dots,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final v = math.sin((_dots.value * 2 * math.pi) - i * 0.9);
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 7,
                  height: 7,
                  transform: Matrix4.translationValues(0, -v * 3, 0),
                  decoration: BoxDecoration(
                    color: _t.secondaryText.withOpacity(0.5 + v * 0.3),
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _welcome() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(child: _avatar(76)),
        const SizedBox(height: 12),
        Text('Hi ' + _myName() + ', I am Trip AI',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _t.primaryText,
                fontSize: 20,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
            'Ask me about destinations, flights vs cruises vs buses, hotels, packing or splitting costs.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _t.secondaryText, fontSize: 13)),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _suggestions.map((s) {
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _send(s[1]),
                child: Container(
                  width: w,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _t.secondaryBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _t.alternate),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(_icon(s[2]), color: _t.primary, size: 22),
                      const SizedBox(height: 8),
                      Text(s[0],
                          style: TextStyle(
                              color: _t.primaryText,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Column(
        children: [
          Row(children: [
            IconButton(
              onPressed: _back,
              icon: Icon(Icons.arrow_back_rounded, color: _t.primaryText),
            ),
            _avatar(40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Trip AI',
                      style: TextStyle(
                          color: _t.primaryText,
                          fontWeight: FontWeight.w800,
                          fontSize: 17)),
                  Row(children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: Color(0xFF22C55E), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text('Your travel assistant',
                        style:
                            TextStyle(color: _t.secondaryText, fontSize: 12)),
                  ]),
                ],
              ),
            ),
            if (_msgs.isNotEmpty)
              IconButton(
                tooltip: 'New chat',
                onPressed: () => setState(() => _msgs.clear()),
                icon: Icon(Icons.refresh_rounded, color: _t.secondaryText),
              ),
          ]),
          Divider(color: _t.alternate, height: 12),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: [
                if (_msgs.isEmpty) _welcome(),
                ..._msgs.map(_bubble),
                if (_busy) _typing(),
              ],
            ),
          ),
          if (_msgs.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _suggestions
                    .map((s) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar:
                                Icon(_icon(s[2]), size: 14, color: _t.primary),
                            label: Text(s[0]),
                            labelStyle:
                                TextStyle(color: _t.primaryText, fontSize: 12),
                            backgroundColor: _t.secondaryBackground,
                            side: BorderSide(color: _t.alternate),
                            shape: const StadiumBorder(),
                            onPressed: _busy ? null : () => _send(s[1]),
                          ),
                        ))
                    .toList(),
              ),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
            decoration: BoxDecoration(
              color: _t.secondaryBackground,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _t.alternate),
            ),
            child: Row(children: [
              Icon(Icons.auto_awesome_rounded, color: _t.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  minLines: 1,
                  maxLines: 4,
                  style: TextStyle(color: _t.primaryText),
                  decoration: InputDecoration(
                    hintText: 'Ask Trip AI anything...',
                    hintStyle: TextStyle(color: _t.secondaryText),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onSubmitted: _send,
                ),
              ),
              _SendBtn(
                style: IconButton.styleFrom(backgroundColor: _t.primary),
                onPressed: _busy ? null : () => _send(_ctrl.text),
                icon: const Icon(Icons.send_rounded,
                    color: Colors.white, size: 20),
              ),
            ]),
          ),
          const SizedBox(height: 8),
        ],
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
