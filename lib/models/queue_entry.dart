import 'model_fields.dart';

/// A member waiting for one machine. Array order, rather than joinedAt, is FIFO.
final class QueueEntry {
  QueueEntry({
    required this.memberId,
    required this.displayName,
    required this.entryId,
    required this.joinedAt,
  }) {
    requiredText(memberId, 'memberId');
    requiredText(displayName, 'displayName');
    requiredText(entryId, 'entryId');
  }

  final String memberId;
  final String displayName;
  final String entryId;
  final DateTime joinedAt;

  factory QueueEntry.fromMap(
    Map<String, dynamic> map, {
    TimestampDecoder? decodeTimestamp,
  }) => QueueEntry(
    memberId: requiredText(map['memberId'], 'memberId'),
    displayName: requiredText(map['displayName'], 'displayName'),
    entryId: requiredText(map['entryId'], 'entryId'),
    joinedAt: requiredTimestamp(
      map['joinedAt'],
      'joinedAt',
      decodeTimestamp: decodeTimestamp,
    ),
  );

  Map<String, dynamic> toMap({TimestampEncoder? encodeTimestamp}) => {
    'memberId': memberId,
    'displayName': displayName,
    'entryId': entryId,
    'joinedAt': encodeTimestamp?.call(joinedAt) ?? joinedAt,
  };
}

/// The member currently using one machine.
final class MachineOccupant {
  MachineOccupant({
    required this.memberId,
    required this.displayName,
    required this.turnId,
    required this.startedAt,
    this.claimed = true,
  }) {
    requiredText(memberId, 'memberId');
    requiredText(displayName, 'displayName');
    requiredText(turnId, 'turnId');
  }

  final String memberId;
  final String displayName;
  final String turnId;
  final DateTime startedAt;

  /// False while a member promoted from the line has not yet tapped
  /// "I'm here". [startedAt] is then when the turn was offered.
  final bool claimed;

  factory MachineOccupant.fromMap(
    Map<String, dynamic> map, {
    TimestampDecoder? decodeTimestamp,
  }) => MachineOccupant(
    memberId: requiredText(map['memberId'], 'memberId'),
    displayName: requiredText(map['displayName'], 'displayName'),
    turnId: requiredText(map['turnId'], 'turnId'),
    startedAt: requiredTimestamp(
      map['startedAt'],
      'startedAt',
      decodeTimestamp: decodeTimestamp,
    ),
    // Documents written before claims existed have no field: claimed.
    claimed: map['claimed'] != false,
  );

  Map<String, dynamic> toMap({TimestampEncoder? encodeTimestamp}) => {
    'memberId': memberId,
    'displayName': displayName,
    'turnId': turnId,
    'startedAt': encodeTimestamp?.call(startedAt) ?? startedAt,
    if (!claimed) 'claimed': false,
  };
}
