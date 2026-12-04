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

  testWidgets('valid scanned QR opens matching detail once', (tester) async {
    await tester.pumpWidget(app());
    scan('dorak:machine:DRK-01');
    scan('dorak:machine:DRK-01');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(MachineDetailScreen), findsOneWidget);
    machines.emitOne('DRK-01');
    await tester.pump();
    expect(find.text('Bench Press'), findsWidgets);
    scan('dorak:machine:DRK-01');
    await tester.pump();
    expect(find.byType(MachineDetailScreen), findsOneWidget);
  });

  testWidgets('malformed and unknown QR show feedback without navigation', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    scan('other:machine:DRK-01');
    await tester.pump();
    expect(find.text('Invalid machine QR or code.'), findsOneWidget);
    expect(find.byType(MachineDetailScreen), findsNothing);
    scan('dorak:machine:MISSING');
    await tester.pump();
    expect(find.text('No machine with code MISSING.'), findsOneWidget);
    expect(find.byType(MachineDetailScreen), findsNothing);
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

  testWidgets('manual code uses repository and opens detail', (tester) async {
    await tester.pumpWidget(app());
    await tester.scrollUntilVisible(find.text('Open machine'), 200);
    await tester.tap(find.text('Open machine'));
    await tester.pump();
    expect(
      find.text('Enter the code printed under the QR sticker'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), ' drk-01 ');
    await tester.tap(find.text('Open machine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(MachineDetailScreen), findsOneWidget);
  });
}
