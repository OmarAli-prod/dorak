import 'model_fields.dart';
import 'queue_entry.dart';

enum MachineStatus { free, busy, queued, outOfOrder }

/// One machines/{id} document. The document ID is kept outside its field map.
final class Machine {
  Machine({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.turnDurationSeconds,
    required this.occupant,
    required List<QueueEntry> waiting,
    required this.updatedAt,
    this.outOfOrder = false,
  }) : waiting = List.unmodifiable(waiting) {
    requiredText(id, 'id');
    requiredText(name, 'name');
    requiredText(muscleGroup, 'muscleGroup');
    positiveInt(turnDurationSeconds, 'turnDurationSeconds');
    if (occupant == null && waiting.isNotEmpty) {
      throw const FormatException('waiting requires an occupant');
    }
    final memberIds = <String>{};
    final entryIds = <String>{};
    if (occupant != null) memberIds.add(occupant!.memberId);
    for (final entry in waiting) {
      if (!memberIds.add(entry.memberId)) {
        throw const FormatException('duplicate memberId on machine');
      }
      if (!entryIds.add(entry.entryId)) {
        throw const FormatException('duplicate entryId on machine');
      }
    }
  }

  final String id;
  final String name;
  final String muscleGroup;
  final int turnDurationSeconds;
  final MachineOccupant? occupant;
  final List<QueueEntry> waiting;
  final DateTime updatedAt;

  /// Reported broken by a member. Nobody can join until someone clears it.
  final bool outOfOrder;

  /// Returns a validated machine with the same catalog fields and new queue state.
  Machine withQueue({
    required MachineOccupant? occupant,
    required List<QueueEntry> waiting,
  }) => Machine(
    id: id,
    name: name,
    muscleGroup: muscleGroup,
    turnDurationSeconds: turnDurationSeconds,
    occupant: occupant,
    waiting: waiting,
    updatedAt: updatedAt,
    outOfOrder: outOfOrder,
  );

  /// Same machine and queue, reported broken or fixed.
  Machine withOutOfOrder(bool value) => Machine(
    id: id,
    name: name,
    muscleGroup: muscleGroup,
    turnDurationSeconds: turnDurationSeconds,
    occupant: occupant,
    waiting: waiting,
    updatedAt: updatedAt,
    outOfOrder: value,
  );

  MachineStatus get status => outOfOrder
      ? MachineStatus.outOfOrder
      : occupant == null
      ? MachineStatus.free
      : waiting.isEmpty
      ? MachineStatus.busy
      : MachineStatus.queued;

  factory Machine.fromMap(
    String id,
    Map<String, dynamic> map, {
    TimestampDecoder? decodeTimestamp,
  }) {
    final rawWaiting = map['waiting'];
    if (rawWaiting is! List) {
      throw const FormatException('waiting must be a list');
    }
    final rawOccupant = map['occupant'];
    return Machine(
      id: id,
      name: requiredText(map['name'], 'name'),
      muscleGroup: requiredText(map['muscleGroup'], 'muscleGroup'),
      turnDurationSeconds: positiveInt(
        map['turnDurationSeconds'],
        'turnDurationSeconds',
      ),
      occupant: rawOccupant == null
          ? null
          : MachineOccupant.fromMap(
              requiredMap(rawOccupant, 'occupant'),
              decodeTimestamp: decodeTimestamp,
            ),
      waiting: [
        for (final entry in rawWaiting)
          QueueEntry.fromMap(
            requiredMap(entry, 'waiting entry'),
            decodeTimestamp: decodeTimestamp,
          ),
      ],
      updatedAt: requiredTimestamp(
        map['updatedAt'],
        'updatedAt',
        decodeTimestamp: decodeTimestamp,
      ),
      outOfOrder: map['outOfOrder'] == true,
    );
  }

  /// DateTime values are Firestore-compatible writes. The Firestore repository
  /// can decode Timestamp reads and replace updatedAt with a server timestamp.
  Map<String, dynamic> toMap({TimestampEncoder? encodeTimestamp}) => {
    'name': name,
    'muscleGroup': muscleGroup,
    'turnDurationSeconds': turnDurationSeconds,
    'occupant': occupant?.toMap(encodeTimestamp: encodeTimestamp),
    'waiting': [
      for (final entry in waiting)
        entry.toMap(encodeTimestamp: encodeTimestamp),
    ],
    'updatedAt': encodeTimestamp?.call(updatedAt) ?? updatedAt,
    // Written only when set, so queue writes never touch this field and keep
    // passing rules that allow only occupant, waiting and updatedAt.
    if (outOfOrder) 'outOfOrder': true,
  };
}
