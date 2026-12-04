import 'package:provider/provider.dart';
import 'package:flutter/widgets.dart';

import '../repositories/firestore_machine_repository.dart';
import '../repositories/firestore_queue_repository.dart';
import '../repositories/machine_repository.dart';
import '../repositories/queue_repository.dart';
import '../services/member_identity_service.dart';
import 'member_provider.dart';
import 'qr_provider.dart';
import 'machine_list_provider.dart';

/// Provides repositories and the dashboard subscription to future live screens.
/// Provider creates these lazily, so Phase 1 screens do not start Firestore reads.
class AppProviders extends StatelessWidget {
  const AppProviders({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<MachineRepository>(create: (_) => FirestoreMachineRepository()),
      Provider<QueueRepository>(create: (_) => FirestoreQueueRepository()),
      Provider<MemberIdentityService>(
        create: (_) =>
            MemberIdentityService(SharedPreferencesMemberIdentityStore()),
      ),
      ChangeNotifierProvider<MemberProvider>(
        create: (context) =>
            MemberProvider(context.read<MemberIdentityService>()),
      ),
      ChangeNotifierProvider<QrProvider>(
        create: (context) => QrProvider(context.read<MachineRepository>()),
      ),
      ChangeNotifierProvider<MachineListProvider>(
        create: (context) =>
            MachineListProvider(context.read<MachineRepository>()),
      ),
    ],
    child: child,
  );
}
