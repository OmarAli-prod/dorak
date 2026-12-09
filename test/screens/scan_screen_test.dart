import 'package:dorak/models/machine.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/providers/qr_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/screens/scan_screen.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

void main() {
  late MemoryMachineRepository machines;
  late MemoryQueueRepository queues;
  late MemberProvider member;
  late QrProvider qr;
  late ValueChanged<String> scan;
  late ValueChanged<Object> cameraError;

  setUp(() {
    machines = MemoryMachineRepository();
    queues = MemoryQueueRepository(machines);
    member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    qr = QrProvider(machines);
    machines.documents['DRK-01'] = Machine(
      id: 'DRK-01',
      name: 'Bench Press',
      muscleGroup: 'Chest',
      turnDurationSeconds: 300,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.utc(2026),
    );
  });
  tearDown(() async {
    qr.dispose();
    member.dispose();
    await machines.close();
  });

  Widget app() => MultiProvider(
    providers: [
      Provider<MachineRepository>.value(value: machines),
      Provider<QueueRepository>.value(value: queues),
      ChangeNotifierProvider<QrProvider>.value(value: qr),
      ChangeNotifierProvider<MemberProvider>.value(value: member),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: ScanScreen(
          scannerBuilder: (context, onCode, onError) {
            scan = onCode;
            cameraError = onError;
            return const ColoredBox(color: Colors.black);
          },
        ),
      ),
    ),
  );

  testWidgets('valid QR opens one preview sheet, then details', (tester) async {
    await member.load();
    await tester.pumpWidget(app());
    scan('dorak:machine:DRK-01');
    scan('dorak:machine:DRK-01');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MachinePreviewSheet), findsOneWidget);
    machines.emitOne('DRK-01');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bench Press'), findsWidgets);
    expect(find.text('Set name to join'), findsOneWidget);
    // Detections are ignored while the sheet is open.
    scan('dorak:machine:DRK-01');
    await tester.pump();
    expect(find.byType(MachinePreviewSheet), findsOneWidget);
    await tester.ensureVisible(find.text('Open details'));
    await tester.pump();
    await tester.tap(find.text('Open details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MachineDetailScreen), findsOneWidget);
  });

  testWidgets('wrong QR shows one error card and is not rescanned in a loop', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    scan('https://example.com/menu');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Not a Dorak code'), findsOneWidget);
    expect(
      find.textContaining("isn't a Dorak machine sticker"),
      findsOneWidget,
    );
    expect(find.byType(MachinePreviewSheet), findsNothing);
    // The same sticker still in view is ignored while the error shows...
    scan('https://example.com/menu');
    await tester.pump();
    expect(find.text('Not a Dorak code'), findsOneWidget);
    await tester.tap(find.text('Scan again'));
    await tester.pump(const Duration(milliseconds: 300));
    // ...and right after "Scan again", so it cannot flash back instantly.
    scan('https://example.com/menu');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Not a Dorak code'), findsNothing);
    expect(find.text('Align the QR code inside the frame'), findsOneWidget);
    // A different code is read immediately.
    scan('dorak:machine:MISSING');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Machine not found'), findsOneWidget);
    expect(
      find.text('No machine with code MISSING at this gym.'),
      findsOneWidget,
    );
  });

  testWidgets('camera permission and scanner errors show feedback', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    cameraError(
      const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      ),
    );
    await tester.pump();
    expect(find.textContaining('Camera access denied'), findsOneWidget);
    cameraError(StateError('camera failed'));
    await tester.pump();
    expect(find.textContaining('Scanner error'), findsOneWidget);
    expect(find.byType(MachineDetailScreen), findsNothing);
  });

  testWidgets('typed code validates inline and opens the preview', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Enter code instead'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open machine'));
    await tester.pump();
    expect(
      find.text('Enter the code printed under the QR sticker'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), 'DRK 01');
    await tester.tap(find.text('Open machine'));
    await tester.pump();
    expect(
      find.text(
        "Machine codes can't contain spaces or slashes. Copy it exactly as printed.",
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), ' drk-01 ');
    await tester.tap(find.text('Open machine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(MachinePreviewSheet), findsOneWidget);
  });
}
