// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math' as math;
import '/auth/firebase_auth/auth_util.dart';
import 'package:go_router/go_router.dart';

List<Color> _tlModeColors(String m) {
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

IconData _tlModeIcon(String m) {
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

class TripList extends StatefulWidget {
  const TripList({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<TripList> createState() => _TripListState();
}

class _TripListState extends State<TripList> {
  String _myName() {
    final n = currentUserDisplayName;
    if (n.isNotEmpty) return n;
    final e = currentUserEmail;
    return e.contains('@') ? e.split('@').first : 'Traveler';
  }

  DateTime? _date(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return null;
  }

  Future<void> _joinTrip() async {
    final theme = FlutterFlowTheme.of(context);
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.secondaryBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Icon(Icons.group_add_rounded, color: theme.primary),
          const SizedBox(width: 8),
          Text('Join a trip', style: theme.titleMedium),
        ]),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          style: theme.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Invite code, e.g. K7Q2XP',
            hintStyle: TextStyle(color: theme.secondaryText),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: theme.secondaryText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().toUpperCase()),
            child: Text('Join', style: TextStyle(color: theme.primary)),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('trips')
          .where('invite_code', isEqualTo: code)
          .limit(1)
          .get();
      if (!mounted) return;
      if (snap.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No trip found with that code.')),
        );
        return;
      }
      final doc = snap.docs.first;
      final data = doc.data();
      final ids = List<String>.from(data['member_ids'] ?? []);
      if (!ids.contains(currentUserUid)) {
        await doc.reference.update({
          'member_ids': FieldValue.arrayUnion([currentUserUid]),
          'member_names': FieldValue.arrayUnion([_myName()]),
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('You joined ' +
                (data['destination'] ?? 'the trip').toString())),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not join: ' + e.toString())),
      );
    }
  }

  Widget _actionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    List<Color>? gradient,
  }) {
    final theme = FlutterFlowTheme.of(context);
    final filled = gradient != null;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: filled
                  ? LinearGradient(
                      colors: gradient!,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight)
                  : null,
              color: filled ? null : theme.secondaryBackground,
              borderRadius: BorderRadius.circular(18),
              border: filled ? null : Border.all(color: theme.alternate),
              boxShadow: filled
                  ? [
                      BoxShadow(
                          color: gradient!.first.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6))
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: filled
                        ? Colors.white.withOpacity(0.22)
                        : theme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon,
                      size: 20, color: filled ? Colors.white : theme.primary),
                ),
                const SizedBox(height: 10),
                Text(title,
                    style: TextStyle(
                        color: filled ? Colors.white : theme.primaryText,
                        fontWeight: FontWeight.w700,
                        fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 2,
                    style: TextStyle(
                        color: filled
                            ? Colors.white.withOpacity(0.85)
                            : theme.secondaryText,
                        fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeChip(String label) {
    final theme = FlutterFlowTheme.of(context);
    final colors = _tlModeColors(label);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.pushNamed('Newtrippage'),
        child: Container(
          width: 78,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: theme.secondaryBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.alternate),
          ),
          child: Column(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
                shape: BoxShape.circle,
              ),
              child: Icon(_tlModeIcon(label), size: 20, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    color: theme.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  String _countdown(DateTime? start, DateTime? end) {
    if (start == null) return 'Planning';
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final s = DateTime(start.year, start.month, start.day);
    final e = end == null ? s : DateTime(end.year, end.month, end.day);
    if (d0.isBefore(s)) {
      final n = s.difference(d0).inDays;
      return n == 1 ? 'Tomorrow' : 'In ' + n.toString() + ' days';
    }
    if (!d0.isAfter(e)) return 'Happening now';
    return 'Completed';
  }

  Widget _avatars(List<String> names) {
    final shown = names.take(3).toList();
    const colors = [
      Color(0xFF2563EB),
      Color(0xFFE11D48),
      Color(0xFFF59E0B),
    ];
    return SizedBox(
      width: (26 +
              (shown.length < 1 ? 0 : shown.length - 1) * 16 +
              (names.length > 3 ? 16 : 0))
          .toDouble(),
      height: 26,
      child: Stack(children: [
        for (var i = 0; i < shown.length; i++)
          Positioned(
            left: i * 16.0,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors[i % colors.length],
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(shown[i].isEmpty ? '?' : shown[i][0].toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        if (names.length > 3)
          Positioned(
            left: shown.length * 16.0,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text('+' + (names.length - 3).toString(),
                  style: const TextStyle(color: Colors.white, fontSize: 10)),
            ),
          ),
      ]),
    );
  }

  Widget _infoPill(IconData icon, String text) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: theme.primaryBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: theme.secondaryText),
        const SizedBox(width: 4),
        Text(text,
            style: TextStyle(
                color: theme.primaryText,
                fontSize: 11,
                fontWeight: FontWeight.w500)),
      ]),
    );
  }

  Widget _tripCard(DocumentSnapshot<Map<String, dynamic>> doc) {
    final theme = FlutterFlowTheme.of(context);
    final d = doc.data() ?? {};
    final start = _date(d['start_date']);
    final end = _date(d['end_date']);
    final fmt = DateFormat('MMM d');
    final dates = (start != null && end != null)
        ? fmt.format(start) + ' - ' + fmt.format(end)
        : 'Dates not set';
    final budget = ((d['budget'] ?? 0) as num).toDouble();
    final members = List<String>.from(d['member_names'] ?? []);
    final mode = (d['travel_mode'] ?? '').toString();
    final stay = (d['stay_type'] ?? '').toString();
    final colors = _tlModeColors(mode);
    final status = _countdown(start, end);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: theme.secondaryBackground,
        borderRadius: BorderRadius.circular(20),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.pushNamed(
            'Tripdetailpage',
            queryParameters: {'tripId': doc.id},
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 92,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Stack(children: [
                  Positioned(
                    right: -8,
                    bottom: -18,
                    child: Icon(_tlModeIcon(mode),
                        size: 100, color: Colors.white.withOpacity(0.16)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(status,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700)),
                        ),
                        const Spacer(),
                        Text((d['destination'] ?? 'Untitled trip').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _infoPill(Icons.calendar_today_rounded, dates),
                          _infoPill(
                              Icons.account_balance_wallet_rounded,
                              (d['currency'] ?? 'USD').toString() +
                                  ' ' +
                                  budget.toStringAsFixed(0)),
                          if (mode.isNotEmpty)
                            _infoPill(_tlModeIcon(mode), mode),
                          if (stay.isNotEmpty)
                            _infoPill(Icons.hotel_rounded, stay),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _avatars(members),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseAuth.instance.authStateChanges().asyncExpand((u) =>
            u == null
                ? Stream<QuerySnapshot<Map<String, dynamic>>>.empty()
                : FirebaseFirestore.instance
                    .collection('trips')
                    .where('member_ids', arrayContains: u.uid)
                    .snapshots()),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                    'Could not load your trips: ' + snap.error.toString(),
                    style: const TextStyle(color: Colors.redAccent)),
              ),
            );
          }
          final docs = snap.data?.docs.toList() ?? [];
          docs.sort((a, b) {
            final da = _date(a.data()['start_date']) ?? DateTime(2100);
            final db = _date(b.data()['start_date']) ?? DateTime(2100);
            return da.compareTo(db);
          });
          final name = _myName();
          final hour = DateTime.now().hour;
          final greet = hour < 12
              ? 'Good morning'
              : hour < 18
                  ? 'Good afternoon'
                  : 'Good evening';
          return Stack(children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                        bottom: 14, top: MediaQuery.paddingOf(context).top + 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(greet + ', ' + name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: theme.secondaryText, fontSize: 13)),
                            const SizedBox(height: 2),
                            Text('Where to next?',
                                style: TextStyle(
                                    color: theme.primaryText,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const ThemeToggle(width: 42, height: 42),
                      const SizedBox(width: 10),
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => context.pushNamed('ProfilePage'),
                        child: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                                colors: [Color(0xFF12A15A), Color(0xFF3730A3)]),
                          ),
                          child: Text(
                              name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17)),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SliverToBoxAdapter(child: TravelHero(height: 172)),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                SliverToBoxAdapter(
                  child: Row(children: [
                    _actionTile(
                      title: 'New trip',
                      subtitle: 'Pick travel, stay and let AI plan it',
                      icon: Icons.add_location_alt_rounded,
                      gradient: const [Color(0xFF12A15A), Color(0xFF0E7490)],
                      onTap: () => context.pushNamed('Newtrippage'),
                    ),
                    const SizedBox(width: 12),
                    _actionTile(
                      title: 'Join with code',
                      subtitle: 'Got an invite from a friend?',
                      icon: Icons.group_add_rounded,
                      onTap: _joinTrip,
                    ),
                  ]),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverToBoxAdapter(
                  child: Text('Travel your way',
                      style: TextStyle(
                          color: theme.primaryText,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 86,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: ['Plane', 'Cruise', 'Bus', 'Train', 'Car']
                          .map(_modeChip)
                          .toList(),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverToBoxAdapter(
                  child: Row(children: [
                    Text('Your trips',
                        style: TextStyle(
                            color: theme.primaryText,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    if (snap.hasData)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.primary.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(docs.length.toString(),
                            style: TextStyle(
                                color: theme.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12)),
                      ),
                  ]),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
                if (snap.hasError)
                  SliverToBoxAdapter(
                    child: Text(
                        'Could not load trips: ' + snap.error.toString(),
                        style: TextStyle(color: theme.error)),
                  )
                else if (!snap.hasData)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                          child:
                              CircularProgressIndicator(color: theme.primary)),
                    ),
                  )
                else if (docs.isEmpty)
                  SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: theme.secondaryBackground,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: theme.alternate),
                      ),
                      child: Column(children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.flight_rounded,
                                size: 30, color: _tlModeColors('Plane').first),
                            const SizedBox(width: 14),
                            Icon(Icons.luggage_rounded,
                                size: 44, color: theme.primary),
                            const SizedBox(width: 14),
                            Icon(Icons.directions_boat_filled_rounded,
                                size: 30, color: _tlModeColors('Cruise').first),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('No trips yet', style: theme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Tap New trip to plan one, or join a friend\'s trip with their invite code.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.secondaryText),
                        ),
                      ]),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _tripCard(docs[i]),
                      childCount: docs.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 90)),
              ],
            ),
            Positioned(
              right: 0,
              bottom: 4,
              child:
                  _AiBubble(onTap: () => context.pushNamed('AiAssistantPage')),
            ),
          ]);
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
