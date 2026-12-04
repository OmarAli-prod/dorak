import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter/material.dart';

/// Manual CORE-03 probe; run with `flutter run -t tool/core03_identity_probe.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final identity = await MemberIdentityService(
    SharedPreferencesMemberIdentityStore(),
  ).load();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text(identity.memberId, textDirection: TextDirection.ltr),
        ),
      ),
    ),
  );
}
