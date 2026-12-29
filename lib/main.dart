// TALLY - habit tracker (Flutter + SQLite). Everything is in this file.
// Search for a tag to jump around: #SETTINGS #COLORS #WORDS #DATA #RULES
// #APP #SHELL #TODAY #HISTORY #FORM #PARTS #PIXELS. See GUIDE.md for how to change things.

import 'dart:math';
import 'dart:ui' show PointMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// ---- #SETTINGS ----
class Config {
  static const appName = 'Tally';
  static const fontFamily = 'monospace';
  static const haptics = true;
  static const double radius = 14;   // panel corner radius
  static const int historyWeeks = 8; // weeks in the History charts
  static const int sampleDays = 75;  // days of history the sample data creates
}

// ---- #COLORS ----
// Edit only these 4 colors per theme (bg, ink, accent, signal); everything else is derived.
class Look {
  final Color bg;     // base background
  final Color ink;    // primary text & foreground
  final Color accent; // primary active / filled state
  final Color signal; // single restrained hardware indicator (e.g. Nothing red)
  final bool isDark;

  const Look({
    required this.bg,
    required this.ink,
    required this.accent,
    required this.signal,
    required this.isDark,
  });

  static const dark = Look(
    bg: Color(0xFF09090B),
    ink: Color(0xFFF2F2F4),
    accent: Color(0xFFF2F2F4),
    signal: Color(0xFFD71921),
    isDark: true,
  );

  static const light = Look(
    bg: Color(0xFFEBEBE7),
    ink: Color(0xFF111113),
    accent: Color(0xFF111113),
    signal: Color(0xFFD71921),
    isDark: false,
  );

  // Derived tokens — no need to edit manually.
  Color get bgBottom => isDark ? Color.lerp(bg, Colors.white, 0.03)! : Color.lerp(bg, Colors.white, 0.35)!;
  Color get surface => isDark ? const Color(0xFF131316) : const Color(0xFFF7F7F4);
  Color get surfaceSoft => isDark ? const Color(0xFF1A1A1E) : const Color(0xFFEFEFEB);
  Color get soft => fade(ink, isDark ? 0.54 : 0.58);
  Color get subtle => fade(ink, isDark ? 0.08 : 0.06);
  Color get onAccent => isDark ? const Color(0xFF09090B) : const Color(0xFFF5F5F2);

  Color get edge => isDark ? fade(Colors.white, 0.12) : fade(ink, 0.12);
  Color get edgeHighlight => isDark ? fade(Colors.white, 0.22) : fade(ink, 0.20);

  static Look of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  Color ramp(double f) => Color.lerp(fade(ink, 0.10), ink, f.clamp(0.0, 1.0))!;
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
  static const deleteYes = 'Delete';
  static const deleteTitle = 'Delete this habit?';
  static const deleteBody = 'The habit and all its history will be removed.';
  static const jumpToday = 'Today';
  static const completedLabel = 'Completed (30D)';
  static const streakNowLabel = 'Active streak';

