import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/member_provider.dart';
import '../services/member_identity_service.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  String? _lastLoadedName;
  bool _saving = false;
  String? _feedback;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final member = context.watch<MemberProvider>();
    if (member.status == MemberStatus.ready) {
      final savedName = member.identity?.displayName ?? '';
      if (!_initialized || _name.text == _lastLoadedName) {
        _name.text = savedName;
      }
      _lastLoadedName = savedName;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    try {
      MemberIdentityService.validateDisplayName(value ?? '');
      return null;
    } on FormatException {
      return 'Enter a name with 1–40 characters after trimming.';
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final member = context.read<MemberProvider>();
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      await member.saveDisplayName(_name.text);
      if (!mounted) return;
      if (member.status != MemberStatus.ready || member.identity == null) {
        setState(() {
          _failed = true;
          _feedback = 'Could not load the saved name. Try again.';
        });
        return;
      }
      _name.text = member.identity!.displayName ?? '';
      setState(() {
        _failed = false;
        _feedback = 'Display name saved.';
      });
    } on FormatException {
      if (mounted) _formKey.currentState?.validate();
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
          _feedback = 'Could not save your name. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _initials(String? name) {
    final parts = (name ?? '').trim().split(RegExp(r'\s+'));
    final letters = parts.where((p) => p.isNotEmpty).take(2).map((p) => p[0]);
    return letters.join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Plates.of(context);
    final member = context.watch<MemberProvider>();
    final identity = member.identity;
    final initials = _initials(identity?.displayName);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Text('Your profile', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Your name and member ID are stored on this device.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              if (member.status == MemberStatus.loading)
                const Skeleton(child: Bone(height: 88, radius: 20))
              else if (member.status == MemberStatus.error && identity == null)
                Card(
                  child: FeedbackView(
                    glyph: DorakGlyph.alert,
                    tone: p.redInk,
                    title: 'Could not load your profile.',
                    message:
                        'Your member ID could not be read from this '
                        'device.',
                    action: FilledButton.icon(
                      onPressed: member.load,
                      icon: const Glyph(DorakGlyph.refresh, size: 20),
                      label: const Text('Retry profile'),
                    ),
                  ),
                )
              else ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.blue,
                            shape: BoxShape.circle,
                          ),
                          child: initials.isEmpty
                              ? Glyph(DorakGlyph.person, color: p.onBlue)
                              : Text(
                                  initials,
                                  style: archivo(
                                    22,
                                    FontWeight.w800,
                                  ).copyWith(color: p.onBlue),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                identity?.displayName ?? 'No display name yet',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Member ID: ${identity?.memberId ?? ''}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Name in queues', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Shown to others when you are on a machine or waiting.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      hintText: 'e.g. Mina A.',
                      helperText: '1–40 characters',
                    ),
                    validator: _validateName,
                    onFieldSubmitted: (_) => _save(),
                  ),
                ),
                if (_feedback != null) ...[
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        Glyph(
                          _failed ? DorakGlyph.alert : DorakGlyph.check,
                          size: 18,
                          color: _failed ? p.redInk : p.greenInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _feedback!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: _failed ? p.redInk : p.greenInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving…' : 'Save display name'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
