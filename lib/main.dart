// =====================================================================
//  TALLY - habit tracker (Flutter + SQLite)
//  THE WHOLE APP IS IN THIS ONE FILE.
//
//  HOW TO FIND THINGS: press Ctrl+F (Cmd+F on Mac) and search a tag:
//    #SETTINGS   switches and sizes (confetti, haptics, weeks shown...)
//    #COLORS     every color in the app
//    #WORDS      every piece of text the user sees
//    #DATA       habit model + SQLite database
//    #RULES      dates, schedules, streak counting
//    #APP        app start + theme + font
//    #HOME       the main screen (hero ring, week strip, habit list)
//    #FORM       the add / edit habit screen
//    #HISTORY    the history screen
//    #PARTS      small reusable pieces (tick box, tally marks, ring...)
//
//  Lines marked  // EDIT:  are safe spots to change.
//  GUIDE.md has step-by-step recipes for common changes.
// =====================================================================

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// =====================================================================
//  #SETTINGS
// =====================================================================
class Config {
  static const appName = 'Tally';                  // EDIT: name in the task switcher
  static const fontFamily = 'sans-serif-condensed'; // EDIT: 'sans-serif', 'serif', 'monospace', 'casual'
  static const haptics = true;                      // EDIT: false = no vibration on taps
  static const confetti = true;                     // EDIT: false = no celebration
  static const daysShownOnHome = 7;                 // EDIT: days in the strip on the home screen
  static const historyWeeks = 5;                    // EDIT: weeks of dots in History
  static const double cardRadius = 22;              // EDIT: roundness of habit rows and cards
  static const double heroRadius = 30;              // EDIT: roundness of the big colored card
  static const double ringSize = 132;               // EDIT: size of the progress ring
}

// =====================================================================
//  #COLORS   (format: Color(0xFF + 6-digit hex code))
// =====================================================================
class Look {
  final Color paper; // screen background
  final Color card;  // habit rows, cards, inputs
  final Color ink;   // main text
  final Color soft;  // secondary text
  final Color line;  // thin borders
  final Color heroA; // big card gradient: start color
  final Color heroB; // big card gradient: end color

  const Look({
    required this.paper,
    required this.card,
    required this.ink,
    required this.soft,
    required this.line,
    required this.heroA,
    required this.heroB,
  });

  // EDIT: light theme
  static const light = Look(
    paper: Color(0xFFF1F3FA),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF151B4A),
    soft: Color(0xFF6A71A0),
    line: Color(0xFFDDE1F0),
    heroA: Color(0xFF2B2FBF),
    heroB: Color(0xFF7A2BE0),
  );

  // EDIT: dark theme
  static const dark = Look(
    paper: Color(0xFF0D1130),
    card: Color(0xFF181D47),
    ink: Color(0xFFEEF0FF),
    soft: Color(0xFF9CA3D6),
    line: Color(0xFF2A3068),
    heroA: Color(0xFF3B40E6),
    heroB: Color(0xFF8E3DFF),
  );

  // EDIT: the "highlighter pack". Each habit gets the next color in this list.
  // Add or remove colors freely.
  static const markers = [
    Color(0xFFFF5C8A), // pink
    Color(0xFFFF9F1C), // orange
    Color(0xFFFFD60A), // yellow
    Color(0xFF3DD6A3), // mint
    Color(0xFF38B6FF), // sky
    Color(0xFFA78BFA), // violet
    Color(0xFFFF7A59), // coral
  ];

  static const onMarker = Color(0xFF151B4A); // text drawn on top of a marker color
  static const onHero = Color(0xFFFFFFFF);   // text drawn on the big colored card
  static const flame = Color(0xFFFF8A00);    // streak flame

  static Look of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static Color markerFor(int habitId) => markers[habitId % markers.length];

  LinearGradient get heroGradient => LinearGradient(
      colors: [heroA, heroB], begin: Alignment.topLeft, end: Alignment.bottomRight);
}

// Same color, but see-through. opacity: 0 (invisible) to 1 (solid).
Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

// =====================================================================
//  #WORDS   (all visible text)
// =====================================================================
class Words {
  // Home
  static const history = 'History';
  static const newHabit = 'New habit';
  static const emptyNoHabits = 'No habits yet.\nAdd your first one below.';
  static const emptyThisDay = 'Nothing is scheduled for this day.';

  // The big colored card on Home. Edit the sentences freely.
  static String heroTitle(int done, int total) {
    if (total == 0) return 'A clean page.';
    if (done == 0) return "Blank page.\nLet's fill it.";
    if (done == total) return 'Page complete.\nNice work.';
    final left = total - done;
    return left == 1 ? 'One more\nto go.' : '$left to go.';
  }

  static String heroSub(int streak) =>
      streak == 0 ? 'Start a streak today.' : 'Best streak right now: $streak ${unit(streak, false)}.';