  static const summaryLabel = 'completion\nlast 30 days';
  static const weeklyTitle = 'Weekly rhythm';
  static const weekdayTitle = 'Strongest days';
  static const habitsTitle = 'Habits, last 30 days';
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
      colorScheme: base.colorScheme.copyWith(primary: l.accent, surface: l.bgBottom, onSurface: l.ink),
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
    final c = on ? l.ink : l.soft;
    return Expanded(
      child: TapScale(
        onTap: () => setState(() => _tab = i),
        child: PixelBox(
          color: on ? l.surfaceSoft : Colors.transparent,
          border: on ? l.edge : Colors.transparent,
          radius: 10,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                PixelIcon(icon, px: 2.8, color: c),
                if (on) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(color: l.signal, shape: BoxShape.circle),
                  ),
                ],
              ]),
              const SizedBox(height: 6),
              PixelText(label, px: 1.4, color: c, align: CrossAxisAlignment.center),
            ]),
          ),
        ),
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
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(children: [
                PixelText(Config.appName, px: 3.2, color: l.ink),
                const SizedBox(width: 8),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: l.signal, shape: BoxShape.circle),
                ),
                const Spacer(),
                GlassButton(icon: Px.dice, tip: Words.addSample, size: 38, onTap: _sample),
                const SizedBox(width: 8),
                GlassButton(icon: Px.trash, tip: Words.clearData, size: 38, onTap: _clear),
                const SizedBox(width: 8),
                GlassButton(icon: dark ? Px.sun : Px.moon, tip: Words.switchTheme, size: 38, onTap: _toggleTheme),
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
                HistoryTab(habits: _habits, checkins: _checkins, onEdit: _openForm),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Glass(
                padding: const EdgeInsets.all(6),
                child: Row(children: [
                  _navItem(l, 0, Px.today, Words.today),
                  const SizedBox(width: 6),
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
  final _page = ValueNotifier<int>(0);
  final _pager = PageController(viewportFraction: 0.88);

  @override
  void dispose() {
    _page.dispose();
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
    });
    _page.value = 0;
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
    final now = today();
    final isToday = _selected == now;
    final shown = _shown;
    final doneCount = shown.where((h) => _valueOf(h) >= h.target).length;
    final count = shown.length + 1;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: RepaintBoundary(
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
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
        child: Row(children: [
          Expanded(
            child: PixelText(Words.dateTitle(_selected), px: 1.75, color: l.soft),
          ),
          if (!isToday) ...[
            const SizedBox(width: 10),
            TapScale(
              onTap: () => _select(now),
              child: PixelBox(
                color: l.surfaceSoft,
                border: l.edge,
                radius: 8,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(color: l.signal, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    PixelText(Words.jumpToday, px: 1.35, color: l.ink),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(width: 12),
          PixelText('$doneCount/${shown.length}', px: 3.0, color: doneCount == shown.length && shown.isNotEmpty ? l.signal : l.ink),
        ]),
      ),
      Expanded(
        child: PageView.builder(
          controller: _pager,
          itemCount: count,
          onPageChanged: (i) => _page.value = i,
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: RepaintBoundary(
              child: i == shown.length
                  ? AddCard(onTap: widget.onAdd, empty: shown.isEmpty)
                  : HabitCard(
                      habit: shown[i],
                      value: _valueOf(shown[i]),
                      streak: calcStreak(shown[i], widget.checkins[shown[i].id] ?? {}, now),
                      onValue: (v) => widget.onValue(shown[i], _selected, v),
                      onEdit: () => widget.onEdit(shown[i]),
                    ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: ValueListenableBuilder<int>(
          valueListenable: _page,
          builder: (_, page, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (int i = 0; i < count; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _pager.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: i == page ? 16 : 5,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i == page ? l.ink : fade(l.ink, 0.22),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
          ]),
        ),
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

  Widget _cell(Look l, DateTime d, DateTime now) {
    if (expanded && d.month != month.month) return const SizedBox(height: 36);
    final future = d.isAfter(now);
    final prog = future ? null : progressOf(d);
    final sel = d == selected;
    final isToday = d == now;
    final fill = prog == null
        ? Colors.transparent
        : fade(l.ink, l.isDark ? (0.04 + 0.16 * prog) : (0.04 + 0.14 * prog));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelect(d),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: SizedBox(
          height: 32,
          child: PixelBox(
            color: fill,
            border: sel ? l.ink : (isToday ? fade(l.signal, 0.75) : Colors.transparent),
            borderWidth: sel ? 1.5 : 1.0,
            radius: 7,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PixelText('${d.day}',
                    px: 1.7,
                    align: CrossAxisAlignment.center,
                    color: future ? fade(l.ink, 0.28) : l.ink),
                if (isToday && !sel)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(color: l.signal, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final now = today();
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
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(children: [
        Row(children: [
          GlassButton(icon: Px.left, size: 32, onTap: () => onShift(-1)),
          Expanded(
            child: Center(
              child: PixelText('${Words.monthsLong[month.month - 1]} ${month.year}',
                  px: 1.9, color: l.ink, align: CrossAxisAlignment.center),
            ),
          ),
          GlassButton(icon: Px.right, size: 32, onTap: () => onShift(1)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final s in Words.daysLetter)
            Expanded(child: Center(child: PixelText(s, px: 1.4, color: l.soft, align: CrossAxisAlignment.center))),
        ]),
        const SizedBox(height: 3),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: Column(children: [
            for (final w in starts)
              Row(children: [for (int i = 0; i < 7; i++) Expanded(child: _cell(l, addDays(w, i), now))]),
          ]),
        ),
        GestureDetector(
          onTap: onToggle,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 40),
            child: PixelIcon(expanded ? Px.up : Px.down, px: 2.2, color: l.soft),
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
    final frac = min(1.0, value / habit.target);
    final done = frac >= 1;

    final control = habit.isCount
        ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            GlassButton(icon: Px.minus, size: 52, onTap: () => onValue(max(0, value - 1))),
            const SizedBox(width: 24),
            PixelText('$value/${habit.target}', px: 4.5, color: l.ink),
            const SizedBox(width: 24),
            GlassButton(icon: Px.plus, size: 52, onTap: () => onValue(value + 1)),
          ])
        : BigTick(done: done, onTap: () => onValue(done ? 0 : 1));

    return Glass(
      edge: done ? fade(l.ink, 0.36) : null,
      padding: const EdgeInsets.all(20),
      child: LayoutBuilder(
        builder: (_, c) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: c.maxWidth,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: done ? l.signal : fade(l.ink, 0.35),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PixelText(scheduleLabel(habit), px: 1.5, color: l.soft),
                ),
                PixelIcon(Px.flame, px: 2.8, color: streak.current > 0 ? l.signal : fade(l.ink, 0.22)),
                const SizedBox(width: 7),
                PixelText('${streak.current}', px: 3.2, color: l.ink),
              ]),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: onEdit,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  height: 54,
                  width: double.infinity,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PixelText(habit.name, px: 3.2, color: l.ink, wrap: true, maxLines: 2, lineGap: 7),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(height: 112, child: Center(child: control)),
              const SizedBox(height: 18),
              PixelBar(value: frac, color: l.accent, blocks: 18, height: 10),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: PixelText(Words.best(streak.best, streak.weekly), px: 1.5, color: l.soft),
                ),
                const SizedBox(width: 12),
                TapScale(
                  onTap: onEdit,
                  child: PixelBox(
                    color: l.surfaceSoft,
                    border: l.edge,
                    radius: 9,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        PixelIcon(Px.edit, px: 1.8, color: l.ink),
                        const SizedBox(width: 8),
                        PixelText(Words.edit, px: 1.6, color: l.ink),
                      ]),
                    ),
                  ),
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
  final bool empty;
  const AddCard({super.key, required this.onTap, this.empty = false});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return TapScale(
      onTap: onTap,
      child: Glass(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (empty) ...[
              PixelText(Words.emptyToday, px: 1.65, color: l.soft, align: CrossAxisAlignment.center, wrap: true, lineGap: 6),
              const SizedBox(height: 22),
            ],
            PixelBox(
              color: l.surfaceSoft,
              border: l.edge,
              radius: 14,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PixelIcon(Px.plus, px: 4.5, color: l.ink),
              ),
            ),
            const SizedBox(height: 16),
            PixelText(Words.newHabit, px: 2.0, color: l.ink, align: CrossAxisAlignment.center),
          ]),
        ),
      ),
    );
  }
}

// The large tap target for "tick it off" habits.
class BigTick extends StatelessWidget {
  final bool done;
  final VoidCallback onTap;
  const BigTick({super.key, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: done ? 1.0 : 0.95,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: done ? l.accent : fade(l.ink, 0.05)),
          duration: const Duration(milliseconds: 200),
          builder: (_, c, __) => SizedBox(
            width: 108,
            height: 108,
            child: PixelBox(
              color: c ?? Colors.transparent,
              border: done ? l.accent : l.edge,
              radius: 16,
              child: Center(
                child: PixelIcon(Px.check, px: 8.5, color: done ? l.onAccent : fade(l.ink, 0.24)),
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
  final void Function(Habit) onEdit;
  const HistoryTab({super.key, required this.habits, required this.checkins, required this.onEdit});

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
          child: PixelText(Words.emptyHistory, px: 1.75, color: l.soft, wrap: true, lineGap: 7),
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

    var peakWeek = 0;
    for (int i = 1; i < weekly.length; i++) {
      if ((weekly[i] ?? 0) > (weekly[peakWeek] ?? 0)) peakWeek = i;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        RepaintBoundary(
          child: Glass(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                PixelText('${(overall * 100).round()}%', px: 7.0, color: l.ink),
                const SizedBox(width: 20),
                Expanded(
                  child: PixelText(Words.summaryLabel, px: 1.55, color: l.soft, lineGap: 6),
                ),
              ]),
              const SizedBox(height: 18),
              Container(height: 1, color: l.edge),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PixelText(Words.completedLabel, px: 1.25, color: l.soft),
                    const SizedBox(height: 8),
                    PixelText('$completed', px: 2.8, color: l.ink),
                  ]),
                ),
                Container(width: 1, height: 34, color: l.edge),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PixelText(Words.streakNowLabel, px: 1.25, color: l.soft),
                    const SizedBox(height: 8),
                    Row(children: [
                      PixelIcon(Px.flame, px: 2.5, color: bestNow > 0 ? l.signal : fade(l.ink, 0.25)),
                      const SizedBox(width: 8),
                      PixelText('$bestNow ${Words.unit(bestNow, false)}', px: 2.2, color: l.ink),
                    ]),
                  ]),
                ),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        RepaintBoundary(
          child: TrendPanel(
            title: Words.weeklyTitle,
            values: weekly,
            labels: [for (final ws in weekStarts) '${ws.day}\n${Words.months[ws.month - 1]}'],
            highlight: peakWeek,
          ),
        ),
        const SizedBox(height: 14),
        RepaintBoundary(
          child: ChartPanel(
            title: Words.weekdayTitle,
            values: byDay,
            labels: Words.daysLetter,
            highlight: strongest,
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: PixelText(Words.habitsTitle, px: 1.6, color: l.soft),
        ),
        for (final h in habits) ...[
          RepaintBoundary(child: _habitRow(l, h)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _habitRow(Look l, Habit h) {
    final data = checkins[h.id] ?? {};
    final rate = habitRate(h, data, 30);
    final streak = calcStreak(h, data, today());
    return TapScale(
      onTap: () => onEdit(h),
      child: Glass(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: streak.current > 0 ? l.signal : fade(l.ink, 0.3),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: PixelText(h.name, px: 2.2, color: l.ink)),
            const SizedBox(width: 10),
            PixelText('${(rate * 100).round()}%', px: 2.6, color: l.ink),
            const SizedBox(width: 10),
            PixelIcon(Px.right, px: 1.8, color: l.soft),
          ]),
          const SizedBox(height: 12),
          PixelBar(value: rate, color: l.accent, blocks: 24, height: 8),
          const SizedBox(height: 10),
          Row(children: [
            PixelText(Words.current(streak.current, streak.weekly), px: 1.4, color: l.soft),
            const Spacer(),
            PixelText(Words.best(streak.best, streak.weekly), px: 1.4, color: l.soft),
          ]),
        ]),
      ),
    );
  }
}

