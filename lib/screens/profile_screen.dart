import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/member_provider.dart';
import '../services/member_identity_service.dart';
import '../theme.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final member = context.watch<MemberProvider>();
    final identity = member.identity;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Your profile', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Your name and member ID are stored on this device.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              if (member.status == MemberStatus.loading)
                const Center(child: CircularProgressIndicator())
              else if (member.status == MemberStatus.error && identity == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text('Could not load your profile.'),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: member.load,
                          child: const Text('Retry profile'),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.person_outline,
                      color: brandGreen,
                    ),
                    title: Text(identity?.displayName ?? 'No display name yet'),
                    subtitle: Text('Member ID: ${identity?.memberId ?? ''}'),
                  ),
                ),
                const SizedBox(height: 20),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      hintText: 'Name shown in the queue',
                      helperText: '1–40 characters after trimming',
                    ),
                    validator: _validateName,
                    onFieldSubmitted: (_) => _save(),
                  ),
                ),
                if (_feedback != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _feedback!,
                    style: TextStyle(
                      color: _failed ? theme.colorScheme.error : brandGreen,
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