  // Add / edit screen
  static const newHabitTitle = 'New habit';
  static const editHabitTitle = 'Edit habit';
  static const fieldName = 'Name';
  static const hintName = 'e.g. Read 20 pages';
  static const nameMissing = 'Give the habit a name first.';
  static const fieldType = 'How do you track it?';
  static const typeTick = 'Tick it off';
  static const typeTally = 'Count it';
  static const goalPerDay = 'Goal per day';
  static const fieldRepeat = 'Repeat';
  static const repeatDaily = 'Every day';
  static const repeatDays = 'Certain days';
  static const repeatPerWeek = 'Times a week';
  static const timesPerWeekLabel = 'Times a week';
  static const save = 'Save habit';
  static const delete = 'Delete habit';
  static const deleteTitle = 'Delete this habit?';
  static const deleteBody = 'The habit and all its history will be removed.';
  static const cancel = 'Cancel';
  static const back = 'Back';

  // History screen
  static const historyTitle = 'History';
  static const emptyHistory = 'Your history shows up here\nonce you add a habit.';
  static String historySummary(int n) => n == 1 ? 'completion' : 'completions';
  static String historyWindow(int weeks) => 'in the last $weeks weeks';
  static String best(int n, bool weekly) => 'Best: $n ${unit(n, weekly)}';

  // Shared
  static const everyDay = 'Every day';
  static String timesAWeek(int n) => n == 1 ? 'Once a week' : '$n times a week';
  static String unit(int n, bool weekly) =>
      weekly ? (n == 1 ? 'week' : 'weeks') : (n == 1 ? 'day' : 'days');

  static const daysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const daysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const daysLetter = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String dateTitle(DateTime d) =>
      '${daysLong[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
}

// =====================================================================
//  #DATA   habit model + database
// =====================================================================
enum Freq { daily, weekdays, perWeek }

class Habit {
  final int? id;
  final String name;
  final bool isCount;     // false = tick it off, true = count it
  final int target;       // counts needed to be "done" (1 for tick habits)
  final Freq freq;        // daily / certain weekdays / times a week
  final int weekdays;     // chosen days as bits: Mon=1, Tue=2, Wed=4, ...
  final int perWeek;      // used when freq is perWeek
  final String createdAt; // 'yyyy-MM-dd'

