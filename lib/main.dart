// TALLY - habit tracker (Flutter + SQLite). Everything is in this file.
// Search for a tag to jump around: #SETTINGS #COLORS #WORDS #DATA #RULES
// #APP #SHELL #TODAY #HISTORY #FORM #PARTS #PIXELS. See GUIDE.md for how to change things.

import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// ---- #SETTINGS ----
class Config {
  static const appName = 'Tally';
  static const fontFamily = 'sans-serif';
  static const haptics = true;
  static const double blur = 18;     // glass blur strength
  static const double corner = 3;    // pixel corner size (0 = square corners)
  static const int historyWeeks = 8; // weeks in the History charts
  static const int sampleDays = 75;  // days of history the sample data creates
}

// ---- #COLORS ----
class Look {
  final Color bgA, bgB;             // background gradient
  final Color orbA, orbB, orbC;     // soft glow behind the glass
  final Color ink, soft;            // main text, quiet text
  final Color glass, edge;          // glass tint, panel outline
  final double glassA, glassB;      // glass opacity (top-left, bottom-right)
  final Color accent, onAccent;     // main accent and text on it
  final Color low, mid, high;       // calendar progress ramp

  const Look({
    required this.bgA, required this.bgB,
    required this.orbA, required this.orbB, required this.orbC,
    required this.ink, required this.soft,
    required this.glass, required this.edge,
    required this.glassA, required this.glassB,
    required this.accent, required this.onAccent,
    required this.low, required this.mid, required this.high,
  });

  static const dark = Look(
    bgA: Color(0xFF0A111F), bgB: Color(0xFF111C33),
    orbA: Color(0xFF2C8C9A), orbB: Color(0xFF6B5BB5), orbC: Color(0xFF9A7A45),
    ink: Color(0xFFE8EEF7), soft: Color(0xFF8D9AB3),
    glass: Color(0xFFFFFFFF), edge: Color(0x33FFFFFF),
    glassA: 0.14, glassB: 0.05,
    accent: Color(0xFF8FE0D0), onAccent: Color(0xFF0E1626),
    low: Color(0xFFC9808F), mid: Color(0xFFD9BE7C), high: Color(0xFF86D6B8),
  );

  static const light = Look(
    bgA: Color(0xFFE6EDF6), bgB: Color(0xFFF3EFF8),
    orbA: Color(0xFF8CC7D6), orbB: Color(0xFFB9A8E6), orbC: Color(0xFFEBCFA0),
    ink: Color(0xFF172033), soft: Color(0xFF5B6880),
    glass: Color(0xFFFFFFFF), edge: Color(0x30172033),
    glassA: 0.70, glassB: 0.35,
    accent: Color(0xFF2E8F86), onAccent: Color(0xFFFFFFFF),
    low: Color(0xFFD98C9B), mid: Color(0xFFE0B965), high: Color(0xFF4DB596),
  );

  // Habit colors: each habit takes the next one in the list.
  static const markers = [
    Color(0xFF7FD4C1), Color(0xFF9DB4FF), Color(0xFFF2B49B), Color(0xFFC6A8F2),
    Color(0xFFE6D58F), Color(0xFF92D69A), Color(0xFFF29BB5),
  ];
  static const onMarker = Color(0xFF0E1626);
  static const flame = Color(0xFFE9A55B);

  static Look of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
  static Color markerFor(int habitId) => markers[habitId % markers.length];

  Color ramp(double f) =>
      f < 0.5 ? Color.lerp(low, mid, f * 2)! : Color.lerp(mid, high, (f - 0.5) * 2)!;
}

Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

// ---- #WORDS ----
class Words {
  static const today = 'Today';
  static const history = 'History';
  static const newHabit = 'New habit';
  static const edit = 'Edit';
  static const addSample = 'Add sample data';
  static const clearData = 'Clear all data';
  static const switchTheme = 'Switch theme';
  static const clearTitle = 'Clear everything?';
  static const clearBody = 'All habits and history will be deleted.';
  static const clearYes = 'Clear';
  static const cancel = 'Cancel';
  static const emptyToday = 'Nothing is scheduled for this day.';
  static const emptyHistory = 'Add a habit, or some sample data, to see your charts.';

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

  static const summaryLabel = 'completion\nlast 30 days';
  static const weeklyTitle = 'Weekly rhythm';
  static const weekdayTitle = 'Strongest days';
  static const habitsTitle = 'Habits, last 30 days';
  static String stats(int done, int streak) =>
      '$done completed, best streak now $streak ${unit(streak, false)}';
  static String best(int n, bool weekly) => 'Best: $n ${unit(n, weekly)}';
  static String current(int n, bool weekly) => 'Now: $n ${unit(n, weekly)}';

  static const everyDay = 'Every day';
  static String timesAWeek(int n) => n == 1 ? 'Once a week' : '$n times a week';
  static String unit(int n, bool weekly) =>
      weekly ? (n == 1 ? 'week' : 'weeks') : (n == 1 ? 'day' : 'days');

  static const daysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const daysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const daysLetter = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const monthsLong = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  static String dateTitle(DateTime d) => '${daysLong[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
}

// ---- #DATA ----
enum Freq { daily, weekdays, perWeek }

