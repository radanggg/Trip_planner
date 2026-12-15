// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

/// Light / Dark / System switcher.
///
/// FlutterFlow remembers the choice on the device (setDarkModeSetting).
class ThemeToggle extends StatefulWidget {
  const ThemeToggle({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<ThemeToggle> createState() => _ThemeToggleState();
}

class _ThemeToggleState extends State<ThemeToggle> {
  void _set(BuildContext sheetContext, ThemeMode mode) {
    Navigator.of(sheetContext).pop();
    setDarkModeSetting(context, mode);
  }

  void _openPicker() {
    final t = FlutterFlowTheme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: t.secondaryBackground,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        Widget option(ThemeMode mode, IconData icon, String title, String sub,
            bool selected) {
          return ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? t.primary : t.alternate,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                  color: selected ? Colors.white : t.primaryText, size: 20),
            ),
            title: Text(title,
                style: TextStyle(
                    color: t.primaryText, fontWeight: FontWeight.w600)),
            subtitle: Text(sub, style: TextStyle(color: t.secondaryText)),
            trailing: selected
                ? Icon(Icons.check_circle_rounded, color: t.primary)
                : null,
            onTap: () => _set(ctx, mode),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: t.alternate,
                        borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text('Appearance',
                      style: TextStyle(
                          color: t.primaryText,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                ),
                option(ThemeMode.light, Icons.light_mode_rounded, 'Light',
                    'Bright background, dark text', !isDark),
                option(ThemeMode.dark, Icons.dark_mode_rounded, 'Dark',
                    'Easier on the eyes at night', isDark),
                option(ThemeMode.system, Icons.settings_suggest_rounded,
                    'Use device setting', 'Follow your phone theme', false),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = FlutterFlowTheme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: widget.width ?? 40,
      height: widget.height ?? 40,
      child: Material(
        color: t.secondaryBackground,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _openPicker,
          child: Tooltip(
            message: 'Light or dark mode',
            child: Center(
              child: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                color: t.primaryText,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
