import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/machine.dart';

/// Shared Firestore timestamp decoding for reads and transactional writes.
Machine decodeFirestoreMachine(
  DocumentSnapshot<Map<String, dynamic>> document,
) => Machine.fromMap(
  document.id,
  document.data()!,
  decodeTimestamp: (value) {
    if (value is Timestamp) return value.toDate();
    throw const FormatException('Expected Firestore Timestamp');
  },
);