class Habit {
  final int? id;
  final String name;
  final bool isCount;     // false = tick it off, true = count it
  final int target;       // counts needed to be done (1 for ticks)
  final Freq freq;
  final int weekdays;     // chosen days as bits: Mon=1, Tue=2, Wed=4 ...
  final int perWeek;
  final String createdAt; // yyyy-MM-dd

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

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'tally.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, v) async {
        await db.execute('''CREATE TABLE habits(
          id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, is_count INTEGER NOT NULL,
          target INTEGER NOT NULL, freq INTEGER NOT NULL, weekdays INTEGER NOT NULL,
          per_week INTEGER NOT NULL, created_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE checkins(
          habit_id INTEGER NOT NULL, day TEXT NOT NULL, value INTEGER NOT NULL,
          PRIMARY KEY (habit_id, day))''');
        await db.execute('CREATE TABLE settings(name TEXT PRIMARY KEY, val TEXT NOT NULL)');
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('CREATE TABLE IF NOT EXISTS settings(name TEXT PRIMARY KEY, val TEXT NOT NULL)');
        }
      },
    );
  }

  Future<List<Habit>> getHabits() async {
    final db = await _database;
    return (await db.query('habits', orderBy: 'id')).map(Habit.fromMap).toList();
  }

  Future<int> insertHabit(Habit h) async {
    final db = await _database;
    return db.insert('habits', h.toMap());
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

  Future<void> clearAll() async {
    final db = await _database;
    await db.delete('checkins');
    await db.delete('habits');
    await db.delete('sqlite_sequence', where: "name = 'habits'");
  }

  // { habitId: { 'yyyy-MM-dd': value } }
  Future<Map<int, Map<String, int>>> getAllCheckins() async {
    final db = await _database;
    final result = <int, Map<String, int>>{};
    for (final r in await db.query('checkins')) {
      result.putIfAbsent(r['habit_id'] as int, () => {})[r['day'] as String] = r['value'] as int;
    }
    return result;
  }

  Future<void> setValue(int habitId, String day, int value) async {
    final db = await _database;
    if (value <= 0) {
      await db.delete('checkins', where: 'habit_id = ? AND day = ?', whereArgs: [habitId, day]);
    } else {
      await db.insert('checkins', {'habit_id': habitId, 'day': day, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> setValues(int habitId, Map<String, int> values) async {
    final db = await _database;
    final batch = db.batch();
    values.forEach((day, v) => batch.insert('checkins', {'habit_id': habitId, 'day': day, 'value': v},
        conflictAlgorithm: ConflictAlgorithm.replace));
    await batch.commit(noResult: true);
  }

  Future<String?> getSetting(String name) async {
    final db = await _database;
    final rows = await db.query('settings', where: 'name = ?', whereArgs: [name]);
    return rows.isEmpty ? null : rows.first['val'] as String;
  }

  Future<void> setSetting(String name, String val) async {
    final db = await _database;
    await db.insert('settings', {'name': name, 'val': val}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

// ---- #RULES ----
String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseKey(String k) {
  final s = k.split('-');
  return DateTime(int.parse(s[0]), int.parse(s[1]), int.parse(s[2]));
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

bool isScheduled(Habit h, DateTime d) {
  if (h.freq == Freq.weekdays) return ((h.weekdays >> (d.weekday - 1)) & 1) == 1;
  return true;
}

String scheduleLabel(Habit h) {
  if (h.freq == Freq.daily) return Words.everyDay;
  if (h.freq == Freq.perWeek) return Words.timesAWeek(h.perWeek);
  return [for (int i = 0; i < 7; i++) if (((h.weekdays >> i) & 1) == 1) Words.daysShort[i]].join(', ');
}

class Streak {
  final int current, best;
  final bool weekly;
  const Streak(this.current, this.best, this.weekly);
}

// EDIT: streak rules live here. Today never breaks a streak.
Streak calcStreak(Habit h, Map<String, int> checkins, DateTime now) {
  bool done(DateTime d) => (checkins[dateKey(d)] ?? 0) >= h.target;
  final start = parseKey(h.createdAt);
  int run = 0, best = 0;

  if (h.freq == Freq.perWeek) {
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

// Average progress (0 to 1) of all habits that apply on a day. Null = nothing applied.
// Times-a-week habits only count on days you actually did them.
double? dayProgress(List<Habit> habits, Map<int, Map<String, int>> all, DateTime d) {
  double sum = 0;
  int n = 0;
  for (final h in habits) {
    if (d.isBefore(parseKey(h.createdAt)) || !isScheduled(h, d)) continue;
    final v = all[h.id]?[dateKey(d)] ?? 0;
    if (h.freq == Freq.perWeek && v == 0) continue;
    n++;
    sum += min(1.0, v / h.target);
  }
  return n == 0 ? null : sum / n;
}

// Completion rate (0 to 1) of one habit over the last `days` days.
double habitRate(Habit h, Map<String, int> data, int days) {
  final created = parseKey(h.createdAt);
  int n = 0;
  double sum = 0;
  for (int i = 0; i < days; i++) {
    final d = addDays(today(), -i);
    if (d.isBefore(created)) continue;
    final v = data[dateKey(d)] ?? 0;
    if (h.freq == Freq.perWeek) {
      if (v >= h.target) sum++;
    } else if (isScheduled(h, d)) {
      n++;
      sum += min(1.0, v / h.target);
    }
  }
  if (h.freq == Freq.perWeek) return min(1.0, sum / (h.perWeek * days / 7));
  return n == 0 ? 0 : sum / n;
}

// Sample data
class _Sample {
  final String name;
  final bool isCount;
  final int target;
  final Freq freq;
  final int weekdays, perWeek;
  final double rate; // chance of doing it on a given day
  const _Sample(this.name, this.isCount, this.target, this.freq, this.weekdays, this.perWeek, this.rate);
}

// EDIT: add your own sample habits here.
const _samples = [
  _Sample('Drink water', true, 8, Freq.daily, 127, 3, 0.70),
  _Sample('Read', false, 1, Freq.daily, 127, 3, 0.60),
  _Sample('Meditate', false, 1, Freq.daily, 127, 3, 0.50),
  _Sample('Stretch', true, 3, Freq.daily, 127, 3, 0.60),
  _Sample('Workout', false, 1, Freq.weekdays, 21, 3, 0.75),
  _Sample('Journal', false, 1, Freq.daily, 127, 3, 0.55),
  _Sample('Guitar', false, 1, Freq.perWeek, 127, 4, 0.60),
  _Sample('Early sleep', false, 1, Freq.daily, 127, 3, 0.65),
  _Sample('No sugar', false, 1, Freq.daily, 127, 3, 0.45),
  _Sample('Study', true, 2, Freq.daily, 127, 3, 0.60),
];

Future<void> addSampleData() async {
  final db = AppDatabase.instance;
  final rnd = Random();
  final existing = (await db.getHabits()).map((h) => h.name).toSet();
  var pool = _samples.where((s) => !existing.contains(s.name)).toList();
  if (pool.isEmpty) pool = [..._samples];
  pool.shuffle(rnd);
  final start = addDays(today(), -Config.sampleDays);

  for (final s in pool.take(4)) {
    final habit = Habit(
      name: s.name, isCount: s.isCount, target: s.target, freq: s.freq,
      weekdays: s.weekdays, perWeek: s.perWeek, createdAt: dateKey(start),
    );
    final id = await db.insertHabit(habit);
    final values = <String, int>{};
    for (var d = start; !d.isAfter(today()); d = addDays(d, 1)) {
      if (!isScheduled(habit, d)) continue;
      final chance = s.freq == Freq.perWeek ? s.rate * s.perWeek / 7 : s.rate;
      if (rnd.nextDouble() > chance) continue;
      values[dateKey(d)] = s.isCount
          ? (rnd.nextDouble() < 0.75 ? s.target : 1 + rnd.nextInt(s.target))
          : 1;
    }
    await db.setValues(id, values);
  }
}

// ---- #APP ----
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.dark);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final saved = await AppDatabase.instance.getSetting('theme');
  if (saved == 'light') themeMode.value = ThemeMode.light;
  runApp(const TallyApp());
}

class TallyApp extends StatelessWidget {
  const TallyApp({super.key});

  ThemeData _theme(Brightness b) {
    final l = b == Brightness.dark ? Look.dark : Look.light;
    final base = ThemeData(brightness: b, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      colorScheme: base.colorScheme.copyWith(primary: l.accent, surface: l.bgB, onSurface: l.ink),
      textTheme: base.textTheme.apply(
          fontFamily: Config.fontFamily, bodyColor: l.ink, displayColor: l.ink),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: Config.appName,
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: mode,
        home: const Shell(),
      ),
    );
  }
}

// ---- #SHELL ---- top bar, the two tabs, bottom navigation, shared data
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _db = AppDatabase.instance;
  List<Habit> _habits = [];
  Map<int, Map<String, int>> _checkins = {};
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final habits = await _db.getHabits();
    final checkins = await _db.getAllCheckins();
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _checkins = checkins;
    });
  }

  Future<void> _setValue(Habit h, DateTime day, int value) async {
    final key = dateKey(day);
    final map = _checkins.putIfAbsent(h.id!, () => {});
    if (value <= 0) {
      map.remove(key);
    } else {
      map[key] = value;
    }
    setState(() {});
    if (Config.haptics) HapticFeedback.lightImpact();
    await _db.setValue(h.id!, key, value);
  }

  Future<void> _openForm([Habit? habit]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => HabitFormScreen(habit: habit)));
    _load();
  }

  Future<void> _sample() async {
    await addSampleData();
    await _load();
  }

  Future<void> _clear() async {
    if (!await confirm(context, Words.clearTitle, Words.clearBody, Words.clearYes)) return;
    await _db.clearAll();
    await _load();
  }

  void _toggleTheme() {
    final toLight = themeMode.value != ThemeMode.light;
    themeMode.value = toLight ? ThemeMode.light : ThemeMode.dark;
    _db.setSetting('theme', toLight ? 'light' : 'dark');
  }

  Widget _navItem(Look l, int i, List<String> icon, String label) {
    final on = _tab == i;
    final c = on ? l.accent : l.soft;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tab = i),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PixelIcon(icon, px: 3, color: c),
          const SizedBox(height: 5),
          Text(label, style: TextStyle(fontSize: 12, letterSpacing: 0.5, color: c)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AppBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: Row(children: [
                Text(Config.appName,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w300, letterSpacing: 3)),
                const Spacer(),
                GlassButton(icon: Px.dice, tip: Words.addSample, size: 40, onTap: _sample),
                const SizedBox(width: 8),
                GlassButton(icon: Px.trash, tip: Words.clearData, size: 40, onTap: _clear),
                const SizedBox(width: 8),
                GlassButton(icon: dark ? Px.sun : Px.moon, tip: Words.switchTheme, size: 40, onTap: _toggleTheme),
              ]),
            ),
            Expanded(
              child: IndexedStack(index: _tab, children: [
                TodayTab(
                  habits: _habits,
                  checkins: _checkins,
                  onValue: _setValue,
                  onEdit: _openForm,
                  onAdd: () => _openForm(),
                ),
                HistoryTab(habits: _habits, checkins: _checkins),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Glass(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(children: [
                  _navItem(l, 0, Px.today, Words.today),
                  _navItem(l, 1, Px.bars, Words.history),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---- #TODAY ---- calendar on top, swipeable habit cards below
class TodayTab extends StatefulWidget {
  final List<Habit> habits;
  final Map<int, Map<String, int>> checkins;
  final void Function(Habit, DateTime, int) onValue;
  final void Function(Habit) onEdit;
  final VoidCallback onAdd;

  const TodayTab({
    super.key,
    required this.habits,
    required this.checkins,
    required this.onValue,
    required this.onEdit,
    required this.onAdd,
  });

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  DateTime _selected = today();
  DateTime _month = DateTime(today().year, today().month);
  bool _expanded = true;
  int _page = 0;
  final _pager = PageController(viewportFraction: 0.88);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  List<Habit> get _shown => widget.habits
      .where((h) => isScheduled(h, _selected) && !_selected.isBefore(parseKey(h.createdAt)))
      .toList();

  int _valueOf(Habit h) => widget.checkins[h.id]?[dateKey(_selected)] ?? 0;

  void _select(DateTime d) {
    setState(() {
      _selected = d;
      _month = DateTime(d.year, d.month);
      _page = 0;
    });
    if (_pager.hasClients) _pager.jumpToPage(0);
  }

  void _shift(int dir) {
    if (_expanded) {
      setState(() => _month = DateTime(_month.year, _month.month + dir));
    } else {
      _select(addDays(_selected, 7 * dir));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final shown = _shown;
    final doneCount = shown.where((h) => _valueOf(h) >= h.target).length;
    final count = shown.length + 1;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: CalendarPanel(
          month: _month,
          selected: _selected,
          expanded: _expanded,
          progressOf: (d) => dayProgress(widget.habits, widget.checkins, d),
          onSelect: _select,
          onShift: _shift,
          onToggle: () => setState(() => _expanded = !_expanded),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 14, 28, 6),
        child: Row(children: [
          Expanded(
            child: Text(Words.dateTitle(_selected),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
          ),
          PixelText('$doneCount/${shown.length}', px: 3.5, color: l.accent),
        ]),
      ),
      Expanded(
        child: PageView.builder(
          controller: _pager,
          itemCount: count,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: i == shown.length
                ? AddCard(onTap: widget.onAdd)
                : HabitCard(
                    habit: shown[i],
                    value: _valueOf(shown[i]),
                    streak: calcStreak(shown[i], widget.checkins[shown[i].id] ?? {}, today()),
                    onValue: (v) => widget.onValue(shown[i], _selected, v),
                    onEdit: () => widget.onEdit(shown[i]),
                  ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (int i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _page ? 16 : 6,
              height: 6,
              color: i == _page ? l.ink : fade(l.ink, 0.25),
            ),
        ]),
      ),
    ]);
  }
}

// Month grid (or a single week). Each day is tinted by that day's progress.
class CalendarPanel extends StatelessWidget {
  final DateTime month, selected;
  final bool expanded;
  final double? Function(DateTime) progressOf;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onShift;
  final VoidCallback onToggle;

  const CalendarPanel({
    super.key,
    required this.month,
    required this.selected,
    required this.expanded,
    required this.progressOf,
    required this.onSelect,
    required this.onShift,
    required this.onToggle,
  });

  Widget _cell(Look l, DateTime d) {
    if (expanded && d.month != month.month) return const SizedBox(height: 38);
    final now = today();
    final future = d.isAfter(now);
    final prog = future ? null : progressOf(d);
    final sel = d == selected;
    final isToday = d == now;
    final fill = prog == null ? Colors.transparent : fade(l.ramp(prog), 0.22 + 0.58 * prog);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelect(d),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: SizedBox(
          height: 34,
          child: PixelBox(
            color: fill,
            border: sel ? l.ink : (isToday ? l.accent : Colors.transparent),
            borderWidth: sel ? 2 : 1.5,
            step: 2,
            child: Center(
              child: Text('${d.day}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: sel || isToday ? FontWeight.w700 : FontWeight.w400,
                      color: future ? fade(l.ink, 0.4) : l.ink)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final last = DateTime(month.year, month.month + 1, 0);
    final starts = <DateTime>[];
    if (expanded) {
      var w = addDays(month, -(month.weekday - 1));
      while (!w.isAfter(last)) {
        starts.add(w);
        w = addDays(w, 7);
      }
    } else {
      starts.add(addDays(selected, -(selected.weekday - 1)));
    }

    return Glass(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: Column(children: [
        Row(children: [
          GlassButton(icon: Px.left, size: 34, onTap: () => onShift(-1)),
          Expanded(
            child: Center(
              child: Text('${Words.monthsLong[month.month - 1]} ${month.year}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w300, letterSpacing: 0.5)),
            ),
          ),
          GlassButton(icon: Px.right, size: 34, onTap: () => onShift(1)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final s in Words.daysLetter)
            Expanded(child: Center(child: Text(s, style: TextStyle(fontSize: 12, color: l.soft)))),
        ]),
        const SizedBox(height: 2),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.topCenter,
          child: Column(children: [
            for (final w in starts)
              Row(children: [for (int i = 0; i < 7; i++) Expanded(child: _cell(l, addDays(w, i)))]),
          ]),
        ),
        GestureDetector(
          onTap: onToggle,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 40),
            child: PixelIcon(expanded ? Px.up : Px.down, px: 2.5, color: l.soft),
          ),
        ),
      ]),
    );
  }
}

// One big swipeable habit card.
class HabitCard extends StatelessWidget {
  final Habit habit;
  final int value;
  final Streak streak;
  final ValueChanged<int> onValue;
  final VoidCallback onEdit;

  const HabitCard({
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
    final frac = min(1.0, value / habit.target);
    final done = frac >= 1;

    final control = habit.isCount
        ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            GlassButton(icon: Px.minus, size: 56, onTap: () => onValue(max(0, value - 1))),
            const SizedBox(width: 22),
            PixelText('$value/${habit.target}', px: 5, color: done ? marker : l.ink),
            const SizedBox(width: 22),
            GlassButton(icon: Px.plus, size: 56, onTap: () => onValue(value + 1)),
          ])
        : BigTick(done: done, marker: marker, onTap: () => onValue(done ? 0 : 1));

    return Glass(
      tint: marker,
      edge: done ? fade(marker, 0.75) : null,
      padding: const EdgeInsets.all(22),
      child: LayoutBuilder(
        builder: (_, c) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: c.maxWidth,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 10, height: 10, color: marker),
                const SizedBox(width: 10),
                Expanded(child: Text(scheduleLabel(habit), style: TextStyle(fontSize: 15, color: l.soft))),
                PixelIcon(Px.flame, px: 3, color: streak.current > 0 ? Look.flame : fade(l.ink, 0.25)),
                const SizedBox(width: 8),
                PixelText('${streak.current}', px: 3.5, color: l.ink),
              ]),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: onEdit,
                child: Text(habit.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w300)),
              ),
              const SizedBox(height: 20),
              SizedBox(height: 116, child: Center(child: control)),
              const SizedBox(height: 20),
              PixelBar(value: frac, color: marker, blocks: 16, height: 14),
              const SizedBox(height: 12),
              Row(children: [
                Text(Words.best(streak.best, streak.weekly), style: TextStyle(fontSize: 14, color: l.soft)),
                const Spacer(),
                GestureDetector(
                  onTap: onEdit,
                  behavior: HitTestBehavior.opaque,
                  child: Text(Words.edit,
                      style: TextStyle(fontSize: 14, color: l.soft, decoration: TextDecoration.underline)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class AddCard extends StatelessWidget {
  final VoidCallback onTap;
  const AddCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Glass(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            PixelIcon(Px.plus, px: 8, color: l.soft),
            const SizedBox(height: 16),
            Text(Words.newHabit, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w300, color: l.soft)),
          ]),
        ),
      ),
    );
  }
}

// The large tap target for "tick it off" habits.
class BigTick extends StatelessWidget {
  final bool done;
  final Color marker;
  final VoidCallback onTap;
  const BigTick({super.key, required this.done, required this.marker, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: done ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 400),
        curve: Curves.elasticOut,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: done ? marker : fade(l.ink, 0.07)),
          duration: const Duration(milliseconds: 250),
          builder: (_, c, __) => SizedBox(
            width: 112,
            height: 112,
            child: PixelBox(
              color: c ?? Colors.transparent,
              border: done ? marker : l.edge,
              step: 6,
              child: Center(
                child: PixelIcon(Px.check, px: 9, color: done ? Look.onMarker : fade(l.ink, 0.22)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- #HISTORY ---- charts
class HistoryTab extends StatelessWidget {
  final List<Habit> habits;
  final Map<int, Map<String, int>> checkins;
  const HistoryTab({super.key, required this.habits, required this.checkins});

  double? _avg(Iterable<DateTime> days) {
    double sum = 0;
    int n = 0;
    for (final d in days) {
      if (d.isAfter(today())) continue;
      final v = dayProgress(habits, checkins, d);
      if (v != null) {
        sum += v;
        n++;
      }
    }
    return n == 0 ? null : sum / n;
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    if (habits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Glass(
          padding: const EdgeInsets.all(26),
          child: Text(Words.emptyHistory, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w300, color: l.soft)),
        ),
      );
    }

    final monday = addDays(today(), -(today().weekday - 1));
    final weekStarts = [for (int w = Config.historyWeeks - 1; w >= 0; w--) addDays(monday, -7 * w)];
    final weekly = [for (final ws in weekStarts) _avg([for (int i = 0; i < 7; i++) addDays(ws, i)])];
    final byDay = [
      for (int wd = 0; wd < 7; wd++) _avg([for (final ws in weekStarts) addDays(ws, wd)])
    ];
    final overall = _avg([for (int i = 29; i >= 0; i--) addDays(today(), -i)]) ?? 0;

    int completed = 0;
    int bestNow = 0;
    for (final h in habits) {
      final data = checkins[h.id] ?? {};
      for (int i = 0; i < 30; i++) {
        if ((data[dateKey(addDays(today(), -i))] ?? 0) >= h.target) completed++;
      }
      final s = calcStreak(h, data, today());
      if (!s.weekly) bestNow = max(bestNow, s.current);
    }

    var strongest = 0;
    for (int i = 1; i < 7; i++) {
      if ((byDay[i] ?? 0) > (byDay[strongest] ?? 0)) strongest = i;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        Glass(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              PixelText('${(overall * 100).round()}%', px: 8, color: l.accent),
              const SizedBox(width: 20),
              Expanded(child: Text(Words.summaryLabel, style: TextStyle(fontSize: 16, height: 1.3, color: l.soft))),
            ]),
            const SizedBox(height: 14),
            Text(Words.stats(completed, bestNow), style: TextStyle(fontSize: 14, color: l.soft)),
          ]),
        ),
        const SizedBox(height: 14),
        ChartPanel(
          title: Words.weeklyTitle,
          values: weekly,
          labels: [for (final ws in weekStarts) '${ws.day}\n${Words.months[ws.month - 1]}'],
        ),
        const SizedBox(height: 14),
        ChartPanel(
          title: Words.weekdayTitle,
          values: byDay,
          labels: Words.daysLetter,
          highlight: strongest,
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Text(Words.habitsTitle, style: TextStyle(fontSize: 14, color: l.soft)),
        ),
        for (final h in habits) ...[
          _habitRow(l, h),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _habitRow(Look l, Habit h) {
    final data = checkins[h.id] ?? {};
    final rate = habitRate(h, data, 30);
    final streak = calcStreak(h, data, today());
    final marker = Look.markerFor(h.id!);
    return Glass(
      tint: marker,
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 10, height: 10, color: marker),
          const SizedBox(width: 10),
          Expanded(child: Text(h.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w300))),
          PixelText('${(rate * 100).round()}%', px: 3, color: l.ink),
        ]),
        const SizedBox(height: 12),
        PixelBar(value: rate, color: marker, blocks: 24, height: 10),
        const SizedBox(height: 10),
        Row(children: [
          Text(Words.current(streak.current, streak.weekly), style: TextStyle(fontSize: 13, color: l.soft)),
          const Spacer(),
          Text(Words.best(streak.best, streak.weekly), style: TextStyle(fontSize: 13, color: l.soft)),
        ]),
      ]),
    );
  }
}

