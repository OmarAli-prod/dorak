import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

String scannerErrorMessage(Object error) {
  if (error is MobileScannerException) {
    return switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied =>
        'Camera access denied. Enable it in device Settings.',
      MobileScannerErrorCode.unsupported =>
        'Camera scanning is unavailable on this device.',
      _ => 'Camera error. Try again or enter the machine code.',
    };
  }
  return 'Scanner error. Try again or enter the machine code.';
}

/// Camera adapter; the parent owns QR validation and navigation.
class QrCameraView extends StatefulWidget {
  const QrCameraView({super.key, required this.onCode, required this.onError});

  final ValueChanged<String> onCode;
  final ValueChanged<Object> onError;

  @override
  State<QrCameraView> createState() => _QrCameraViewState();
}

class _QrCameraViewState extends State<QrCameraView> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controller,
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
    errorBuilder: (context, error) => ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white, size: 36),
              const SizedBox(height: 12),
              Text(
                scannerErrorMessage(error),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _controller.start().catchError(widget.onError),
                child: const Text('Retry camera'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