// Dot-matrix trend line + area graph for Weekly Rhythm.
class TrendPanel extends StatelessWidget {
  final String title;
  final List<double?> values;
  final List<String> labels;
  final int? highlight;
  const TrendPanel({super.key, required this.title, required this.values, required this.labels, this.highlight});

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Glass(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PixelText(title, px: 1.6, color: l.soft),
          const Spacer(),
          if (highlight != null && values[highlight!] != null)
            PixelText('PEAK ${(values[highlight!]! * 100).round()}%', px: 1.5, color: l.signal),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 124,
          child: CustomPaint(painter: _TrendPainter(values, l.accent, l.signal, fade(l.ink, 0.12), highlight)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Center(
                child: PixelText(
                  labels[i],
                  px: 1.25,
                  align: CrossAxisAlignment.center,
                  lineGap: 3,
                  color: i == highlight ? l.signal : l.soft,
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double?> values;
  final Color accent, signal, grid;
  final int? highlight;
  _TrendPainter(this.values, this.accent, this.signal, this.grid, this.highlight);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const topPad = 10.0;
    const botPad = 10.0;
    final h = size.height - topPad - botPad;
    final colW = size.width / values.length;

    // Dotted horizontal reference guides (0%, 50%, 100%).
    final dotPaint = Paint()..color = grid;
    for (final frac in [0.0, 0.5, 1.0]) {
      final y = topPad + h * (1 - frac);
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawCircle(Offset(x, y), 0.9, dotPaint);
      }
    }

    final pts = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final v = (values[i] ?? 0).clamp(0.0, 1.0);
      pts.add(Offset(i * colW + colW * 0.5, topPad + h * (1 - v)));
    }

    // Subtle gradient area under the trend line.
    final area = Path()..moveTo(pts.first.dx, topPad + h);
    for (final p in pts) {
      area.lineTo(p.dx, p.dy);
    }
    area
      ..lineTo(pts.last.dx, topPad + h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fade(accent, 0.16), fade(accent, 0.0)],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, h)),
    );

    // Crisp connecting line.
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      line.lineTo(pts[i].dx, pts[i].dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = fade(accent, 0.85),
    );

    // Dot-matrix nodes.
    for (int i = 0; i < pts.length; i++) {
      final isHi = i == highlight;
      canvas.drawCircle(pts[i], isHi ? 5.0 : 3.2, Paint()..color = isHi ? signal : accent);
      if (isHi) {
        canvas.drawCircle(
          pts[i],
          8.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = fade(signal, 0.45),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) {
    if (old.accent != accent || old.signal != signal || old.grid != grid || old.highlight != highlight) {
      return true;
    }
    if (old.values.length != values.length) return true;
    for (int i = 0; i < values.length; i++) {
      if (old.values[i] != values[i]) return true;
    }
    return false;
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
        Row(children: [
          PixelText(title, px: 1.6, color: l.soft),
          const Spacer(),
          if (highlight != null && values[highlight!] != null)
            PixelText('PEAK ${(values[highlight!]! * 100).round()}%', px: 1.5, color: l.signal),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 126,
          child: CustomPaint(painter: _ColumnsPainter(values, l.accent, l.signal, fade(l.ink, 0.06), highlight)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Center(
                child: PixelText(
                  labels[i],
                  px: 1.35,
                  align: CrossAxisAlignment.center,
                  color: i == highlight ? l.signal : l.soft,
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

// Bar chart made of small blocks: ten blocks per column.
class _ColumnsPainter extends CustomPainter {
  final List<double?> values;
  final Color accent, signal, empty;
  final int? highlight;
  _ColumnsPainter(this.values, this.accent, this.signal, this.empty, this.highlight);

  @override
  void paint(Canvas canvas, Size size) {
    const rows = 10;
    const gap = 3.0;
    final colW = size.width / values.length;
    final bh = (size.height - gap * (rows - 1)) / rows;
    final paint = Paint();
    for (int c = 0; c < values.length; c++) {
      final filled = ((values[c] ?? 0) * rows).round();
      final x = c * colW + 4;
      final isHi = c == highlight;
      for (int r = 0; r < rows; r++) {
        final y = size.height - (r + 1) * bh - r * gap;
        final base = Color.lerp(fade(accent, 0.30), accent, r / (rows - 1))!;
        paint.color = r < filled ? (isHi ? (r == filled - 1 ? signal : accent) : base) : empty;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, colW - 8, bh), const Radius.circular(1.5)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) {
    if (old.accent != accent || old.signal != signal || old.empty != empty || old.highlight != highlight) {
      return true;
    }
    if (old.values.length != values.length) return true;
    for (int i = 0; i < values.length; i++) {
      if (old.values[i] != values[i]) return true;
    }
    return false;
  }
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
    FocusScope.of(context).unfocus();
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
    FocusScope.of(context).unfocus();
    if (!await confirm(context, Words.deleteTitle, Words.deleteBody, Words.deleteYes)) return;
    await AppDatabase.instance.deleteHabit(widget.habit!.id!);
    if (mounted) Navigator.pop(context);
  }

  Widget _label(Look l, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: PixelText(text, px: 1.6, color: l.soft),
      );

  Widget _stepper(Look l, String label, int value, int min, int max, ValueChanged<int> onChanged) {
    return Row(children: [
      Expanded(child: PixelText(label, px: 1.7, color: l.soft)),
      GlassButton(icon: Px.minus, size: 42, onTap: () => onChanged(value > min ? value - 1 : value)),
      SizedBox(width: 56, child: Center(child: PixelText('$value', px: 4, color: l.ink))),
      GlassButton(icon: Px.plus, size: 42, onTap: () => onChanged(value < max ? value + 1 : value)),
    ]);
  }

  Widget _dayButton(Look l, int i) {
    final on = ((_weekdays >> i) & 1) == 1;
    return TapScale(
      onTap: () {
        final next = _weekdays ^ (1 << i);
        if (next == 0) {
          if (Config.haptics) HapticFeedback.selectionClick();
          return;
        }
        setState(() => _weekdays = next);
      },
      child: SizedBox(
        width: 40,
        height: 40,
        child: PixelBox(
          color: on ? l.accent : l.surfaceSoft,
          border: on ? l.accent : l.edge,
          radius: 8,
          child: Center(
            child: PixelText(Words.daysLetter[i],
                px: 1.8, align: CrossAxisAlignment.center, color: on ? l.onAccent : l.soft),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final editing = widget.habit != null;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: AppBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                Row(children: [
                  GlassButton(icon: Px.left, size: 40, onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 16),
                  PixelText(editing ? Words.editHabitTitle : Words.newHabitTitle, px: 2.5, color: l.ink),
                ]),
                const SizedBox(height: 28),

                _label(l, Words.fieldName),
                Glass(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  edge: _nameMissing ? l.signal : null,
                  child: Row(children: [
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          if (_name.text.isEmpty)
                            IgnorePointer(
                              child: PixelText(Words.hintName, px: 1.9, color: l.soft),
                            ),
                          TextField(
                            controller: _name,
                            cursorColor: l.signal,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onChanged: (v) => setState(() {
                              if (_nameMissing && v.trim().isNotEmpty) _nameMissing = false;
                            }),
                            onSubmitted: (_) => _save(),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: l.ink),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_name.text.isNotEmpty)
                      TapScale(
                        onTap: () => setState(() => _name.clear()),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: PixelIcon(Px.close, px: 2.0, color: l.soft),
                        ),
                      ),
                  ]),
                ),
                if (_nameMissing)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: PixelText(Words.nameMissing, px: 1.45, color: l.signal, wrap: true),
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
                const SizedBox(height: 38),

                TapScale(
                  onTap: _save,
                  child: SizedBox(
                    height: 54,
                    child: PixelBox(
                      color: l.accent,
                      radius: 12,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          PixelIcon(Px.check, px: 2.2, color: l.onAccent),
                          const SizedBox(width: 10),
                          PixelText(Words.save, px: 1.9, color: l.onAccent, align: CrossAxisAlignment.center),
                        ]),
                      ),
                    ),
                  ),
                ),
                if (editing) ...[
                  const SizedBox(height: 14),
                  TapScale(
                    onTap: _delete,
                    child: SizedBox(
                      height: 54,
                      child: PixelBox(
                        color: fade(l.signal, 0.12),
                        border: fade(l.signal, 0.45),
                        radius: 12,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            PixelIcon(Px.trash, px: 2.2, color: l.signal),
                            const SizedBox(width: 10),
                            PixelText(Words.delete, px: 1.85, color: l.signal, align: CrossAxisAlignment.center),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- #PARTS ---- shared building blocks

// Minimal monochrome architectural backdrop with subtle light sheen, concentric arcs, and dot-matrix grid.
class AppBackdrop extends StatelessWidget {
  final Widget child;
  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(painter: _BackdropPainter(Look.of(context))),
      ),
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
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [l.bg, l.bgBottom],
        ).createShader(rect),
    );

    // Subtle monochrome light sheen so frosted glass panels have depth.
    void sheen(Offset c, double r, double strength) {
      final glowColor = l.isDark ? Colors.white : Colors.white;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [fade(glowColor, strength), fade(glowColor, 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    sheen(Offset(size.width * 0.15, size.height * 0.10), size.width * 0.72, l.isDark ? 0.08 : 0.45);
    sheen(Offset(size.width * 0.88, size.height * 0.62), size.width * 0.68, l.isDark ? 0.05 : 0.30);

    // Minimal concentric hairline geometry.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = fade(l.ink, l.isDark ? 0.045 : 0.04);
    final ringCenter = Offset(size.width * 0.82, size.height * 0.22);
    canvas.drawCircle(ringCenter, size.width * 0.38, ringPaint);
    canvas.drawCircle(ringCenter, size.width * 0.62, ringPaint);

    // Dot-matrix grid drawn in a single GPU call.
    final points = <Offset>[];
    for (double y = 12; y < size.height; y += 20) {
      for (double x = 12; x < size.width; x += 20) {
        points.add(Offset(x, y));
      }
    }
    canvas.drawPoints(
      PointMode.points,
      points,
      Paint()
        ..color = fade(l.ink, l.isDark ? 0.08 : 0.07)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.l != l;
}

// Matte architectural card surface with crisp 1px hairline border (zero blur overhead).
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color, edge;
  final double radius;

  const Glass({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.color,
    this.edge,
    this.radius = Config.radius,
  });

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? l.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: edge ?? l.edge, width: 1.0),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

// Lightweight tactile press feedback for buttons and interactive cards.
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const TapScale({super.key, required this.child, required this.onTap});

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// Clean industrial box for controls, buttons, and calendar cells.
class PixelBox extends StatelessWidget {
  final Widget? child;
  final Color color;
  final Color? border;
  final double borderWidth, radius;
  const PixelBox({
    super.key,
    this.child,
    required this.color,
    this.border,
    this.borderWidth = 1.0,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: border != null && border!.a > 0
              ? Border.all(color: border!, width: borderWidth)
              : null,
        ),
        child: child,
      );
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
    final button = TapScale(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: PixelBox(
          color: l.surfaceSoft,
          border: l.edge,
          radius: 10,
          child: Center(child: PixelIcon(icon, px: size >= 48 ? 3.2 : 2.3, color: l.ink)),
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
    return TapScale(
      onTap: onTap,
      child: PixelBox(
        color: selected ? l.accent : l.surfaceSoft,
        border: selected ? l.accent : l.edge,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: PixelText(label, px: 1.7, color: selected ? l.onAccent : l.soft, align: CrossAxisAlignment.center),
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
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: Glass(
          padding: const EdgeInsets.all(24),
          edge: l.edgeHighlight,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            PixelText(title, px: 2.2, color: l.ink, wrap: true),
            const SizedBox(height: 14),
            PixelText(body, px: 1.55, color: l.soft, wrap: true, lineGap: 5),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: TapScale(
                  onTap: () => Navigator.pop(ctx, false),
                  child: SizedBox(
                    height: 48,
                    child: PixelBox(
                      color: l.surfaceSoft,
                      border: l.edge,
                      radius: 10,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(child: PixelText(Words.cancel, px: 1.7, color: l.ink, align: CrossAxisAlignment.center)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TapScale(
                  onTap: () => Navigator.pop(ctx, true),
                  child: SizedBox(
                    height: 48,
                    child: PixelBox(
                      color: l.signal,
                      radius: 10,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(
                          child: PixelText(yes, px: 1.7, color: Colors.white, align: CrossAxisAlignment.center),
                        ),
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

// Progress as a row of small segmented blocks.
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
      duration: const Duration(milliseconds: 360),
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
    final trackPaint = Paint()..color = track;
    final fillPaint = Paint();
    for (int i = 0; i < blocks; i++) {
      final rrect = RRect.fromRectAndRadius(Rect.fromLTWH(i * (bw + gap), 0, bw, size.height), const Radius.circular(1.5));
      canvas.drawRRect(rrect, trackPaint);
      final a = (f * blocks - i).clamp(0.0, 1.0).toDouble();
      if (a > 0) {
        fillPaint.color = fade(color, 0.25 + 0.75 * a);
        canvas.drawRRect(rrect, fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.f != f || old.color != color || old.track != track || old.blocks != blocks;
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
  static const edit = ['.....##', '....###', '...###.', '..###..', '.###...', '###....', '##.....'];
  static const close = ['#.....#', '.#...#.', '..#.#..', '...#...', '..#.#..', '.#...#.', '#.....#'];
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
  'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
  'B': ['####.', '#...#', '#...#', '####.', '#...#', '#...#', '####.'],
  'C': ['.####', '#....', '#....', '#....', '#....', '#....', '.####'],
  'D': ['####.', '#...#', '#...#', '#...#', '#...#', '#...#', '####.'],
  'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
  'F': ['#####', '#....', '#....', '####.', '#....', '#....', '#....'],
  'G': ['.####', '#....', '#....', '#..##', '#...#', '#...#', '.####'],
  'H': ['#...#', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
  'I': ['.###.', '..#..', '..#..', '..#..', '..#..', '..#..', '.###.'],
  'J': ['..###', '...#.', '...#.', '...#.', '#..#.', '#..#.', '.##..'],
  'K': ['#...#', '#..#.', '#.#..', '##...', '#.#..', '#..#.', '#...#'],
  'L': ['#....', '#....', '#....', '#....', '#....', '#....', '#####'],
  'M': ['#...#', '##.##', '#.#.#', '#...#', '#...#', '#...#', '#...#'],
  'N': ['#...#', '##..#', '#.#.#', '#..##', '#...#', '#...#', '#...#'],
  'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
  'P': ['####.', '#...#', '#...#', '####.', '#....', '#....', '#....'],
  'Q': ['.###.', '#...#', '#...#', '#...#', '#.#.#', '#..#.', '.##.#'],
  'R': ['####.', '#...#', '#...#', '####.', '#.#..', '#..#.', '#...#'],
  'S': ['.####', '#....', '#....', '.###.', '....#', '....#', '####.'],
  'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..', '..#..'],
  'U': ['#...#', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
  'V': ['#...#', '#...#', '#...#', '#...#', '#...#', '.#.#.', '..#..'],
  'W': ['#...#', '#...#', '#...#', '#.#.#', '#.#.#', '##.##', '#...#'],
  'X': ['#...#', '#...#', '.#.#.', '..#..', '.#.#.', '#...#', '#...#'],
  'Y': ['#...#', '#...#', '.#.#.', '..#..', '..#..', '..#..', '..#..'],
  'Z': ['#####', '....#', '...#.', '..#..', '.#...', '#....', '#####'],
  ' ': ['...', '...', '...', '...', '...', '...', '...'],
  '.': ['.', '.', '.', '.', '.', '.', '#'],
  ',': ['..', '..', '..', '..', '..', '.#', '#.'],
  ':': ['.', '#', '.', '.', '.', '#', '.'],
  ';': ['..', '.#', '..', '..', '.#', '.#', '#.'],
  '!': ['#', '#', '#', '#', '#', '.', '#'],
  '?': ['.###.', '#...#', '....#', '..##.', '..#..', '.....', '..#..'],
  '-': ['...', '...', '...', '###', '...', '...', '...'],
  '+': ['...', '..#', '.#.', '###', '.#.', '..#', '...'],
  '/': ['....#', '....#', '...#.', '..#..', '.#...', '#....', '#....'],
  '%': ['##...', '##..#', '...#.', '..#..', '.#...', '#..##', '...##'],
  '(': ['.#', '#.', '#.', '#.', '#.', '#.', '.#'],
  ')': ['#.', '.#', '.#', '.#', '.#', '.#', '#.'],
  "'": ['#', '#', '.', '.', '.', '.', '.'],
  '&': ['.#..', '#.#.', '#.#.', '.#..', '#.#.', '#..#', '.##.'],
};

bool _canPixel(String t) {
  for (final r in t.toUpperCase().runes) {
    final ch = String.fromCharCode(r);
    if (ch != '\n' && !_glyphs.containsKey(ch)) return false;
  }
  return true;
}

int _lineCols(String s) {
  if (s.isEmpty) return 0;
  var cols = 0;
  var first = true;
  for (final ch in s.toUpperCase().split('')) {
    final g = _glyphs[ch] ?? _glyphs[' ']!;
    cols += (first ? 0 : 1) + g[0].length;
    first = false;
  }
  return cols;
}

List<String> _wrapText(String text, double px, double maxWidth, int? maxLines) {
  final result = <String>[];
  for (final para in text.split('\n')) {
    final words = para.split(' ');
    var current = '';
    for (final w in words) {
      if (w.isEmpty) continue;
      final candidate = current.isEmpty ? w : '$current $w';
      if (current.isNotEmpty && _lineCols(candidate) * px > maxWidth) {
        result.add(current);
        current = w;
      } else {
        current = candidate;
      }
    }
    if (current.isNotEmpty || para.isEmpty) result.add(current);
  }
  if (maxLines != null && result.length > maxLines) {
    final clipped = result.sublist(0, maxLines);
    final last = clipped.last;
    clipped[maxLines - 1] = last.length > 2 ? '${last.substring(0, last.length - 2)}..' : '$last..';
    return clipped;
  }
  return result;
}

List<String> _textBits(String t) {
  final rows = List<String>.filled(7, '');
  var first = true;
  for (final ch in t.toUpperCase().split('')) {
    final g = _glyphs[ch] ?? _glyphs[' ']!;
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
  const PixelIcon(this.bits, {super.key, required this.px, required this.color, this.inset = 0.08});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(bits[0].length * px, bits.length * px),
        painter: _BitsPainter(bits, color, px, inset),
      );
}

// Dot-matrix pixel text (supports A-Z, 0-9, punctuation, multiline \n, and word wrapping).
class PixelText extends StatelessWidget {
  final String text;
  final double px;
  final Color color;
  final CrossAxisAlignment align;
  final bool fit, wrap;
  final int? maxLines;
  final double lineGap;

  const PixelText(
    this.text, {
    super.key,
    required this.px,
    required this.color,
    this.align = CrossAxisAlignment.start,
    this.fit = true,
    this.wrap = false,
    this.maxLines,
    this.lineGap = 4,
  });

  Widget _buildLines(List<String> lines) {
    Widget content;
    if (lines.length == 1) {
      content = lines.first.isEmpty
          ? SizedBox(height: 7 * px)
          : PixelIcon(_textBits(lines.first), px: px, color: color, inset: 0.12);
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align,
        children: [
          for (int i = 0; i < lines.length; i++) ...[
            if (i > 0) SizedBox(height: lineGap),
            lines[i].isEmpty
                ? SizedBox(height: 7 * px)
                : PixelIcon(_textBits(lines[i]), px: px, color: color, inset: 0.12),
          ],
        ],
      );
    }
    if (!fit) return content;
    final boxAlign = align == CrossAxisAlignment.center
        ? Alignment.center
        : (align == CrossAxisAlignment.end ? Alignment.centerRight : Alignment.centerLeft);
    return FittedBox(fit: BoxFit.scaleDown, alignment: boxAlign, child: content);
  }

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return SizedBox(height: 7 * px);
    if (!_canPixel(text)) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: maxLines != null ? TextOverflow.ellipsis : null,
        style: TextStyle(fontSize: 7 * px, height: 1.2, fontWeight: FontWeight.w500, color: color),
      );
    }
    if (wrap) {
      return LayoutBuilder(
        builder: (_, c) {
          final maxW = c.maxWidth.isFinite ? c.maxWidth : 1000.0;
          return _buildLines(_wrapText(text, px, maxW, maxLines));
        },
      );
    }
    return _buildLines(text.split('\n'));
  }
}

class _BitsPainter extends CustomPainter {
  final List<String> bits;
  final Color color;
  final double px, inset;
  _BitsPainter(this.bits, this.color, this.px, this.inset);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final r = px * (0.5 - inset);
    final half = px * 0.5;
    for (int row = 0; row < bits.length; row++) {
      final line = bits[row];
      final cy = row * px + half;
      for (int col = 0; col < line.length; col++) {
        if (line.codeUnitAt(col) == 35) { // '#'
          canvas.drawCircle(Offset(col * px + half, cy), r, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BitsPainter old) {
    if (old.color != color || old.px != px || old.inset != inset || old.bits.length != bits.length) {
      return true;
    }
    for (int i = 0; i < bits.length; i++) {
      if (old.bits[i] != bits[i]) return true;
    }
    return false;
  }
}