class ChartPanel extends StatelessWidget {
  final String title;
  final List<double?> values;
  final List<String> labels;
  final int? highlight;
  const ChartPanel({super.key, required this.title, required this.values, required this.labels, this.highlight});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Glass(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 14, color: l.soft)),
        const SizedBox(height: 14),
        SizedBox(
          height: 130,
          child: CustomPaint(painter: _ColumnsPainter(values, l.accent, fade(l.ink, 0.07), highlight)),
        ),
        const SizedBox(height: 8),
        Row(children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Text(labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: i == highlight ? FontWeight.w800 : FontWeight.w400,
                      color: i == highlight ? l.accent : l.soft)),
            ),
        ]),
      ]),
    );
  }
}

// Bar chart made of small blocks: ten blocks per column.
class _ColumnsPainter extends CustomPainter {
  final List<double?> values;
  final Color accent, empty;
  final int? highlight;
  _ColumnsPainter(this.values, this.accent, this.empty, this.highlight);

  @override
  void paint(Canvas canvas, Size size) {
    const rows = 10;
    const gap = 3.0;
    final colW = size.width / values.length;
    final bh = (size.height - gap * (rows - 1)) / rows;
    for (int c = 0; c < values.length; c++) {
      final filled = ((values[c] ?? 0) * rows).round();
      final x = c * colW + 4;
      for (int r = 0; r < rows; r++) {
        final y = size.height - (r + 1) * bh - r * gap;
        final base = Color.lerp(fade(accent, 0.35), accent, r / (rows - 1))!;
        final color = r < filled ? (c == highlight ? accent : base) : empty;
        canvas.drawRect(Rect.fromLTWH(x, y, colW - 8, bh), Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) => true;
}

// ---- #FORM ---- add or edit a habit
class HabitFormScreen extends StatefulWidget {
  final Habit? habit;
  const HabitFormScreen({super.key, this.habit});
  @override
  State<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends State<HabitFormScreen> {
  late final TextEditingController _name;
  late bool _isCount;
  late int _target;
  late Freq _freq;
  late int _weekdays;
  late int _perWeek;
  bool _nameMissing = false;

  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    // EDIT: the values after ?? are the defaults for a new habit
    _name = TextEditingController(text: h?.name ?? '');
    _isCount = h?.isCount ?? false;
    _target = (h != null && h.isCount) ? h.target : 3;
    _freq = h?.freq ?? Freq.daily;
    _weekdays = h?.weekdays ?? 31;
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
      weekdays: _weekdays == 0 ? 127 : _weekdays,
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
    if (!await confirm(context, Words.deleteTitle, Words.deleteBody, Words.delete)) return;
    await AppDatabase.instance.deleteHabit(widget.habit!.id!);
    if (mounted) Navigator.pop(context);
  }

  Widget _label(Look l, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: TextStyle(fontSize: 15, color: l.soft)),
      );

  Widget _stepper(Look l, String label, int value, int min, int max, ValueChanged<int> onChanged) {
    return Row(children: [
      Text(label, style: TextStyle(fontSize: 17, color: l.soft)),
      const Spacer(),
      GlassButton(icon: Px.minus, size: 44, onTap: () => onChanged(value > min ? value - 1 : value)),
      SizedBox(width: 56, child: Center(child: PixelText('$value', px: 4, color: l.ink))),
      GlassButton(icon: Px.plus, size: 44, onTap: () => onChanged(value < max ? value + 1 : value)),
    ]);
  }

  Widget _dayButton(Look l, int i) {
    final on = ((_weekdays >> i) & 1) == 1;
    return GestureDetector(
      onTap: () => setState(() => _weekdays ^= (1 << i)),
      child: SizedBox(
        width: 40,
        height: 40,
        child: PixelBox(
          color: on ? fade(l.accent, 0.3) : fade(l.ink, 0.06),
          border: on ? l.accent : l.edge,
          step: 2,
          child: Center(
            child: Text(Words.daysLetter[i],
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? l.accent : l.soft)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final editing = widget.habit != null;

    return AppBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              Row(children: [
                GlassButton(icon: Px.left, size: 44, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 16),
                Text(editing ? Words.editHabitTitle : Words.newHabitTitle,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w300)),
              ]),
              const SizedBox(height: 28),

              _label(l, Words.fieldName),
              Glass(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: TextField(
                  controller: _name,
                  cursorColor: l.accent,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w300),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: Words.hintName,
                    hintStyle: TextStyle(color: l.soft),
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                ),
              ),
              if (_nameMissing)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(Words.nameMissing, style: const TextStyle(fontSize: 14, color: Look.flame)),
                ),
              const SizedBox(height: 28),

              _label(l, Words.fieldType),
              Wrap(spacing: 10, children: [
                ChoicePill(label: Words.typeTick, selected: !_isCount, onTap: () => setState(() => _isCount = false)),
                ChoicePill(label: Words.typeTally, selected: _isCount, onTap: () => setState(() => _isCount = true)),
              ]),
              if (_isCount) ...[
                const SizedBox(height: 16),
                _stepper(l, Words.goalPerDay, _target, 1, 99, (v) => setState(() => _target = v)),
              ],
              const SizedBox(height: 28),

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
                _stepper(l, Words.timesPerWeekLabel, _perWeek, 1, 7, (v) => setState(() => _perWeek = v)),
              ],
              const SizedBox(height: 40),

              GestureDetector(
                onTap: _save,
                child: SizedBox(
                  height: 60,
                  child: PixelBox(
                    color: l.accent,
                    step: 4,
                    child: Center(
                      child: Text(Words.save,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: l.onAccent)),
                    ),
                  ),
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
                          style: TextStyle(fontSize: 16, color: l.soft, decoration: TextDecoration.underline)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- #PARTS ---- shared building blocks

// Soft gradient with a few blurred glows and a faint dot grid.
class AppBackdrop extends StatelessWidget {
  final Widget child;
  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      CustomPaint(painter: _BackdropPainter(Look.of(context))),
      child,
    ]);
  }
}

class _BackdropPainter extends CustomPainter {
  final Look l;
  _BackdropPainter(this.l);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.bgA, l.bgB]).createShader(rect),
    );
    void orb(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = RadialGradient(colors: [fade(color, 0.45), fade(color, 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    orb(Offset(size.width * 0.1, size.height * 0.12), size.width * 0.75, l.orbA);
    orb(Offset(size.width * 0.95, size.height * 0.5), size.width * 0.8, l.orbB);
    orb(Offset(size.width * 0.2, size.height * 0.98), size.width * 0.8, l.orbC);

    final dot = Paint()..color = fade(l.ink, 0.05);
    for (double y = 8; y < size.height; y += 18) {
      for (double x = 8; x < size.width; x += 18) {
        canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.l != l;
}

// Frosted glass panel with pixel-notched corners.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? tint, edge;
  const Glass({super.key, required this.child, this.padding = EdgeInsets.zero, this.tint, this.edge});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final base = tint ?? l.glass;
    final a = tint == null ? l.glassA : l.glassA + 0.08;
    final b = tint == null ? l.glassB : l.glassB * 0.6;
    return CustomPaint(
      foregroundPainter: _PixelPainter(Colors.transparent, edge ?? l.edge, 1.5, Config.corner),
      child: ClipPath(
        clipper: _PixelClipper(Config.corner),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: Config.blur, sigmaY: Config.blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [fade(base, a), fade(base, b)],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

Path pixelPath(Size s, double step) {
  final w = s.width, h = s.height;
  final k = min(step, min(w, h) / 4);
  if (k <= 0) return Path()..addRect(Offset.zero & s);
  return Path()
    ..moveTo(2 * k, 0)
    ..lineTo(w - 2 * k, 0)
    ..lineTo(w - 2 * k, k)
    ..lineTo(w - k, k)
    ..lineTo(w - k, 2 * k)
    ..lineTo(w, 2 * k)
    ..lineTo(w, h - 2 * k)
    ..lineTo(w - k, h - 2 * k)
    ..lineTo(w - k, h - k)
    ..lineTo(w - 2 * k, h - k)
    ..lineTo(w - 2 * k, h)
    ..lineTo(2 * k, h)
    ..lineTo(2 * k, h - k)
    ..lineTo(k, h - k)
    ..lineTo(k, h - 2 * k)
    ..lineTo(0, h - 2 * k)
    ..lineTo(0, 2 * k)
    ..lineTo(k, 2 * k)
    ..lineTo(k, k)
    ..lineTo(2 * k, k)
    ..close();
}

class _PixelClipper extends CustomClipper<Path> {
  final double step;
  _PixelClipper(this.step);
  @override
  Path getClip(Size size) => pixelPath(size, step);
  @override
  bool shouldReclip(_PixelClipper old) => old.step != step;
}

class _PixelPainter extends CustomPainter {
  final Color fill;
  final Color? border;
  final double borderWidth, step;
  _PixelPainter(this.fill, this.border, this.borderWidth, this.step);

  @override
  void paint(Canvas canvas, Size size) {
    final path = pixelPath(size, step);
    if (fill.alpha > 0) canvas.drawPath(path, Paint()..color = fill);
    if (border != null && border!.alpha > 0) {
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = borderWidth
            ..color = border!);
    }
  }

  @override
  bool shouldRepaint(_PixelPainter old) =>
      old.fill != fill || old.border != border || old.borderWidth != borderWidth || old.step != step;
}

// Flat filled box with pixel-notched corners (used for small controls and calendar days).
class PixelBox extends StatelessWidget {
  final Widget? child;
  final Color color;
  final Color? border;
  final double borderWidth, step;
  const PixelBox({super.key, this.child, required this.color, this.border, this.borderWidth = 1.5, this.step = 3});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PixelPainter(color, border, borderWidth, step), child: child);
}

class GlassButton extends StatelessWidget {
  final List<String> icon;
  final VoidCallback onTap;
  final double size;
  final String? tip;
  const GlassButton({super.key, required this.icon, required this.onTap, this.size = 44, this.tip});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final button = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: size,
        child: PixelBox(
          color: fade(l.ink, 0.07),
          border: l.edge,
          step: 2,
          child: Center(child: PixelIcon(icon, px: size >= 48 ? 3.5 : 2.5, color: l.ink)),
        ),
      ),
    );
    return tip == null ? button : Tooltip(message: tip!, child: button);
  }
}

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
      child: PixelBox(
        color: selected ? fade(l.accent, 0.28) : fade(l.ink, 0.06),
        border: selected ? l.accent : l.edge,
        step: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(label,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? l.accent : l.soft)),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String body, String yes) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final l = Look.of(ctx);
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Glass(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
            const SizedBox(height: 10),
            Text(body, style: TextStyle(fontSize: 16, color: l.soft)),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, false),
                  child: SizedBox(
                    height: 48,
                    child: PixelBox(
                      color: fade(l.ink, 0.07),
                      border: l.edge,
                      step: 3,
                      child: Center(child: Text(Words.cancel, style: const TextStyle(fontSize: 16))),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, true),
                  child: SizedBox(
                    height: 48,
                    child: PixelBox(
                      color: l.accent,
                      step: 3,
                      child: Center(
                        child: Text(yes, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: l.onAccent)),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      );
    },
  );
  return result ?? false;
}

