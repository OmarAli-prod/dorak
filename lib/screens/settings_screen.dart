import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/machine_list_provider.dart';
import '../providers/read_status.dart';
import '../services/activity_log.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
      child: Text(title, style: t.textTheme.titleMedium),
    );

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Text('Settings', style: t.textTheme.headlineMedium),
                section('Appearance'),
                const _LookPicker(),
                section('Alerts'),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Glyph(DorakGlyph.bell),
                        title: const Text('Turn alerts'),
                        subtitle: const Text('When a machine is yours'),
                        value: settings.turnAlerts,
                        onChanged: settings.setTurnAlerts,
                      ),
                      Divider(
                        height: 1,
                        indent: 72,
                        color: Plates.of(context).hairline,
                      ),
                      SwitchListTile(
                        secondary: const Glyph(DorakGlyph.plate),
                        title: const Text('Queue updates'),
                        subtitle: const Text('When you move up a line'),
                        value: settings.queueUpdates,
                        onChanged: settings.setQueueUpdates,
                      ),
                      Divider(
                        height: 1,
                        indent: 72,
                        color: Plates.of(context).hairline,
                      ),
                      SwitchListTile(
                        secondary: const Glyph(DorakGlyph.clock),
                        title: const Text('Line in notifications'),
                        subtitle: const Text(
                          'Your place and wait, pinned while you wait',
                        ),
                        value: settings.lineNotification,
                        onChanged: settings.setLineNotification,
                      ),
                      Divider(
                        height: 1,
                        indent: 72,
                        color: Plates.of(context).hairline,
                      ),
                      SwitchListTile(
                        secondary: const Glyph(DorakGlyph.check),
                        title: const Text('Vibrate'),
                        subtitle: const Text('On scans and queue actions'),
                        value: settings.vibrate,
                        onChanged: settings.setVibrate,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'Alerts show while Dorak is open.',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                section('Favourite machines'),
                const _Favourites(),
                section('Your data'),
                const _ClearHistory(),
                section('About'),
                Card(
                  child: Column(
                    children: [
                      const ListTile(
                        leading: Glyph(DorakGlyph.info),
                        title: Text('Dorak (دورك)'),
                        subtitle: Text('Live queues for gym machines.'),
                      ),
                      Divider(
                        height: 1,
                        indent: 72,
                        color: Plates.of(context).hairline,
                      ),
                      ListTile(
                        leading: const Glyph(DorakGlyph.contrast),
                        title: const Text('Open-source licenses'),
                        subtitle: const Text('Fonts and packages Dorak uses'),
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: 'Dorak',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wipes the on-device turn history behind the profile's week chart.
class _ClearHistory extends StatelessWidget {
  const _ClearHistory();

  Future<void> _confirm(BuildContext context) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear activity history?'),
        content: const Text(
          'Your finished turns and the last 7 days chart are removed from '
          'this phone. Lines you are in now stay as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Plates.of(context).red,
              foregroundColor: Plates.of(context).onRed,
              minimumSize: const Size(0, 48),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    activity.clear();
    showNotice(context, 'Activity history cleared.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: activity,
    builder: (context, _) {
      final count = activity.turns.length;
      return Card(
        child: ListTile(
          leading: const Glyph(DorakGlyph.clock),
          title: const Text('Clear activity history'),
          subtitle: Text(
            count == 0
                ? 'Nothing stored yet'
                : '$count finished ${count == 1 ? 'turn' : 'turns'} on this phone',
          ),
          enabled: count > 0,
          onTap: () => _confirm(context),
        ),
      );
    },
  );
}

/// Favourites from the live machine list, not a hard-coded catalog.
class _Favourites extends StatelessWidget {
  const _Favourites();

  // Const children of the screen's settings listener are never rebuilt by
  // it, so each widget that shows a setting listens for itself.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: _build);

  Widget _build(BuildContext context, Widget? _) {
    final list = context.watch<MachineListProvider>();
    return switch (list.status) {
      ReadStatus.loading => const Skeleton(
        child: Bone(height: 180, radius: 20),
      ),
      ReadStatus.error => Card(
        child: ListTile(
          leading: Glyph(DorakGlyph.alert, color: Plates.of(context).redInk),
          title: const Text('Could not load machines.'),
          trailing: TextButton(
            onPressed: list.retry,
            child: const Text('Retry'),
          ),
        ),
      ),
      ReadStatus.empty => const Card(
        child: ListTile(
          leading: Glyph(DorakGlyph.plate),
          title: Text('No machines at this gym yet.'),
        ),
      ),
      ReadStatus.ready => Card(
        child: Column(
          children: [
            for (final m in list.machines)
              CheckboxListTile(
                secondary: Glyph(equipmentGlyph(m)),
                title: Text(m.name),
                subtitle: Text('${m.muscleGroup}, ${m.id}'),
                value: settings.favourites.contains(m.id),
                onChanged: (_) => settings.toggleFavourite(m.id),
              ),
          ],
        ),
      ),
    };
  }
}

enum _Look { system, light, dark, amoled }

/// Theme choice as four tiles that preview their own ground and plates.
class _LookPicker extends StatelessWidget {
  const _LookPicker();

  /// Ground and card colours read from the real themes, so the previews
  /// can never drift from what the app paints.
  static final _swatch = {
    for (final (look, theme) in [
      (_Look.light, buildTheme(Brightness.light)),
      (_Look.dark, buildTheme(Brightness.dark)),
      (_Look.amoled, buildTheme(Brightness.dark, amoled: true)),
    ])
      look: (
        ground: theme.scaffoldBackgroundColor,
        card: theme.cardTheme.color!,
      ),
  };

  _Look get _current => switch (settings.themeMode) {
    ThemeMode.system => _Look.system,
    ThemeMode.light => _Look.light,
    ThemeMode.dark => settings.amoled ? _Look.amoled : _Look.dark,
  };

  void _pick(_Look look) => switch (look) {
    _Look.system => settings.setThemeMode(ThemeMode.system),
    _Look.light => settings.setThemeMode(ThemeMode.light),
    _Look.dark => settings.setThemeMode(ThemeMode.dark),
    _Look.amoled => settings.setThemeMode(ThemeMode.dark, amoled: true),
  };

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: _build);

  Widget _build(BuildContext context, Widget? _) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    Widget preview(_Look look) {
      Widget half(Color ground, Color card) => Expanded(
        child: ColoredBox(
          color: ground,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (c, h) in [
                      (p.yellow, 18.0),
                      (p.red, 14.0),
                      (p.blue, 14.0),
                    ]) ...[
                      Container(
                        width: 5,
                        height: h,
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 2.5),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      if (look == _Look.system) {
        final l = _swatch[_Look.light]!, d = _swatch[_Look.dark]!;
        return Row(children: [half(l.ground, l.card), half(d.ground, d.card)]);
      }
      final sw = _swatch[look]!;
      return Row(children: [half(sw.ground, sw.card)]);
    }

    final current = _current;
    return Row(
      children: [
        for (final (look, label) in const [
          (_Look.system, 'System'),
          (_Look.light, 'Light'),
          (_Look.dark, 'Dark'),
          (_Look.amoled, 'AMOLED'),
        ]) ...[
          Expanded(
            child: Semantics(
              button: true,
              selected: current == look,
              label: '$label theme',
              excludeSemantics: true,
              child: Pressable(
                onTap: () => _pick(look),
                child: GestureDetector(
                  onTap: () => _pick(look),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: motion(context, 180),
                        curve: easeOut,
                        height: 64,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: current == look
                                ? t.colorScheme.onSurface
                                : p.hairline,
                            width: current == look ? 2.5 : 1,
                          ),
                        ),
                        child: preview(look),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: t.textTheme.labelMedium?.copyWith(
                          fontWeight: current == look
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: current == look
                              ? t.colorScheme.onSurface
                              : t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (look != _Look.amoled) const SizedBox(width: 10),
        ],
      ],
    );
  }
}
