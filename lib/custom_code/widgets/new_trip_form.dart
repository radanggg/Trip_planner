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
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:go_router/go_router.dart';
import '/auth/firebase_auth/auth_util.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'dart:async';

// AI replies come from Gemini through Firebase AI Logic (turned on in the
// Firebase console under AI Logic, using the free Gemini Developer API).
// No Gemini key is stored in the app; it uses the app's own Firebase setup.
const String _nfModel = 'gemini-3.1-flash-lite';

Future<String> _nfCallClaude(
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
          _nfModel +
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

// Currency chosen in the form; used in the AI itinerary prompt.
String _nfCurrency = 'USD';

// All circulating world currencies (ISO 4217): [code, name].
const List<List<String>> _nfCurrencies = [
  ['AED', 'UAE Dirham'],
  ['AFN', 'Afghan Afghani'],
  ['ALL', 'Albanian Lek'],
  ['AMD', 'Armenian Dram'],
  ['AOA', 'Angolan Kwanza'],
  ['ARS', 'Argentine Peso'],
  ['AUD', 'Australian Dollar'],
  ['AWG', 'Aruban Florin'],
  ['AZN', 'Azerbaijani Manat'],
  ['BAM', 'Bosnia-Herzegovina Mark'],
  ['BBD', 'Barbadian Dollar'],
  ['BDT', 'Bangladeshi Taka'],
  ['BHD', 'Bahraini Dinar'],
  ['BIF', 'Burundian Franc'],
  ['BMD', 'Bermudian Dollar'],
  ['BND', 'Brunei Dollar'],
  ['BOB', 'Bolivian Boliviano'],
  ['BRL', 'Brazilian Real'],
  ['BSD', 'Bahamian Dollar'],
  ['BTN', 'Bhutanese Ngultrum'],
  ['BWP', 'Botswana Pula'],
  ['BYN', 'Belarusian Ruble'],
  ['BZD', 'Belize Dollar'],
  ['CAD', 'Canadian Dollar'],
  ['CDF', 'Congolese Franc'],
  ['CHF', 'Swiss Franc'],
  ['CLP', 'Chilean Peso'],
  ['CNY', 'Chinese Yuan'],
  ['COP', 'Colombian Peso'],
  ['CRC', 'Costa Rican Colon'],
  ['CUP', 'Cuban Peso'],
  ['CVE', 'Cape Verdean Escudo'],
  ['CZK', 'Czech Koruna'],
  ['DJF', 'Djiboutian Franc'],
  ['DKK', 'Danish Krone'],
  ['DOP', 'Dominican Peso'],
  ['DZD', 'Algerian Dinar'],
  ['EGP', 'Egyptian Pound'],
  ['ERN', 'Eritrean Nakfa'],
  ['ETB', 'Ethiopian Birr'],
  ['EUR', 'Euro'],
  ['FJD', 'Fijian Dollar'],
  ['FKP', 'Falkland Islands Pound'],
  ['GBP', 'British Pound'],
  ['GEL', 'Georgian Lari'],
  ['GHS', 'Ghanaian Cedi'],
  ['GIP', 'Gibraltar Pound'],
  ['GMD', 'Gambian Dalasi'],
  ['GNF', 'Guinean Franc'],
  ['GTQ', 'Guatemalan Quetzal'],
  ['GYD', 'Guyanese Dollar'],
  ['HKD', 'Hong Kong Dollar'],
  ['HNL', 'Honduran Lempira'],
  ['HTG', 'Haitian Gourde'],
  ['HUF', 'Hungarian Forint'],
  ['IDR', 'Indonesian Rupiah'],
  ['ILS', 'Israeli New Shekel'],
  ['INR', 'Indian Rupee'],
  ['IQD', 'Iraqi Dinar'],
  ['IRR', 'Iranian Rial'],
  ['ISK', 'Icelandic Krona'],
  ['JMD', 'Jamaican Dollar'],
  ['JOD', 'Jordanian Dinar'],
  ['JPY', 'Japanese Yen'],
  ['KES', 'Kenyan Shilling'],
  ['KGS', 'Kyrgyzstani Som'],
  ['KHR', 'Cambodian Riel'],
  ['KMF', 'Comorian Franc'],
  ['KPW', 'North Korean Won'],
  ['KRW', 'South Korean Won'],
  ['KWD', 'Kuwaiti Dinar'],
  ['KYD', 'Cayman Islands Dollar'],
  ['KZT', 'Kazakhstani Tenge'],
  ['LAK', 'Lao Kip'],
  ['LBP', 'Lebanese Pound'],
  ['LKR', 'Sri Lankan Rupee'],
  ['LRD', 'Liberian Dollar'],
  ['LSL', 'Lesotho Loti'],
  ['LYD', 'Libyan Dinar'],
  ['MAD', 'Moroccan Dirham'],
  ['MDL', 'Moldovan Leu'],
  ['MGA', 'Malagasy Ariary'],
  ['MKD', 'Macedonian Denar'],
  ['MMK', 'Myanmar Kyat'],
  ['MNT', 'Mongolian Tugrik'],
  ['MOP', 'Macanese Pataca'],
  ['MRU', 'Mauritanian Ouguiya'],
  ['MUR', 'Mauritian Rupee'],
  ['MVR', 'Maldivian Rufiyaa'],
  ['MWK', 'Malawian Kwacha'],
  ['MXN', 'Mexican Peso'],
  ['MYR', 'Malaysian Ringgit'],
  ['MZN', 'Mozambican Metical'],
  ['NAD', 'Namibian Dollar'],
  ['NGN', 'Nigerian Naira'],
  ['NIO', 'Nicaraguan Cordoba'],
  ['NOK', 'Norwegian Krone'],
  ['NPR', 'Nepalese Rupee'],
  ['NZD', 'New Zealand Dollar'],
  ['OMR', 'Omani Rial'],
  ['PAB', 'Panamanian Balboa'],
  ['PEN', 'Peruvian Sol'],
  ['PGK', 'Papua New Guinean Kina'],
  ['PHP', 'Philippine Peso'],
  ['PKR', 'Pakistani Rupee'],
  ['PLN', 'Polish Zloty'],
  ['PYG', 'Paraguayan Guarani'],
  ['QAR', 'Qatari Riyal'],
  ['RON', 'Romanian Leu'],
  ['RSD', 'Serbian Dinar'],
  ['RUB', 'Russian Ruble'],
  ['RWF', 'Rwandan Franc'],
  ['SAR', 'Saudi Riyal'],
  ['SBD', 'Solomon Islands Dollar'],
  ['SCR', 'Seychellois Rupee'],
  ['SDG', 'Sudanese Pound'],
  ['SEK', 'Swedish Krona'],
  ['SGD', 'Singapore Dollar'],
  ['SHP', 'Saint Helena Pound'],
  ['SLE', 'Sierra Leonean Leone'],
  ['SOS', 'Somali Shilling'],
  ['SRD', 'Surinamese Dollar'],
  ['SSP', 'South Sudanese Pound'],
  ['STN', 'Sao Tome and Principe Dobra'],
  ['SYP', 'Syrian Pound'],
  ['SZL', 'Eswatini Lilangeni'],
  ['THB', 'Thai Baht'],
  ['TJS', 'Tajikistani Somoni'],
  ['TMT', 'Turkmenistani Manat'],
  ['TND', 'Tunisian Dinar'],
  ['TOP', 'Tongan Paanga'],
  ['TRY', 'Turkish Lira'],
  ['TTD', 'Trinidad and Tobago Dollar'],
  ['TWD', 'New Taiwan Dollar'],
  ['TZS', 'Tanzanian Shilling'],
  ['UAH', 'Ukrainian Hryvnia'],
  ['UGX', 'Ugandan Shilling'],
  ['USD', 'US Dollar'],
  ['UYU', 'Uruguayan Peso'],
  ['UZS', 'Uzbekistani Som'],
  ['VES', 'Venezuelan Bolivar'],
  ['VND', 'Vietnamese Dong'],
  ['VUV', 'Vanuatu Vatu'],
  ['WST', 'Samoan Tala'],
  ['XAF', 'Central African CFA Franc'],
  ['XCD', 'East Caribbean Dollar'],
  ['XCG', 'Caribbean Guilder'],
  ['XOF', 'West African CFA Franc'],
  ['XPF', 'CFP Franc'],
  ['YER', 'Yemeni Rial'],
  ['ZAR', 'South African Rand'],
  ['ZMW', 'Zambian Kwacha'],
  ['ZWG', 'Zimbabwe Gold'],
];

Future<int> _nfDraftItinerary(DocumentReference trip, String destination,
    DateTime start, int days, double budget, String style, String prefs) async {
  final prompt = 'Create a day-by-day itinerary for a group trip to ' +
      destination +
      ' for ' +
      days.toString() +
      ' days, starting ' +
      DateFormat('MMMM d, yyyy').format(start) +
      '. Total group budget: ' +
      _nfCurrency +
      ' ' +
      budget.toStringAsFixed(0) +
      '. Travel pace: ' +
      style +
      '. ' +
      prefs +
      ' On day 1 include the arrival by the chosen mode of travel and check-in at the chosen stay; '
          'on the last day include check-out and the trip home. '
          'Give 3 to 5 activities per day, in time order, matching the trip interests and the stay level. '
          'Return ONLY a JSON array (no other text) of objects with keys: '
          'day (integer starting at 1), time (24h HH:mm), title (short), '
          'notes (one sentence with a tip and a rough cost in ' +
      _nfCurrency +
      ').';
  final reply = await _nfCallClaude(
    'You are an expert, budget-aware travel planner. You reply with valid JSON only.',
    [
      {'role': 'user', 'content': prompt}
    ],
    6000,
  );
  final s = reply.indexOf('[');
  final e = reply.lastIndexOf(']');
  if (s < 0 || e <= s) {
    throw Exception('The AI reply could not be read. Try again.');
  }
  final list = jsonDecode(reply.substring(s, e + 1)) as List;
  final batch = FirebaseFirestore.instance.batch();
  var count = 0;
  for (final item in list) {
    if (item is! Map) continue;
    final day = int.tryParse((item['day'] ?? 1).toString()) ?? 1;
    batch.set(trip.collection('itinerary_items').doc(), {
      'day': day.clamp(1, days),
      'time': (item['time'] ?? '').toString(),
      'title': (item['title'] ?? '').toString(),
      'notes': (item['notes'] ?? '').toString(),
    });
    count++;
  }
  await batch.commit();
  return count;
}

class _NfOpt {
  const _NfOpt(this.label, this.icon, this.note, this.colors);
  final String label;
  final IconData icon;
  final String note;
  final List<Color> colors;
}

const List<_NfOpt> _nfModes = [
  _NfOpt('Plane', Icons.flight_rounded, 'Fastest',
      [Color(0xFF2563EB), Color(0xFF7C3AED)]),
  _NfOpt('Cruise', Icons.directions_boat_filled_rounded, 'Scenic',
      [Color(0xFF0891B2), Color(0xFF0F766E)]),
  _NfOpt('Bus', Icons.directions_bus_filled_rounded, 'Budget',
      [Color(0xFFF59E0B), Color(0xFFE11D48)]),
  _NfOpt('Train', Icons.train_rounded, 'Relaxing',
      [Color(0xFF8B5CF6), Color(0xFFEC4899)]),
  _NfOpt('Car', Icons.directions_car_filled_rounded, 'Flexible',
      [Color(0xFF10B981), Color(0xFF047857)]),
  _NfOpt('Mixed', Icons.alt_route_rounded, 'A bit of all',
      [Color(0xFF12A15A), Color(0xFF0E7490)]),
];

const List<_NfOpt> _nfStays = [
  _NfOpt('Hotel', Icons.hotel_rounded, 'Rooms and breakfast',
      [Color(0xFF2563EB), Color(0xFF0EA5E9)]),
  _NfOpt('Resort', Icons.pool_rounded, 'Pools and all-in',
      [Color(0xFF0891B2), Color(0xFF14B8A6)]),
  _NfOpt('Hostel', Icons.bed_rounded, 'Cheap shared rooms',
      [Color(0xFFF59E0B), Color(0xFFF97316)]),
  _NfOpt('Vacation rental', Icons.cottage_rounded, 'Whole house or condo',
      [Color(0xFF10B981), Color(0xFF65A30D)]),
  _NfOpt('Cruise cabin', Icons.sailing_rounded, 'Sleep on board',
      [Color(0xFF0F766E), Color(0xFF0891B2)]),
  _NfOpt('Friends & family', Icons.people_alt_rounded, 'Stay with people',
      [Color(0xFFEC4899), Color(0xFF8B5CF6)]),
];

const List<_NfOpt> _nfTypes = [
  _NfOpt('Beach', Icons.beach_access_rounded, '', []),
  _NfOpt('City', Icons.location_city_rounded, '', []),
  _NfOpt('Nature', Icons.forest_rounded, '', []),
  _NfOpt('Culture', Icons.museum_rounded, '', []),
  _NfOpt('Food trip', Icons.restaurant_rounded, '', []),
  _NfOpt('Adventure', Icons.hiking_rounded, '', []),
  _NfOpt('Shopping', Icons.shopping_bag_rounded, '', []),
  _NfOpt('Nightlife', Icons.nightlife_rounded, '', []),
  _NfOpt('Family-friendly', Icons.child_friendly_rounded, '', []),
];

class NewTripForm extends StatefulWidget {
  const NewTripForm({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<NewTripForm> createState() => _NewTripFormState();
}

class _NewTripFormState extends State<NewTripForm> {
  final _destCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  DateTime? _start;
  DateTime? _end;
  String _style = 'Balanced';
  String _mode = 'Plane';
  String _stay = 'Hotel';
  String _level = 'Mid-range';
  final Set<String> _types = {'City', 'Food trip'};
  bool _useAi = true;
  bool _saving = false;
  bool _tried = false;
  String _status = '';
  String _currency = 'USD';
  Timer? _debounce;
  List<Map<String, String>> _placeHits = [];
  bool _placeLoading = false;
  bool _placePicked = false;
  bool _placeSearchFailed = false;

  @override
  void dispose() {
    _destCtrl.dispose();
    _debounce?.cancel();
    _budgetCtrl.dispose();
    super.dispose();
  }

  FlutterFlowTheme get _t => FlutterFlowTheme.of(context);

  String _myName() {
    final n = currentUserDisplayName;
    if (n.isNotEmpty) return n;
    final e = currentUserEmail;
    return e.contains('@') ? e.split('@').first : 'Traveler';
  }

  String _newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final initial = isStart
        ? (_start ?? now)
        : (_end ?? (_start ?? now).add(const Duration(days: 3)));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end != null && _end!.isBefore(picked)) _end = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  double get _budget =>
      double.tryParse(_budgetCtrl.text.replaceAll(',', '').trim()) ?? 0;

  String get _prefs =>
      'Mode of travel: ' +
      _mode +
      '. Where they stay: ' +
      _stay +
      ' (' +
      _level +
      '). Trip interests: ' +
      (_types.isEmpty ? 'a bit of everything' : _types.join(', ')) +
      '.';

  Future<void> _create() async {
    setState(() => _tried = true);
    final dest = _destCtrl.text.trim();
    final budget = _budget;
    if (dest.isEmpty) {
      _toast('Enter a destination.');
      return;
    }
    if (_start == null || _end == null) {
      _toast('Pick start and end dates.');
      return;
    }
    if (_end!.isBefore(_start!)) {
      _toast('End date is before start date.');
      return;
    }
    if (budget <= 0) {
      _toast('Enter a group budget greater than 0.');
      return;
    }
    if (!_placePicked && !_placeSearchFailed) {
      _toast('Pick your destination from the search list.');
      return;
    }
    _nfCurrency = _currency;
    final days = _end!.difference(_start!).inDays + 1;
    setState(() {
      _saving = true;
      _status = 'Creating your trip...';
    });
    try {
      final ref = await FirebaseFirestore.instance.collection('trips').add({
        'destination': dest,
        'start_date': _start,
        'end_date': _end,
        'budget': budget,
        'currency': _currency,
        'owner_id': currentUserUid,
        'member_ids': [currentUserUid],
        'member_names': [_myName()],
        'invite_code': _newCode(),
        'num_days': days,
        'travel_mode': _mode,
        'stay_type': _stay,
        'stay_level': _level,
        'trip_types': _types.toList(),
        'pace': _style,
        'created_at': FieldValue.serverTimestamp(),
      });
      if (_useAi) {
        setState(() => _status =
            'AI is drafting your ' + days.toString() + '-day itinerary...');
        try {
          await _nfDraftItinerary(
              ref, dest, _start!, days, budget, _style, _prefs);
        } catch (e) {
          if (mounted) {
            _toast('Trip saved, but the AI draft failed: ' + e.toString());
          }
        }
      }
      if (!mounted) return;
      context.pushReplacementNamed(
        'Tripdetailpage',
        queryParameters: {'tripId': ref.id},
      );
    } catch (e) {
      if (mounted) _toast('Could not create trip: ' + e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _status = '';
        });
      }
    }
  }

  // ---- Destination search (real places via OpenStreetMap Photon, no key) ----
  void _onDestChanged(String q) {
    _placePicked = false;
    _debounce?.cancel();
    if (q.trim().length < 2) {
      setState(() {
        _placeHits = [];
        _placeLoading = false;
      });
      return;
    }
    setState(() {});
    _debounce =
        Timer(const Duration(milliseconds: 350), () => _searchPlaces(q.trim()));
  }

  Future<void> _searchPlaces(String q) async {
    setState(() => _placeLoading = true);
    try {
      final uri = Uri.https(
          'photon.komoot.io', '/api/', {'q': q, 'limit': '10', 'lang': 'en'});
      final res = await http.get(uri);
      if (!mounted || _destCtrl.text.trim() != q) return;
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      final hits = <Map<String, String>>[];
      final seen = <String>{};
      for (final f in ((data['features'] as List?) ?? [])) {
        final p = (f['properties'] as Map?) ?? {};
        final name = (p['name'] ?? '').toString();
        if (name.isEmpty) continue;
        final parts = <String>[];
        for (final k in ['city', 'state', 'country']) {
          final v = (p[k] ?? '').toString();
          if (v.isNotEmpty && v != name && !parts.contains(v)) parts.add(v);
        }
        final label = [name, ...parts].join(', ');
        if (seen.add(label)) {
          hits.add({'name': name, 'detail': parts.join(', '), 'label': label});
        }
        if (hits.length >= 6) break;
      }
      setState(() {
        _placeHits = hits;
        _placeSearchFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _placeHits = [];
          _placeSearchFailed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _placeLoading = false);
    }
  }

  void _pickPlace(Map<String, String> p) {
    final label = p['label'] ?? '';
    setState(() {
      _destCtrl.text = label;
      _destCtrl.selection = TextSelection.collapsed(offset: label.length);
      _placeHits = [];
      _placePicked = true;
    });
    FocusScope.of(context).unfocus();
  }

  Widget _destSearch(String? destErr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _destCtrl,
          onChanged: _onDestChanged,
          style: TextStyle(color: _t.primaryText),
          textCapitalization: TextCapitalization.words,
          decoration: _dec('Search a city or place', Icons.place_rounded,
                  error: destErr)
              .copyWith(
            suffixIcon: _placeLoading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : (_placePicked
                    ? Icon(Icons.check_circle_rounded, color: _t.primary)
                    : null),
          ),
        ),
        if (_placeHits.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: _t.primaryBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _t.alternate),
            ),
            child: Column(
              children: _placeHits.map((p) {
                return InkWell(
                  onTap: () => _pickPlace(p),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(children: [
                      Icon(Icons.place_outlined,
                          size: 18, color: _t.secondaryText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p['name'] ?? '',
                                style: TextStyle(
                                    color: _t.primaryText,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                            if ((p['detail'] ?? '').isNotEmpty)
                              Text(p['detail'] ?? '',
                                  style: TextStyle(
                                      color: _t.secondaryText, fontSize: 11)),
                          ],
                        ),
                      ),
                    ]),
                  ),
                );
              }).toList(),
            ),
          ),
        if (_placeSearchFailed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'Place search is unavailable right now. You can type the destination.',
                style: TextStyle(color: _t.secondaryText, fontSize: 11)),
          ),
      ],
    );
  }

  // ---- Currency picker (all currencies, tap to open a searchable list) ----
  Widget _currencyPicker() {
    String label = _currency;
    for (final c in _nfCurrencies) {
      if (c[0] == _currency) {
        label = c[0] + ' - ' + c[1];
        break;
      }
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _openCurrencySheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: _t.primaryBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _t.alternate),
        ),
        child: Row(children: [
          Icon(Icons.currency_exchange_rounded, color: _t.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _t.primaryText)),
          ),
          Icon(Icons.arrow_drop_down_rounded, color: _t.secondaryText),
        ]),
      ),
    );
  }

  Future<void> _openCurrencySheet() async {
    FocusScope.of(context).unfocus();
    String q = '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _t.secondaryBackground,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final query = q.trim().toLowerCase();
        final items = _nfCurrencies
            .where((c) =>
                query.isEmpty ||
                c[0].toString().toLowerCase().contains(query) ||
                c[1].toString().toLowerCase().contains(query))
            .toList();
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Padding(
            padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(children: [
              Text('Choose currency',
                  style: TextStyle(
                      color: _t.primaryText,
                      fontWeight: FontWeight.w700,
                      fontSize: 16)),
              const SizedBox(height: 12),
              TextField(
                style: TextStyle(color: _t.primaryText),
                decoration:
                    _dec('Search, e.g. peso or PHP', Icons.search_rounded),
                onChanged: (v) => setSheet(() => q = v),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text('No currency found',
                            style: TextStyle(color: _t.secondaryText)))
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final c = items[i];
                          final sel = c[0] == _currency;
                          return ListTile(
                            dense: true,
                            title: Text(c[0] + ' - ' + c[1],
                                style: TextStyle(
                                    color: _t.primaryText,
                                    fontWeight: sel
                                        ? FontWeight.w700
                                        : FontWeight.w400)),
                            trailing: sel
                                ? Icon(Icons.check_rounded, color: _t.primary)
                                : null,
                            onTap: () => Navigator.pop(ctx, c[0]),
                          );
                        },
                      ),
              ),
            ]),
          ),
        );
      }),
    );
    if (picked != null && mounted) setState(() => _currency = picked);
  }

  InputDecoration _dec(String hint, IconData icon, {String? error}) {
    return InputDecoration(
      hintText: hint,
      errorText: error,
      hintStyle: TextStyle(color: _t.secondaryText),
      prefixIcon: Icon(icon, color: _t.primary, size: 20),
      filled: true,
      fillColor: _t.primaryBackground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _t.alternate),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _t.alternate),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _t.primary, width: 1.6),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 14),
      child: Text(text,
          style: TextStyle(
              color: _t.primaryText,
              fontWeight: FontWeight.w600,
              fontSize: 13)),
    );
  }

  Widget _section(int step, String title, String subtitle, Widget child) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: _t.secondaryBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _t.alternate.withOpacity(0.6)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF12A15A), Color(0xFF0E7490)]),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(step.toString(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: _t.primaryText,
                          fontWeight: FontWeight.w700,
                          fontSize: 15)),
                  Text(subtitle,
                      style: TextStyle(color: _t.secondaryText, fontSize: 11)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _dateBox(String label, DateTime? value, bool isStart) {
    final missing = _tried && value == null;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _pickDate(isStart),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _t.primaryBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: missing ? _t.error : _t.alternate),
          ),
          child: Row(children: [
            Icon(
                isStart
                    ? Icons.flight_takeoff_rounded
                    : Icons.flight_land_rounded,
                size: 18,
                color: _t.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(color: _t.secondaryText, fontSize: 11)),
                  Text(
                      value == null
                          ? 'Pick a date'
                          : DateFormat('MMM d, yyyy').format(value),
                      style: TextStyle(
                          color: missing ? _t.error : _t.primaryText,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _optionGrid(
      List<_NfOpt> opts, String selected, ValueChanged<String> onPick) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 20) / 3;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: opts.map((o) {
          final on = o.label == selected;
          return GestureDetector(
            onTap: () => setState(() => onPick(o.label)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: w,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              decoration: BoxDecoration(
                gradient: on
                    ? LinearGradient(
                        colors: o.colors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight)
                    : null,
                color: on ? null : _t.primaryBackground,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: on ? Colors.transparent : _t.alternate),
                boxShadow: on
                    ? [
                        BoxShadow(
                            color: o.colors.first.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 5))
                      ]
                    : null,
              ),
              child: Column(children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 220),
                  scale: on ? 1.15 : 1.0,
                  child: Icon(o.icon,
                      size: 26, color: on ? Colors.white : o.colors.first),
                ),
                const SizedBox(height: 6),
                Text(o.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: on ? Colors.white : _t.primaryText,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
                const SizedBox(height: 2),
                Text(o.note,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                        color: on
                            ? Colors.white.withOpacity(0.85)
                            : _t.secondaryText,
                        fontSize: 10)),
              ]),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _segmented(
      List<String> items, String selected, ValueChanged<String> onPick,
      {List<String>? hints}) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _t.primaryBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _t.alternate),
      ),
      child: Row(
        children: List.generate(items.length, (i) {
          final on = items[i] == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => onPick(items[i])),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: on ? _t.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(children: [
                  Text(items[i],
                      style: TextStyle(
                          color: on ? Colors.white : _t.primaryText,
                          fontWeight: FontWeight.w600,
                          fontSize: 12)),
                  if (hints != null)
                    Text(hints[i],
                        style: TextStyle(
                            color: on
                                ? Colors.white.withOpacity(0.85)
                                : _t.secondaryText,
                            fontSize: 10)),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _summary() {
    final mode = _nfModes.firstWhere((m) => m.label == _mode);
    final stay = _nfStays.firstWhere((s) => s.label == _stay);
    final dest = _destCtrl.text.trim();
    final days = (_start != null && _end != null && !_end!.isBefore(_start!))
        ? _end!.difference(_start!).inDays + 1
        : 0;
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.95), fontSize: 12)),
            ),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: mode.colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(children: [
        Positioned(
          right: -6,
          bottom: -10,
          child:
              Icon(mode.icon, size: 90, color: Colors.white.withOpacity(0.15)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('YOUR TRIP PLAN',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 11,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(dest.isEmpty ? 'Where to?' : dest,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
            line(Icons.event_rounded,
                days == 0 ? 'Pick your dates' : days.toString() + ' days'),
            line(mode.icon, 'Travel by ' + _mode.toLowerCase()),
            line(stay.icon, _stay + ', ' + _level.toLowerCase()),
            line(Icons.interests_rounded,
                _types.isEmpty ? 'Any kind of trip' : _types.join(', ')),
            line(Icons.speed_rounded, _style + ' pace'),
          ],
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final budgetErr = _tried && _budget <= 0 ? 'Enter a budget above 0' : null;
    final destErr = _tried && _destCtrl.text.trim().isEmpty
        ? 'Destination is required'
        : null;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TravelHero(height: 150),
            const SizedBox(height: 16),
            _section(
              1,
              'Where and when',
              'Destination, dates and group budget',
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Destination'),
                  _destSearch(destErr),
                  _label('Dates'),
                  Row(children: [
                    _dateBox('Start date', _start, true),
                    const SizedBox(width: 10),
                    _dateBox('End date', _end, false),
                  ]),
                  _label('Currency'),
                  _currencyPicker(),
                  _label('Group budget (' + _currency + ')'),
                  TextField(
                    controller: _budgetCtrl,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(color: _t.primaryText),
                    decoration: _dec(
                        'e.g. 1500', Icons.account_balance_wallet_rounded,
                        error: budgetErr),
                  ),
                ],
              ),
            ),
            _section(
              2,
              'How will you travel?',
              'Pick the main mode of travel',
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _optionGrid(_nfModes, _mode, (v) => _mode = v),
              ),
            ),
            _section(
              3,
              'Where will you stay?',
              'Hotel type and comfort level',
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  _optionGrid(_nfStays, _stay, (v) => _stay = v),
                  _label('Comfort level'),
                  _segmented(['Budget', 'Mid-range', 'Luxury'], _level,
                      (v) => _level = v,
                      hints: ['Save more', 'Comfy', 'Treat yourself']),
                ],
              ),
            ),
            _section(
              4,
              'What kind of trip?',
              'Choose as many as you like',
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _nfTypes.map((o) {
                      final on = _types.contains(o.label);
                      return FilterChip(
                        avatar: Icon(o.icon,
                            size: 16, color: on ? Colors.white : _t.primary),
                        label: Text(o.label),
                        selected: on,
                        showCheckmark: false,
                        onSelected: (v) => setState(() {
                          if (v) {
                            _types.add(o.label);
                          } else {
                            _types.remove(o.label);
                          }
                        }),
                        selectedColor: _t.primary,
                        backgroundColor: _t.primaryBackground,
                        side: BorderSide(color: on ? _t.primary : _t.alternate),
                        labelStyle: TextStyle(
                            color: on ? Colors.white : _t.primaryText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                        shape: const StadiumBorder(),
                      );
                    }).toList(),
                  ),
                  _label('Pace'),
                  _segmented(['Relaxed', 'Balanced', 'Packed'], _style,
                      (v) => _style = v,
                      hints: ['2-3 a day', '3-4 a day', '5+ a day']),
                ],
              ),
            ),
            _summary(),
            Material(
              color: _t.primary.withOpacity(0.10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: _t.primary.withOpacity(0.35)),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _useAi,
                  activeColor: _t.primary,
                  onChanged: (v) => setState(() => _useAi = v),
                  secondary:
                      Icon(Icons.auto_awesome_rounded, color: _t.primary),
                  title: Text('Draft itinerary with AI',
                      style: TextStyle(
                          color: _t.primaryText, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      'Uses your travel mode, stay and interests. You can edit everything later.',
                      style: TextStyle(color: _t.secondaryText, fontSize: 12)),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF12A15A), Color(0xFF0E7490)]),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF12A15A).withOpacity(0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: ElevatedButton(
                onPressed: _saving ? null : _create,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  shape: const StadiumBorder(),
                ),
                child: _saving
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white)),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(_status,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white)),
                        ),
                      ])
                    : const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.rocket_launch_rounded,
                            color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text('Create trip planner',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16)),
                      ]),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