// Progress as a row of small square blocks.
class PixelBar extends StatelessWidget {
  final double value;
  final Color color;
  final int blocks;
  final double height;
  const PixelBar({super.key, required this.value, required this.color, required this.blocks, required this.height});

  @override
  Widget build(BuildContext context) {
    final track = fade(Look.of(context).ink, 0.10);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.clamp(0.0, 1.0).toDouble()),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (_, f, __) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _BarPainter(f, color, track, blocks)),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final double f;
  final Color color, track;
  final int blocks;
  _BarPainter(this.f, this.color, this.track, this.blocks);

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 3.0;
    final bw = (size.width - gap * (blocks - 1)) / blocks;
    for (int i = 0; i < blocks; i++) {
      final rect = Rect.fromLTWH(i * (bw + gap), 0, bw, size.height);
      canvas.drawRect(rect, Paint()..color = track);
      final a = (f * blocks - i).clamp(0.0, 1.0).toDouble();
      if (a > 0) canvas.drawRect(rect, Paint()..color = fade(color, 0.3 + 0.7 * a));
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.f != f || old.color != color || old.track != track;
}

// ---- #PIXELS ---- tiny bitmaps drawn as squares (# = filled)
class Px {
  static const check = ['........', '......##', '.....##.', '#...##..', '##.##...', '.###....', '..#.....', '........'];
  static const flame = ['...#...', '...##..', '..###..', '.####.#', '.######', '#######', '#######', '.#####.', '..###..'];
  static const plus = ['...#...', '...#...', '...#...', '#######', '...#...', '...#...', '...#...'];
  static const minus = ['.......', '.......', '.......', '#######', '.......', '.......', '.......'];
  static const left = ['...#', '..##', '.##.', '##..', '.##.', '..##', '...#'];
  static const right = ['#...', '##..', '.##.', '..##', '.##.', '##..', '#...'];
  static const up = ['...#...', '..#.#..', '.#...#.', '#.....#'];
  static const down = ['#.....#', '.#...#.', '..#.#..', '...#...'];
  static const sun = ['....#....', '.#..#..#.', '..#####..', '...###...', '##.###.##', '...###...', '..#####..', '.#..#..#.', '....#....'];
  static const moon = ['...###..', '..##....', '.##.....', '.##.....', '.##.....', '..##....', '...###..'];
  static const dice = ['#######', '#.#.#.#', '#.....#', '#..#..#', '#.....#', '#.#.#.#', '#######'];
  static const trash = ['..###..', '#######', '.#.#.#.', '.#.#.#.', '.#.#.#.', '.#.#.#.', '.#####.'];
  static const bars = ['......#', '....#.#', '....#.#', '..#.#.#', '..#.#.#', '#.#.#.#', '#######'];
  static const today = ['.#...#.', '#######', '#.....#', '#.###.#', '#.###.#', '#.....#', '#######'];
}

