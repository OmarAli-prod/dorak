import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../settings.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        title.toUpperCase(),
        style: t.textTheme.labelMedium?.copyWith(
          color: t.colorScheme.onSurfaceVariant,
          letterSpacing: 1,
        ),
      ),
    );

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Settings', style: t.textTheme.headlineMedium),
                section('Appearance'),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) => settings.setThemeMode(s.first),
                ),
                section('Notifications'),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Turn alerts'),
                        subtitle: const Text(
                          'When it is your turn on a machine',
                        ),
                        value: settings.turnAlerts,
                        onChanged: settings.setTurnAlerts,
                      ),
                      SwitchListTile(
                        title: const Text('Queue updates'),
                        subtitle: const Text('When you move up in a queue'),
                        value: settings.queueUpdates,
                        onChanged: settings.setQueueUpdates,
                      ),
                      SwitchListTile(
                        title: const Text('Vibrate'),
                        value: settings.vibrate,
                        onChanged: settings.setVibrate,
                      ),
                    ],
                  ),
                ),
                section('Favourite machines'),
                Card(
                  child: Column(
                    children: [
                      for (final m in machines)
                        CheckboxListTile(
                          secondary: Icon(m.icon),
                          title: Text(m.name),
                          subtitle: Text(m.muscleGroup),
                          value: settings.favourites.contains(m.id),
                          activeColor: brandGreen,
                          checkColor: brandBlack,
                          onChanged: (_) => settings.toggleFavourite(m.id),
                        ),
                    ],
                  ),
                ),
                section('About'),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Dorak (دورك)'),
                    subtitle: Text('Version 1.0.0 · gym queue app'),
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
