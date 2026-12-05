import 'package:flutter/material.dart';

enum MachineStatus { free, busy, queued }

const kMe = 'omar';

class Machine {
  Machine({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.icon,
    required this.turnMinutes,
    required this.howTo,
    this.currentUser,
    this.currentRemaining = 0,
    List<String>? queue,
  }) : queue = queue ?? [];

  final String id;
  final String name;
  final String muscleGroup;
  final IconData icon;

  final int turnMinutes;
  final String howTo;

  String? currentUser;

  int currentRemaining;

  final List<String> queue;

  MachineStatus get status => currentUser == null
      ? MachineStatus.free
      : queue.isEmpty
      ? MachineStatus.busy
      : MachineStatus.queued;

  int get waitMinutes => waitFor(queue.length);

  int waitFor(int position) =>
      currentUser == null ? 0 : currentRemaining + position * turnMinutes;

  void join(String member) {
    if (currentUser == null) {
      currentUser = member;
      currentRemaining = turnMinutes;
    } else if (!queue.contains(member)) {
      queue.add(member);
    }
  }

  void leave(String member) => queue.remove(member);

  void done() {
    if (queue.isEmpty) {
      currentUser = null;
      currentRemaining = 0;
    } else {
      currentUser = queue.removeAt(0);
      currentRemaining = turnMinutes;
    }
  }
}

const muscleGroups = ['Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Cardio'];

final machines = <Machine>[
  Machine(
    id: 'DRK-01',
    name: 'Bench Press',
    muscleGroup: 'Chest',
    icon: Icons.fitness_center,
    turnMinutes: 6,
    howTo:
        'Lie flat, feet planted, grip just outside shoulder width. '
        'Lower the bar to mid-chest, then press up until arms are straight.',
    currentUser: 'Karim',
    currentRemaining: 4,
    queue: ['Mona', 'Youssef', 'Hana'],
  ),
  Machine(
    id: 'DRK-02',
    name: 'Incline Press',
    muscleGroup: 'Chest',
    icon: Icons.fitness_center,
    turnMinutes: 6,
    howTo:
        'Set the bench to 30-45 degrees. Press the bar from upper chest '
        'to lockout, keeping shoulder blades pinned.',
  ),
  Machine(
    id: 'DRK-03',
    name: 'Lat Pulldown',
    muscleGroup: 'Back',
    icon: Icons.vertical_align_bottom,
    turnMinutes: 5,
    howTo:
        'Lock thighs under the pad. Pull the bar to your upper chest, '
        'driving elbows down, then control it back up.',
    currentUser: 'Salma',
    currentRemaining: 2,
  ),
  Machine(
    id: 'DRK-04',
    name: 'Seated Row',
    muscleGroup: 'Back',
    icon: Icons.rowing,
    turnMinutes: 5,
    howTo:
        'Sit tall, knees soft. Pull the handle to your stomach, squeeze '
        'shoulder blades together, then extend slowly.',
  ),
  Machine(
    id: 'DRK-05',
    name: 'Squat Rack',
    muscleGroup: 'Legs',
    icon: Icons.accessibility_new,
    turnMinutes: 8,
    howTo:
        'Bar on upper back, feet shoulder width. Sit down and back until '
        'thighs are parallel, then drive up through your heels.',
    currentUser: 'Tarek',
    currentRemaining: 6,
    queue: ['Ali', 'Nour', 'Ziad'],
  ),
  Machine(
    id: 'DRK-06',
    name: 'Leg Press',
    muscleGroup: 'Legs',
    icon: Icons.airline_seat_legroom_extra,
    turnMinutes: 6,
    howTo:
        'Feet hip width on the platform. Lower until knees reach 90 '
        'degrees; never lock your knees at the top.',
  ),
  Machine(
    id: 'DRK-07',
    name: 'Shoulder Press',
    muscleGroup: 'Shoulders',
    icon: Icons.sports_gymnastics,
    turnMinutes: 5,
    howTo:
        'Back flat on the pad. Press handles overhead without arching, '
        'lower to ear level.',
    currentUser: 'Laila',
    currentRemaining: 3,
    queue: ['Hassan'],
  ),
  Machine(
    id: 'DRK-08',
    name: 'Cable Station',
    muscleGroup: 'Arms',
    icon: Icons.cable,
    turnMinutes: 5,
    howTo:
        'Pick the attachment, set the pulley height, keep elbows fixed '
        'for curls and pushdowns.',
    currentUser: 'Mostafa',
    currentRemaining: 1,
  ),
  Machine(
    id: 'DRK-09',
    name: 'Treadmill 1',
    muscleGroup: 'Cardio',
    icon: Icons.directions_run,
    turnMinutes: 15,
    howTo:
        'Clip the safety key to your shirt. Start slow and raise speed '
        'gradually; use the incline instead of the handrails.',
    currentUser: 'Rana',
    currentRemaining: 9,
    queue: ['Adam'],
  ),
  Machine(
    id: 'DRK-10',
    name: 'Treadmill 2',
    muscleGroup: 'Cardio',
    icon: Icons.directions_run,
    turnMinutes: 15,
    howTo:
        'Clip the safety key to your shirt. Start slow and raise speed '
        'gradually; use the incline instead of the handrails.',
  ),
];

Machine? machineById(String id) {
  final code = id.trim().toUpperCase();
  for (final m in machines) {
    if (m.id == code) return m;
  }
  return null;
}

class WorkoutLog {
  const WorkoutLog(this.date, this.title, this.minutes, this.machinesUsed);
  final String date;
  final String title;
  final int minutes;
  final int machinesUsed;
}

const profileName = 'Omar Ali';
const profileMemberId = 'MBR-202300942';

const workoutHistory = [
  WorkoutLog('Mon 26 Oct', 'Push day', 62, 5),
  WorkoutLog('Sat 24 Oct', 'Legs', 71, 4),
  WorkoutLog('Thu 22 Oct', 'Pull day', 55, 5),
  WorkoutLog('Tue 20 Oct', 'Cardio + core', 40, 2),
];

final machinesRevision = ValueNotifier(0);

String displayName(String member) => member == kMe ? 'You' : member;