const _glyphs = <String, List<String>>{
  '0': ['.###.', '#...#', '#..##', '#.#.#', '##..#', '#...#', '.###.'],
  '1': ['..#..', '.##..', '..#..', '..#..', '..#..', '..#..', '.###.'],
  '2': ['.###.', '#...#', '....#', '...#.', '..#..', '.#...', '#####'],
  '3': ['.###.', '#...#', '....#', '..##.', '....#', '#...#', '.###.'],
  '4': ['...#.', '..##.', '.#.#.', '#..#.', '#####', '...#.', '...#.'],
  '5': ['#####', '#....', '####.', '....#', '....#', '#...#', '.###.'],
  '6': ['..##.', '.#...', '#....', '####.', '#...#', '#...#', '.###.'],
  '7': ['#####', '....#', '...#.', '..#..', '.#...', '.#...', '.#...'],
  '8': ['.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.'],
  '9': ['.###.', '#...#', '#...#', '.####', '....#', '...#.', '.##..'],
  '/': ['....#', '....#', '...#.', '..#..', '.#...', '#....', '#....'],
  '%': ['##...', '##..#', '...#.', '..#..', '.#...', '#..##', '...##'],
};

List<String> _textBits(String t) {
  final rows = List<String>.filled(7, '');
  var first = true;
  for (final ch in t.split('')) {
    final g = _glyphs[ch];
    if (g == null) continue;
    for (int r = 0; r < 7; r++) {
      rows[r] += (first ? '' : '.') + g[r];
    }
    first = false;
  }
  return rows;
}

class PixelIcon extends StatelessWidget {
  final List<String> bits;
  final double px, inset;
  final Color color;
  const PixelIcon(this.bits, {super.key, required this.px, required this.color, this.inset = 0});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(bits[0].length * px, bits.length * px),
        painter: _BitsPainter(bits, color, px, inset),
      );
}

// Numbers drawn in a dot-matrix pixel font (digits, / and %).
class PixelText extends StatelessWidget {
  final String text;
  final double px;
  final Color color;
  const PixelText(this.text, {super.key, required this.px, required this.color});

  @override
  Widget build(BuildContext context) => PixelIcon(_textBits(text), px: px, color: color, inset: 0.1);
}

class _BitsPainter extends CustomPainter {
  final List<String> bits;
  final Color color;
  final double px, inset;
  _BitsPainter(this.bits, this.color, this.px, this.inset);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final s = px * (1 - 2 * inset);
    for (int r = 0; r < bits.length; r++) {
      for (int c = 0; c < bits[r].length; c++) {
        if (bits[r][c] == '#') {
          canvas.drawRect(Rect.fromLTWH(c * px + inset * px, r * px + inset * px, s, s), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BitsPainter old) => true;
}