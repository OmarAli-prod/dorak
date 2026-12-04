import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../theme.dart';
import 'machine_detail_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    openMachine(context, machineById(_code.text)!.id);
    _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Scan a machine', style: t.textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text('Point at the QR sticker on any machine.',
                  style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 20),
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: brandBlack,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      FractionallySizedBox(
                        widthFactor: 0.62,
                        heightFactor: 0.62,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: brandGreen, width: 3),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const Positioned(
                        bottom: 20,
                        child: Text('Align the QR code inside the frame',
                            style: TextStyle(color: brandGray)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text('Or enter the machine code', style: t.textTheme.titleMedium),
              const SizedBox(height: 8),
              Form(
                key: _formKey,
                child: TextFormField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.go,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    hintText: 'e.g. DRK-05',
                    prefixIcon: Icon(Icons.tag),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Enter the code printed under the QR sticker';
                    }
                    if (machineById(v) == null) return 'No machine with code ${v.trim().toUpperCase()}';
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _submit, child: const Text('Open machine')),
            ],
          ),
        ),
      ),
    );
  }
}
