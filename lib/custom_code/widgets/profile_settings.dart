// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'package:go_router/go_router.dart';
import '/auth/firebase_auth/auth_util.dart';

/// Profile & settings page: name, trip stats, appearance and log out.
class ProfileSettings extends StatefulWidget {
  const ProfileSettings({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<ProfileSettings> createState() => _ProfileSettingsState();
}

class _ProfileSettingsState extends State<ProfileSettings> {
  String? _nameOverride;

  FlutterFlowTheme get _t => FlutterFlowTheme.of(context);

  String _myName() {
    if (_nameOverride != null && _nameOverride!.isNotEmpty) {
      return _nameOverride!;
    }
    final n = currentUserDisplayName;
    if (n.isNotEmpty) return n;
    final e = currentUserEmail;
    return e.contains('@') ? e.split('@').first : 'Traveler';
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.goNamed('TripspageHomeListingPage');
    }
  }

  Future<void> _editName() async {
    final ctrl = TextEditingController(text: _myName());
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _t.secondaryBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Your name', style: _t.titleMedium),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: TextStyle(color: _t.primaryText),
          decoration: const InputDecoration(hintText: 'e.g. Alex Cruz'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: _t.secondaryText))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text('Save', style: TextStyle(color: _t.primary))),
        ],
      ),
    );
    if (name == null) return;
    if (name.isEmpty) {
      _toast('Name cannot be empty.');
      return;
    }
    try {
      await currentUserReference?.update({'display_name': name});
      setState(() => _nameOverride = name);
      _toast('Name updated');
    } catch (e) {
      _toast('Could not update name: ' + e.toString());
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _t.secondaryBackground,
        title: Text('Log out?', style: _t.titleMedium),
        content: Text('You can sign back in any time.',
            style: TextStyle(color: _t.secondaryText)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: TextStyle(color: _t.secondaryText))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Log out', style: TextStyle(color: _t.error))),
        ],
      ),
    );
    if (ok != true) return;
    await authManager.signOut();
    if (!mounted) return;
    context.goNamed('LoginAndSignPage');
  }

  Widget _stat(String value, String label, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: _t.secondaryBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _t.alternate),
        ),
        child: Column(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: TextStyle(
                    color: _t.primaryText,
                    fontWeight: FontWeight.w800,
                    fontSize: 18)),
          ),
          Text(label, style: TextStyle(color: _t.secondaryText, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _themeOption(ThemeMode mode, IconData icon, String label, bool on) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setDarkModeSetting(context, mode);
          setState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: on ? _t.primary : _t.primaryBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? _t.primary : _t.alternate),
          ),
          child: Column(children: [
            Icon(icon, color: on ? Colors.white : _t.primaryText, size: 22),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: on ? Colors.white : _t.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  Widget _tile(IconData icon, Color color, String title, String sub,
      VoidCallback onTap) {
    return Material(
      color: _t.secondaryBackground,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: _t.primaryText, fontWeight: FontWeight.w700)),
                  Text(sub,
                      style: TextStyle(color: _t.secondaryText, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: _t.secondaryText),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _myName();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('trips')
            .where('member_ids', arrayContains: currentUserUid)
            .snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          final now = DateTime.now();
          var upcoming = 0;
          var totalBudget = 0.0;
          for (final d in docs) {
            final x = d.data();
            final s = x['start_date'];
            if (s is Timestamp && s.toDate().isAfter(now)) upcoming++;
            final b = x['budget'];
            if (b is num) totalBudget += b.toDouble();
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Row(children: [
                IconButton(
                  onPressed: _back,
                  icon: Icon(Icons.arrow_back_rounded, color: _t.primaryText),
                ),
                Text('Profile',
                    style: TextStyle(
                        color: _t.primaryText,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF12A15A),
                      Color(0xFF0E7490),
                      Color(0xFF3730A3)
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(children: [
                  Positioned(
                    right: -10,
                    top: -10,
                    child: Icon(Icons.public_rounded,
                        size: 110, color: Colors.white.withOpacity(0.12)),
                  ),
                  Row(children: [
                    Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.22),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(currentUserEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.85),
                                  fontSize: 12)),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _editName,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.22),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.edit_rounded,
                                        size: 13, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text('Edit name',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600)),
                                  ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              Row(children: [
                _stat(docs.length.toString(), 'Trips', Icons.luggage_rounded,
                    _t.primary),
                const SizedBox(width: 10),
                _stat(upcoming.toString(), 'Upcoming',
                    Icons.flight_takeoff_rounded, const Color(0xFF2563EB)),
                const SizedBox(width: 10),
                _stat(
                    (docs
                                    .map((d) => (d.data()['currency'] ?? 'USD')
                                        .toString())
                                    .toSet()
                                    .length ==
                                1
                            ? (docs.first.data()['currency'] ?? 'USD')
                                    .toString() +
                                ' '
                            : '') +
                        totalBudget.toStringAsFixed(0),
                    'Budgets',
                    Icons.account_balance_wallet_rounded,
                    _t.tertiary),
              ]),
              const SizedBox(height: 20),
              Text('Appearance',
                  style: TextStyle(
                      color: _t.primaryText,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              const SizedBox(height: 10),
              Row(children: [
                _themeOption(ThemeMode.light, Icons.light_mode_rounded, 'Light',
                    !isDark),
                const SizedBox(width: 10),
                _themeOption(
                    ThemeMode.dark, Icons.dark_mode_rounded, 'Dark', isDark),
                const SizedBox(width: 10),
                _themeOption(ThemeMode.system, Icons.settings_suggest_rounded,
                    'Device', false),
              ]),
              const SizedBox(height: 20),
              Text('Shortcuts',
                  style: TextStyle(
                      color: _t.primaryText,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              const SizedBox(height: 10),
              _tile(
                  Icons.auto_awesome_rounded,
                  const Color(0xFF7C3AED),
                  'Ask Trip AI',
                  'Ideas, hotels, packing and budgets',
                  () => context.pushNamed('AiAssistantPage')),
              const SizedBox(height: 10),
              _tile(
                  Icons.add_location_alt_rounded,
                  _t.primary,
                  'Plan a new trip',
                  'Pick travel mode, stay and dates',
                  () => context.pushNamed('Newtrippage')),
              const SizedBox(height: 10),
              _tile(
                  Icons.info_outline_rounded,
                  const Color(0xFF0891B2),
                  'About Trip Planner',
                  'Version 1.0 - Final project #11',
                  () => showAboutDialog(
                        context: context,
                        applicationName: 'Trip Planner',
                        applicationVersion: '1.0',
                        children: const [
                          Text(
                              'Plan trips with friends: itineraries, packing lists, shared expenses, group chat and AI help.'),
                        ],
                      )),
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: Icon(Icons.logout_rounded, color: _t.error),
                  label: Text('Log out',
                      style: TextStyle(
                          color: _t.error, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _t.error.withOpacity(0.6)),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
