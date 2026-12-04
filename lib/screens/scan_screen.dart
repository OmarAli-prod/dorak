import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../providers/qr_provider.dart';
import '../theme.dart';
import 'machine_detail_screen.dart';
import 'qr_camera_view.dart';

typedef ScannerBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String> onCode,
  ValueChanged<Object> onError,
);

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.scannerBuilder});

  final ScannerBuilder? scannerBuilder;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _navigating = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _resolve(Future<String?> Function(QrProvider) lookup) async {
    if (_navigating) return;
    setState(() => _navigating = true);
    final machineId = await lookup(context.read<QrProvider>());
    if (!mounted) return;
    if (machineId != null) {
      _code.clear();
      await openMachine(context, machineId);
    }
    if (mounted) setState(() => _navigating = false);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _resolve((qr) => qr.resolveCode(_code.text));
  }

  void _scan(String payload) {
    _resolve((qr) => qr.resolvePayload(payload));
  }

  void _scannerError(Object error) {
    if (!mounted) return;
    context.read<QrProvider>().showScannerError(scannerErrorMessage(error));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final qr = context.watch<QrProvider>();
    final scannerBuilder =
        widget.scannerBuilder ??
        (
          BuildContext context,
          ValueChanged<String> onCode,
          ValueChanged<Object> onError,
        ) => QrCameraView(onCode: onCode, onError: onError);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Scan a machine', style: t.textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Point at the QR sticker on any machine.',
                style: TextStyle(color: t.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!_navigating)
                        Positioned.fill(
                          child: scannerBuilder(context, _scan, _scannerError),
                        )
                      else
                        const Positioned.fill(
                          child: ColoredBox(color: brandBlack),
                        ),
                      IgnorePointer(
                        child: FractionallySizedBox(
                          widthFactor: 0.62,
                          heightFactor: 0.62,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: brandGreen, width: 3),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      const Positioned(
                        bottom: 20,
                        child: Text(
                          'Align the QR code inside the frame',
                          style: TextStyle(color: brandGray),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (qr.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  qr.errorMessage!,
                  style: TextStyle(color: t.colorScheme.error),
                ),
              ],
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
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _navigating || qr.pending ? null : _submit,
                child: const Text('Open machine'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
