import '../models/machine.dart';

/// Stable initial catalog. Seeding only creates absent documents.
List<Machine> initialMachines(DateTime seededAt) => [
  for (final (id, name, group, seconds) in const [
    ('DRK-01', 'Bench Press', 'Chest', 360),
    ('DRK-02', 'Incline Press', 'Chest', 360),
    ('DRK-03', 'Lat Pulldown', 'Back', 300),
    ('DRK-04', 'Seated Row', 'Back', 300),
    ('DRK-05', 'Squat Rack', 'Legs', 480),
    ('DRK-06', 'Leg Press', 'Legs', 360),
    ('DRK-07', 'Shoulder Press', 'Shoulders', 300),
    ('DRK-08', 'Cable Station', 'Arms', 300),
    ('DRK-09', 'Treadmill 1', 'Cardio', 900),
    ('DRK-10', 'Treadmill 2', 'Cardio', 900),
  ])
    Machine(
      id: id,
      name: name,
      muscleGroup: group,
      turnDurationSeconds: seconds,
      occupant: null,
      waiting: const [],
      updatedAt: seededAt,
    ),
];
