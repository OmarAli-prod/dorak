import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';
import '../ui/glyphs.dart';

String scannerErrorMessage(Object error) {
  if (error is MobileScannerException) {
    return switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied =>
        'Camera access denied. Allow camera for Dorak in your phone settings, '
            'or enter the machine code instead.',
      MobileScannerErrorCode.unsupported =>
        'Camera scanning is unavailable on this device. Enter the machine '
            'code instead.',
      _ => 'Camera error. Try again or enter the machine code.',
    };
  }
  return 'Scanner error. Try again or enter the machine code.';
}

/// Camera adapter. It stays mounted for the whole scan session; the parent
/// decides which detections to act on, so a lookup never restarts the camera.
class QrCameraView extends StatefulWidget {
  const QrCameraView({
    super.key,
    required this.onCode,
    required this.onError,
    this.scanWindow,
  });

  final ValueChanged<String> onCode;
  final ValueChanged<Object> onError;

  /// Only codes inside this rect (in this widget's coordinates) are read.
  final Rect? scanWindow;

  @override
  State<QrCameraView> createState() => _QrCameraViewState();
}

class _QrCameraViewState extends State<QrCameraView> {
  // ponytail: normal speed + parent-side gating, so the same sticker can be
  // scanned again after a sheet closes (noDuplicates would swallow it).
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      MobileScanner(
        controller: _controller,
        scanWindow: widget.scanWindow,
        onDetect: (capture) {
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue;
            if (value != null) {
              widget.onCode(value);
              break;
            }
          }
        },
        onDetectError: (error, _) => widget.onError(error),
        placeholderBuilder: (_) => const ColoredBox(
          color: cameraGround,
          child: Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white70,
              ),
            ),
          ),
        ),
        errorBuilder: (context, error) => ColoredBox(
          color: cameraGround,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Glyph(
                    DorakGlyph.cameraOff,
                    size: 36,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    scannerErrorMessage(error),
                    textAlign: TextAlign.center,
                    style: archivo(
                      15,
                      FontWeight.w500,
                      height: 1.4,
                    ).copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    onPressed: () =>
                        _controller.start().catchError(widget.onError),
                    icon: const Glyph(DorakGlyph.refresh, size: 20),
                    label: const Text('Retry camera'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        top: 8,
        right: 8,
        child: SafeArea(
          child: ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              if (!state.isRunning ||
                  state.torchState == TorchState.unavailable) {
                return const SizedBox.shrink();
              }
              final on = state.torchState == TorchState.on;
              return IconButton.filledTonal(
                tooltip: on ? 'Turn light off' : 'Turn light on',
                isSelected: on,
                style: IconButton.styleFrom(
                  backgroundColor: on ? Colors.white : Colors.black45,
                  foregroundColor: on ? Colors.black : Colors.white,
                ),
                onPressed: _controller.toggleTorch,
                icon: Glyph(
                  on ? DorakGlyph.flashlight : DorakGlyph.flashlightOff,
                  color: on ? Colors.black : Colors.white,
                ),
              );
            },
          ),
        ),
      ),
    ],
  );
}
