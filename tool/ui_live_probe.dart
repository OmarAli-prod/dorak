import 'package:dorak/main.dart';
import 'package:dorak/providers/app_providers.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Development-only entry point for manually checking live screens with the
/// dedicated Firebase test account. Do not use in a release build.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const email = String.fromEnvironment('CORE01_TEST_EMAIL');
  const password = String.fromEnvironment('CORE01_TEST_PASSWORD');
  if (email.isEmpty || password.isEmpty) {
    throw StateError('CORE01_TEST_EMAIL and CORE01_TEST_PASSWORD are required');
  }
  await FirebaseBootstrap.initialize();
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: email,
    password: password,
  );
  runApp(const AppProviders(child: DorakApp()));
}