  const Habit({
    this.id,
    required this.name,
    required this.isCount,
    required this.target,
    required this.freq,
    required this.weekdays,
    required this.perWeek,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'is_count': isCount ? 1 : 0,
        'target': target,
        'freq': freq.index,
        'weekdays': weekdays,
        'per_week': perWeek,
        'created_at': createdAt,
      };

  factory Habit.fromMap(Map<String, Object?> m) => Habit(
        id: m['id'] as int,
        name: m['name'] as String,
        isCount: m['is_count'] == 1,
        target: m['target'] as int,
        freq: Freq.values[m['freq'] as int],
        weekdays: m['weekdays'] as int,
        perWeek: m['per_week'] as int,
        createdAt: m['created_at'] as String,
      );
}

// Two tables: habits (one row per habit) and
// checkins (one row per habit per day that has progress).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'tally.db');
    return openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE habits(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          is_count INTEGER NOT NULL,
          target INTEGER NOT NULL,
          freq INTEGER NOT NULL,
          weekdays INTEGER NOT NULL,
          per_week INTEGER NOT NULL,
          created_at TEXT NOT NULL
        )''');
      await db.execute('''
        CREATE TABLE checkins(
          habit_id INTEGER NOT NULL,
          day TEXT NOT NULL,
          value INTEGER NOT NULL,
          PRIMARY KEY (habit_id, day)
        )''');
    });
  }

  Future<List<Habit>> getHabits() async {
    final db = await _database;
    return (await db.query('habits', orderBy: 'id')).map(Habit.fromMap).toList();
  }

  Future<void> insertHabit(Habit h) async {
    final db = await _database;
    await db.insert('habits', h.toMap());
  }

  Future<void> updateHabit(Habit h) async {
    final db = await _database;
    await db.update('habits', h.toMap(), where: 'id = ?', whereArgs: [h.id]);
  }

  Future<void> deleteHabit(int id) async {
    final db = await _database;
    await db.delete('checkins', where: 'habit_id = ?', whereArgs: [id]);
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  // Result shape: { habitId: { 'yyyy-MM-dd': value } }
  Future<Map<int, Map<String, int>>> getAllCheckins() async {
    final db = await _database;
    final result = <int, Map<String, int>>{};
    for (final r in await db.query('checkins')) {
      result.putIfAbsent(r['habit_id'] as int, () => {})[r['day'] as String] = r['value'] as int;
    }
    return result;
  }

  // Saves progress for one habit on one day. A value of 0 removes it.
  Future<void> setValue(int habitId, String day, int value) async {
    final db = await _database;
    if (value <= 0) {
      await db.delete('checkins', where: 'habit_id = ? AND day = ?', whereArgs: [habitId, day]);
    } else {
      await db.insert('checkins', {'habit_id': habitId, 'day': day, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}

// =====================================================================
//  #RULES   dates, schedules, streaks
// =====================================================================
String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseKey(String k) {
  final parts = k.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

// Does this habit apply on this date?
bool isScheduled(Habit h, DateTime d) {
  if (h.freq == Freq.weekdays) return ((h.weekdays >> (d.weekday - 1)) & 1) == 1;
  return true; // daily and times-a-week habits can happen any day
}

// Short text under a habit name: "Every day", "Mon, Wed, Fri", "3 times a week".
String scheduleLabel(Habit h) {
  if (h.freq == Freq.daily) return Words.everyDay;
  if (h.freq == Freq.perWeek) return Words.timesAWeek(h.perWeek);
  return [for (int i = 0; i < 7; i++) if (((h.weekdays >> i) & 1) == 1) Words.daysShort[i]].join(', ');
}

class Streak {
  final int current;
  final int best;
  final bool weekly; // counted in weeks (for times-a-week habits)
  const Streak(this.current, this.best, this.weekly);
}

// checkins = { 'yyyy-MM-dd': value } for ONE habit.
// EDIT: change the streak rules here. Today never breaks a streak.
Streak calcStreak(Habit h, Map<String, int> checkins, DateTime now) {
  bool done(DateTime d) => (checkins[dateKey(d)] ?? 0) >= h.target;
  final start = parseKey(h.createdAt);
  int run = 0, best = 0;

  if (h.freq == Freq.perWeek) {
    // Weeks (Mon-Sun) in which you reached the weekly goal, in a row.
    var week = addDays(start, -(start.weekday - 1));
    final thisWeek = addDays(now, -(now.weekday - 1));
    while (!week.isAfter(thisWeek)) {
      int n = 0;
      for (int i = 0; i < 7; i++) {
        if (done(addDays(week, i))) n++;
      }
      if (n >= h.perWeek) {
        run++;
        best = max(best, run);
      } else if (week != thisWeek) {
        run = 0;
      }
      week = addDays(week, 7);
    }
    return Streak(run, best, true);
  }

  // Daily / certain days: consecutive scheduled days that were done.
  var d = start;
  while (!d.isAfter(now)) {
    if (isScheduled(h, d)) {
      if (done(d)) {
        run++;
        best = max(best, run);
      } else if (d != now) {
        run = 0;
      }
    }
    d = addDays(d, 1);
  }
  return Streak(run, best, false);
}

// =====================================================================
//  #APP   start-up, theme and font
// =====================================================================
void main() => runApp(const TallyApp());

class TallyApp extends StatelessWidget {
  const TallyApp({super.key});

  ThemeData _theme(Brightness b) {
    final l = b == Brightness.dark ? Look.dark : Look.light;
    final base = ThemeData(brightness: b, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: l.paper,
      colorScheme: base.colorScheme.copyWith(primary: l.heroA, surface: l.paper, onSurface: l.ink),
      textTheme: base.textTheme.apply(
          fontFamily: Config.fontFamily, bodyColor: l.ink, displayColor: l.ink),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Config.appName,
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ThemeMode.system, // EDIT: ThemeMode.light or ThemeMode.dark to force one
      home: const HomeScreen(),
    );
  }
}

// =====================================================================
//  #HOME   the main screen
//  Top to bottom: date title, week strip, hero card, habit list.
// =====================================================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final _db = AppDatabase.instance;
  DateTime _selected = today(); // the day being viewed
  List<Habit> _habits = [];
  Map<int, Map<String, int>> _checkins = {};

  // Animation of the progress ring (it slides from the old state to the new one).
  late final AnimationController _ring =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..value = 1;
  List<double> _from = [];
  List<double> _to = [];

  // Confetti shown when every habit of the day is done.
  late final AnimationController _confetti =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ring.dispose();
    _confetti.dispose();
    super.dispose();
  }

  // ----- data -----
  Future<void> _load() async {
    final habits = await _db.getHabits();
    final checkins = await _db.getAllCheckins();
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _checkins = checkins;
    });
    _refreshRing();
  }

  List<Habit> get _shown => _habits
      .where((h) => isScheduled(h, _selected) && !_selected.isBefore(parseKey(h.createdAt)))
      .toList();

  int _valueOf(Habit h) => _checkins[h.id]?[dateKey(_selected)] ?? 0;
  bool _isDone(Habit h) => _valueOf(h) >= h.target;
  bool _allDone() => _shown.isNotEmpty && _shown.every(_isDone);

  Future<void> _setValue(Habit h, int value) async {
    final wasAllDone = _allDone();
    final key = dateKey(_selected);
    final map = _checkins.putIfAbsent(h.id!, () => {});
    if (value <= 0) {
      map.remove(key);
    } else {
      map[key] = value;
    }
    setState(() {});
    _refreshRing();

    if (!wasAllDone && _allDone()) {
      if (Config.haptics) HapticFeedback.heavyImpact();
      if (Config.confetti) _confetti.forward(from: 0);
    } else if (Config.haptics) {
      HapticFeedback.lightImpact();
    }
    await _db.setValue(h.id!, key, value);
  }

  // ----- ring animation -----
  List<double> _fractions() => [
        for (final h in _shown) (_valueOf(h) / h.target).clamp(0.0, 1.0).toDouble()
      ];

  List<double> _drawnNow() {
    final t = Curves.easeOutCubic.transform(_ring.value);
    return [
      for (int i = 0; i < _to.length; i++)
        (i < _from.length ? _from[i] : 0.0) + (_to[i] - (i < _from.length ? _from[i] : 0.0)) * t
    ];
  }

  void _refreshRing() {
    _from = _drawnNow();
    _to = _fractions();
    _ring.forward(from: 0);
  }

  // ----- navigation -----
  Future<void> _openForm([Habit? habit]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => HabitFormScreen(habit: habit)));
    _load();
  }

  Future<void> _openHistory() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen()));
    _load();
  }

  // ----- the big colored card -----
  Widget _hero(Look l, List<Habit> shown, int done, int bestStreak) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: l.heroGradient,
        borderRadius: BorderRadius.circular(Config.heroRadius),
        boxShadow: [BoxShadow(color: fade(l.heroA, 0.4), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: Row(children: [
        SizedBox(
          width: Config.ringSize,
          height: Config.ringSize,
          child: Stack(alignment: Alignment.center, children: [
            AnimatedBuilder(
              animation: _ring,
              builder: (_, __) => CustomPaint(
                size: const Size.square(Config.ringSize),
                painter: RingPainter(
                  from: _from,
                  to: _to,
                  t: Curves.easeOutCubic.transform(_ring.value),
                  colors: [for (final h in shown) Look.markerFor(h.id!)],
                ),
              ),
            ),
            Text('$done/${shown.length}',
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Look.onHero)),
          ]),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Words.heroTitle(done, shown.length),
                style: const TextStyle(
                    fontSize: 28, height: 1.1, fontWeight: FontWeight.w800, color: Look.onHero)),
            const SizedBox(height: 10),
            Text(Words.heroSub(bestStreak),
                style: TextStyle(fontSize: 15, height: 1.25, color: fade(Look.onHero, 0.8))),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final shown = _shown;
    final doneCount = shown.where(_isDone).length;
    final streaks = {for (final h in shown) h.id!: calcStreak(h, _checkins[h.id] ?? {}, today())};
    int bestStreak = 0;
    for (final s in streaks.values) {
      if (!s.weekly) bestStreak = max(bestStreak, s.current);
    }
    final days = [for (int i = Config.daysShownOnHome - 1; i >= 0; i--) addDays(today(), -i)];

    return Scaffold(
      body: Stack(children: [
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
            children: [
              // ----- title + History button -----
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(Words.dateTitle(_selected),
                      style: const TextStyle(
                          fontSize: 38, height: 1.0, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                ),
                const SizedBox(width: 12),
                PillButton(icon: Icons.bar_chart_rounded, label: Words.history, onTap: _openHistory),
              ]),
              const SizedBox(height: 20),

              // ----- last 7 days -----
              WeekStrip(days: days, selected: _selected, onSelect: (d) {
                setState(() => _selected = d);
                _refreshRing();
              }),
              const SizedBox(height: 20),

              // ----- big colored card -----
              _hero(l, shown, doneCount, bestStreak),
              const SizedBox(height: 24),

              // ----- habit list -----
              for (final h in shown)
                HabitRow(
                  key: ValueKey(h.id),
                  habit: h,
                  value: _valueOf(h),
                  streak: streaks[h.id]!,
                  onValue: (v) => _setValue(h, v),
                  onEdit: () => _openForm(h),
                ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(_habits.isEmpty ? Words.emptyNoHabits : Words.emptyThisDay,
                      style: TextStyle(fontSize: 18, color: l.soft)),
                ),

              // ----- add button -----
              GestureDetector(
                onTap: () => _openForm(),
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Config.cardRadius),
                    border: Border.all(color: fade(l.soft, 0.5), width: 2),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_rounded, color: l.ink),
                    const SizedBox(width: 8),
                    Text(Words.newHabit, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ],
          ),
        ),

        // ----- confetti layer (only visible while it plays) -----
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _confetti,
              builder: (_, __) => _confetti.isAnimating
                  ? CustomPaint(painter: ConfettiPainter(_confetti.value))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ]),
    );
  }
}

// One habit on the home screen.
// The marker color slowly fills the row from left to right as you make progress.
class HabitRow extends StatelessWidget {
  final Habit habit;
  final int value;
  final Streak streak;
  final ValueChanged<int> onValue;
  final VoidCallback onEdit;

  const HabitRow({
    super.key,
    required this.habit,
    required this.value,
    required this.streak,
    required this.onValue,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final marker = Look.markerFor(habit.id!);
    final frac = (value / habit.target).clamp(0.0, 1.0).toDouble();
    final done = frac >= 1;
    final fg = done ? Look.onMarker : l.ink; // text color on this row

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Config.cardRadius),
        child: Container(
          color: l.card,
          child: Stack(children: [
            // ----- the marker fill -----
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: frac),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  builder: (_, f, __) {
                    final solid = ((f - 0.9) / 0.1).clamp(0.0, 1.0).toDouble();
                    return FractionallySizedBox(
                      widthFactor: f,
                      heightFactor: 1,
                      child: ColoredBox(color: fade(marker, 0.38 + 0.62 * solid)),
                    );
                  },
                ),
              ),
            ),

            // ----- row content -----
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onEdit,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(habit.name,
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: fg)),
                      const SizedBox(height: 3),
                      Text(scheduleLabel(habit),
                          style: TextStyle(fontSize: 14, color: fade(fg, 0.7))),
                      if (habit.isCount) ...[
                        const SizedBox(height: 12),
                        TallyMarks(value: value, target: habit.target, color: fg),
                      ],
                    ]),
                  ),
                ),
                // ----- streak -----
                SizedBox(
                  width: 56,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.local_fire_department_rounded,
                        size: 24, color: streak.current > 0 ? Look.flame : fade(fg, 0.35)),
                    Text('${streak.current}',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
                    Text(Words.unit(streak.current, streak.weekly),
                        style: TextStyle(fontSize: 12, color: fade(fg, 0.7))),
                  ]),
                ),
                // ----- control -----
                if (habit.isCount)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    StepButton(icon: Icons.remove_rounded, color: fg, onTap: () => onValue(max(0, value - 1))),
                    StepButton(icon: Icons.add_rounded, color: fg, onTap: () => onValue(value + 1)),
                  ])
                else
                  TickBox(done: done, marker: marker, ink: l.ink, onTap: () => onValue(done ? 0 : 1)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// The row of recent days at the top of Home. The selected day gets the gradient.
class WeekStrip extends StatelessWidget {
  final List<DateTime> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  const WeekStrip({super.key, required this.days, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Row(children: [
      for (final d in days)
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(d),
            child: Column(children: [
              Text(Words.daysLetter[d.weekday - 1], style: TextStyle(fontSize: 14, color: l.soft)),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: d == selected ? l.heroGradient : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text('${d.day}',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: d == selected ? FontWeight.w800 : FontWeight.w500,
                        color: d == selected ? Look.onHero : l.ink)),
              ),
            ]),
          ),
        ),
    ]);
  }
}

// =====================================================================
//  #FORM   add / edit a habit
// =====================================================================
class HabitFormScreen extends StatefulWidget {
  final Habit? habit; // null = adding a new habit
  const HabitFormScreen({super.key, this.habit});
  @override
  State<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends State<HabitFormScreen> {
  late final TextEditingController _name;
  late bool _isCount;
  late int _target;
  late Freq _freq;
  late int _weekdays; // bits: Mon=1, Tue=2, Wed=4, ...
  late int _perWeek;
  bool _nameMissing = false;

  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    // EDIT: starting values for a NEW habit are the values after each ??
    _name = TextEditingController(text: h?.name ?? '');
    _isCount = h?.isCount ?? false;
    _target = (h != null && h.isCount) ? h.target : 3;
    _freq = h?.freq ?? Freq.daily;
    _weekdays = h?.weekdays ?? 31; // 31 = Monday to Friday
    _perWeek = h?.perWeek ?? 3;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameMissing = true);
      return;
    }
    final habit = Habit(
      id: widget.habit?.id,
      name: name,
      isCount: _isCount,
      target: _isCount ? _target : 1,
      freq: _freq,
      weekdays: _weekdays == 0 ? 127 : _weekdays, // no day picked = every day
      perWeek: _perWeek,
      createdAt: widget.habit?.createdAt ?? dateKey(today()),
    );
    if (widget.habit == null) {
      await AppDatabase.instance.insertHabit(habit);
    } else {
      await AppDatabase.instance.updateHabit(habit);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(Words.deleteTitle),
        content: const Text(Words.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(Words.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(Words.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await AppDatabase.instance.deleteHabit(widget.habit!.id!);
    if (mounted) Navigator.pop(context);
  }

  Widget _label(Look l, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: TextStyle(fontSize: 16, color: l.soft)),
      );

  // One of the 7 round weekday buttons (M T W T F S S).
  Widget _dayButton(Look l, int i) {
    final on = ((_weekdays >> i) & 1) == 1;
    return GestureDetector(
      onTap: () => setState(() => _weekdays ^= (1 << i)),
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: on ? l.heroGradient : null,
          color: on ? null : l.card,
        ),
        child: Text(Words.daysLetter[i],
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: on ? Look.onHero : l.soft)),
      ),
    );
  }

  Widget _stepperRow(Look l, String label, int value, int min, int max, ValueChanged<int> onChanged) {
    return Row(children: [
      Text(label, style: TextStyle(fontSize: 18, color: l.soft)),
      const Spacer(),
      NumberStepper(value: value, min: min, max: max, onChanged: onChanged),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final editing = widget.habit != null;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
          children: [
            const BackButtonRow(),
            const SizedBox(height: 20),
            Text(editing ? Words.editHabitTitle : Words.newHabitTitle,
                style: const TextStyle(fontSize: 38, height: 1.0, fontWeight: FontWeight.w800)),
            const SizedBox(height: 28),

            // ----- name -----
            _label(l, Words.fieldName),
            TextField(
              controller: _name,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              cursorColor: l.heroA,
              decoration: InputDecoration(
                hintText: Words.hintName,
                hintStyle: TextStyle(color: l.soft),
                filled: true,
                fillColor: l.card,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: l.heroA, width: 2)),
              ),
            ),
            if (_nameMissing)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(Words.nameMissing, style: const TextStyle(fontSize: 15, color: Look.flame)),
              ),
            const SizedBox(height: 28),

            // ----- tick or count -----
            _label(l, Words.fieldType),
            Wrap(spacing: 10, children: [
              ChoicePill(label: Words.typeTick, selected: !_isCount, onTap: () => setState(() => _isCount = false)),
              ChoicePill(label: Words.typeTally, selected: _isCount, onTap: () => setState(() => _isCount = true)),
            ]),
            if (_isCount) ...[
              const SizedBox(height: 16),
              _stepperRow(l, Words.goalPerDay, _target, 1, 99, (v) => setState(() => _target = v)),
            ],
            const SizedBox(height: 28),

            // ----- repeat -----
            _label(l, Words.fieldRepeat),
            Wrap(spacing: 10, runSpacing: 10, children: [
              ChoicePill(label: Words.repeatDaily, selected: _freq == Freq.daily, onTap: () => setState(() => _freq = Freq.daily)),
              ChoicePill(label: Words.repeatDays, selected: _freq == Freq.weekdays, onTap: () => setState(() => _freq = Freq.weekdays)),
              ChoicePill(label: Words.repeatPerWeek, selected: _freq == Freq.perWeek, onTap: () => setState(() => _freq = Freq.perWeek)),
            ]),
            if (_freq == Freq.weekdays) ...[
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (int i = 0; i < 7; i++) _dayButton(l, i),
              ]),
            ],
            if (_freq == Freq.perWeek) ...[
              const SizedBox(height: 16),
              _stepperRow(l, Words.timesPerWeekLabel, _perWeek, 1, 7, (v) => setState(() => _perWeek = v)),
            ],
            const SizedBox(height: 44),

            // ----- save -----
            GestureDetector(
              onTap: _save,
              child: Container(
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: l.heroGradient,
                  borderRadius: BorderRadius.circular(Config.cardRadius),
                  boxShadow: [BoxShadow(color: fade(l.heroA, 0.4), blurRadius: 24, offset: const Offset(0, 10))],
                ),
                child: const Text(Words.save,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Look.onHero)),
              ),
            ),
            if (editing)
              GestureDetector(
                onTap: _delete,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(Words.delete,
                        style: TextStyle(
                            fontSize: 18, color: l.soft, decoration: TextDecoration.underline)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
//  #HISTORY   streaks and dots for the last few weeks
// =====================================================================
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Habit> _habits = [];
  Map<int, Map<String, int>> _checkins = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final habits = await AppDatabase.instance.getHabits();
    final checkins = await AppDatabase.instance.getAllCheckins();
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _checkins = checkins;
    });
  }

  // Total completed days across all habits inside the shown window.
  int _totalCompletions() {
    final first = addDays(today(), -(Config.historyWeeks * 7 - 1));
    int total = 0;
    for (final h in _habits) {
      final data = _checkins[h.id] ?? {};
      for (int i = 0; i < Config.historyWeeks * 7; i++) {
        if ((data[dateKey(addDays(first, i))] ?? 0) >= h.target) total++;
      }
    }
    return total;
  }

  Widget _summary(Look l) {
    final n = _totalCompletions();
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: l.heroGradient,
        borderRadius: BorderRadius.circular(Config.heroRadius),
        boxShadow: [BoxShadow(color: fade(l.heroA, 0.4), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('$n',
            style: const TextStyle(fontSize: 64, height: 1.0, fontWeight: FontWeight.w800, color: Look.onHero)),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('${Words.historySummary(n)}\n${Words.historyWindow(Config.historyWeeks)}',
                style: TextStyle(fontSize: 17, height: 1.25, color: fade(Look.onHero, 0.85))),
          ),
        ),
      ]),
    );
  }

  Widget _entry(Look l, Habit h) {
    final data = _checkins[h.id] ?? {};
    final streak = calcStreak(h, data, today());
    final marker = Look.markerFor(h.id!);
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: l.card, borderRadius: BorderRadius.circular(Config.cardRadius)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: marker, borderRadius: BorderRadius.circular(6)),
              child: Text(h.name,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Look.onMarker)),
            ),
          ),
          const Spacer(),
          const Icon(Icons.local_fire_department_rounded, color: Look.flame, size: 26),
          const SizedBox(width: 2),
          Text('${streak.current}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        Text(Words.best(streak.best, streak.weekly), style: TextStyle(fontSize: 15, color: l.soft)),
        const SizedBox(height: 16),
        DotGrid(habit: h, checkins: data, marker: marker),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
          children: [
            const BackButtonRow(),
            const SizedBox(height: 20),
            const Text(Words.historyTitle,
                style: TextStyle(fontSize: 38, height: 1.0, fontWeight: FontWeight.w800)),
            const SizedBox(height: 24),
            if (_habits.isEmpty)
              Text(Words.emptyHistory, style: TextStyle(fontSize: 18, color: l.soft))
            else ...[
              _summary(l),
              for (final h in _habits) _entry(l, h),
            ],
          ],
        ),
      ),
    );
  }
}

// =====================================================================
//  #PARTS   small reusable pieces
// =====================================================================

// "< Back" at the top of the form and history screens.
class BackButtonRow extends StatelessWidget {
  const BackButtonRow({super.key});
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: () => Navigator.pop(context),
        behavior: HitTestBehavior.opaque,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.chevron_left_rounded, color: l.ink, size: 28),
          const Text(Words.back, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

// Small rounded button with an icon and a label (the History button).
class PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const PillButton({super.key, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: l.card, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: l.heroA),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

// A selectable option (Tick it off / Count it, Every day / ...).
class ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          gradient: selected ? l.heroGradient : null,
          color: selected ? null : l.card,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: selected ? Look.onHero : l.soft)),
      ),
    );
  }
}

// The round button you tap to finish a "tick it off" habit. It bounces when ticked.
class TickBox extends StatelessWidget {
  final bool done;
  final Color marker;
  final Color ink;
  final VoidCallback onTap;
  const TickBox({super.key, required this.done, required this.marker, required this.ink, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: AnimatedScale(
          scale: done ? 1.0 : 0.88,
          duration: const Duration(milliseconds: 450),
          curve: Curves.elasticOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 48, // EDIT: size of the tick circle
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? Look.onMarker : Colors.transparent,
              border: Border.all(color: done ? Look.onMarker : ink, width: 2.5),
            ),
            child: done ? Icon(Icons.check_rounded, size: 30, color: marker) : null,
          ),
        ),
      ),
    );
  }
}

// Small round + or - button (count habits).
class StepButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const StepButton({super.key, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 38, // EDIT: button size
          height: 38,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}

// "- 3 +" control used in the form.
class NumberStepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const NumberStepper({super.key, required this.value, required this.min, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final ink = Look.of(context).ink;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      StepButton(icon: Icons.remove_rounded, color: ink, onTap: () => onChanged(value > min ? value - 1 : value)),
      SizedBox(
        width: 44,
        child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      ),
      StepButton(icon: Icons.add_rounded, color: ink, onTap: () => onChanged(value < max ? value + 1 : value)),
    ]);
  }
}

// Count progress drawn as tally marks: four strokes and a slash make five.
// Marks you made are solid, marks still to go are faint.
class TallyMarks extends StatelessWidget {
  final int value, target;
  final Color color;
  const TallyMarks({super.key, required this.value, required this.target, required this.color});

  static const double markHeight = 26; // EDIT: height of each stroke
  static const double markGap = 9;     // EDIT: space between strokes
  static const double groupWidth = 4 * markGap + 16;

  @override
  Widget build(BuildContext context) {
    final marks = min(max(value, target), 40); // never draw more than 40
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: CustomPaint(
        size: Size((marks / 5).ceil() * groupWidth, markHeight + 4),
        painter: _TallyPainter(value, marks, color),
      ),
    );
  }
}

class _TallyPainter extends CustomPainter {
  final int value, marks;
  final Color color;
  _TallyPainter(this.value, this.marks, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < marks; i++) {
      final k = i % 5; // position inside its group of five
      final paint = Paint()
        ..color = i < value ? color : fade(color, 0.25)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final x0 = (i ~/ 5) * TallyMarks.groupWidth + 4;
      final wobble = ((i * 7) % 5 - 2) * 0.7; // tiny wobble = hand-drawn feel
      if (k < 4) {
        final x = x0 + k * TallyMarks.markGap;
        canvas.drawLine(Offset(x + wobble, 2), Offset(x - wobble, TallyMarks.markHeight + 2), paint);
      } else {
        canvas.drawLine(Offset(x0 - 5, TallyMarks.markHeight - 2),
            Offset(x0 + 3 * TallyMarks.markGap + 5, 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TallyPainter old) =>
      old.value != value || old.marks != marks || old.color != color;
}

// The progress ring in the hero card: one colored segment per habit.
// Count habits fill their segment gradually.
class RingPainter extends CustomPainter {
  final List<double> from, to; // progress (0 to 1) per habit: before and after
  final double t;              // animation position (0 to 1)
  final List<Color> colors;
  RingPainter({required this.from, required this.to, required this.t, required this.colors});

  static const double stroke = 16; // EDIT: ring thickness

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
        center: size.center(Offset.zero), radius: size.width / 2 - stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = fade(Look.onHero, 0.2);
    final n = to.length;
    if (n == 0) {
      canvas.drawArc(rect, 0, 2 * pi, false, track);
      return;
    }
    final gap = n == 1 ? 0.0 : 0.34;
    final seg = (2 * pi - gap * n) / n;
    for (int i = 0; i < n; i++) {
      final a0 = -pi / 2 + gap / 2 + i * (seg + gap);
      final f0 = i < from.length ? from[i] : 0.0;
      final f = f0 + (to[i] - f0) * t;
      canvas.drawArc(rect, a0, seg, false, track);
      if (f > 0.001) {
        canvas.drawArc(rect, a0, seg * f, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = colors[i]);
      }
    }
  }

  @override
  bool shouldRepaint(RingPainter old) => true;
}

// Dots for the last few weeks of one habit (used in History).
//   filled marker dot = done, empty ring = missed, tiny dot = not scheduled.
class DotGrid extends StatelessWidget {
  final Habit habit;
  final Map<String, int> checkins;
  final Color marker;
  const DotGrid({super.key, required this.habit, required this.checkins, required this.marker});

  static const double dot = 20; // EDIT: dot size

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final first = addDays(today(), -(Config.historyWeeks * 7 - 1));
    return Column(children: [
      for (int r = 0; r < Config.historyWeeks; r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (int i = 0; i < 7; i++) _dot(l, addDays(first, r * 7 + i)),
          ]),
        ),
    ]);
  }

  Widget _dot(Look l, DateTime d) {
    final active = isScheduled(habit, d) && !d.isBefore(parseKey(habit.createdAt));
    final done = (checkins[dateKey(d)] ?? 0) >= habit.target;
    if (!active) {
      return SizedBox(
        width: dot,
        height: dot,
        child: Center(
          child: Container(width: 5, height: 5, decoration: BoxDecoration(color: l.line, shape: BoxShape.circle)),
        ),
      );
    }
    return Container(
      width: dot,
      height: dot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? marker : Colors.transparent,
        border: Border.all(color: done ? marker : fade(l.soft, 0.6), width: 2),
      ),
    );
  }
}

// Confetti that bursts when every habit of the day is done.
// EDIT: change 70 for more/fewer pieces.
class _Bit {
  final double angle, speed, spin, size;
  final int colorIndex;
  _Bit(this.angle, this.speed, this.spin, this.size, this.colorIndex);
}

class ConfettiPainter extends CustomPainter {
  final double t; // 0 to 1
  ConfettiPainter(this.t);

  static final _rnd = Random(11);
  static final List<_Bit> _bits = List.generate(
    70,
    (i) => _Bit(_rnd.nextDouble() * 2 * pi, 0.35 + _rnd.nextDouble() * 0.9,
        _rnd.nextDouble() * pi * 4, 7 + _rnd.nextDouble() * 8, i % Look.markers.length),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final ox = size.width / 2;
    final oy = size.height * 0.30;
    final opacity = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
    for (final b in _bits) {
      final dx = cos(b.angle) * b.speed * t * size.width * 0.9;
      final dy = sin(b.angle) * b.speed * t * size.height * 0.45 + 0.85 * t * t * size.height;
      canvas.save();
      canvas.translate(ox + dx, oy + dy);
      canvas.rotate(b.spin * t);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * 0.5),
        Paint()..color = fade(Look.markers[b.colorIndex], opacity),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.t != t;
}