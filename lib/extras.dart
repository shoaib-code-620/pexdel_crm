import 'dart:async';
import 'dart:math' as math;
import 'dart:math' show Point;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

// ───────────── Team chat (stored on this phone until the API is connected) ─────────────
class ChatScreen extends StatelessWidget {
  final AppStore s;
  final CrmStore crm;
  const ChatScreen(this.s, this.crm, {super.key});

  String dmKey(AppUser a, AppUser b) => 'dm:${([a.id, b.id]..sort()).join(':')}';

  @override
  Widget build(BuildContext context) {
    final me = s.me!;
    final others = s.users.where((u) => u.id != me.id && u.active).toList();
    void open(String key, String title) => Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationScreen(s, crm, key, title)));
    String last(String key) {
      final m = crm.list('chat').where((c) => c['channel'] == key).toList();
      return m.isEmpty ? 'No messages yet' : '${m.last['from']}: ${m.last['text']}';
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Team Chat'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
        const SectionTitle('Channels'),
        for (final c in ['General', 'Sales Floor', 'Support'])
          Container(margin: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)), child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), leading: Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: butter, borderRadius: BorderRadius.circular(13), border: Border.all(color: ink, width: 1.2)), child: const Icon(Icons.tag, size: 20)), title: Text(c, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(last('ch:$c'), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => open('ch:$c', '# $c'))),
        const SectionTitle('Direct messages'),
        if (others.isEmpty) const EmptyState(Icons.chat_bubble_outline, 'No colleagues to message yet.'),
        for (final u in others)
          Container(margin: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)), child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), leading: Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(13), border: Border.all(color: ink, width: 1.2)), child: Text(u.name[0].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800))), title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(last(dmKey(me, u)), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => open(dmKey(me, u), u.name))),
      ]),
    );
  }
}

class ConversationScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  final String channel, title;
  const ConversationScreen(this.s, this.crm, this.channel, this.title, {super.key});
  @override
  State<ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends State<ConversationScreen> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  @override
  Widget build(BuildContext context) {
    final me = widget.s.me!;
    return Scaffold(
      backgroundColor: paper,
      appBar: topBar(context, widget.title),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListenableBuilder(
              listenable: widget.crm,
              builder: (_, __) {
                final msgs = widget.crm.list('chat').where((c) => c['channel'] == widget.channel).toList();
                if (msgs.isEmpty) return const EmptyState(Icons.chat_bubble_outline, 'Say hello. This chat is stored on this phone for now.');
                return ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
                  for (final m in msgs)
                    Align(
                      alignment: m['from'] == me.name ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
                        margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: m['from'] == me.name ? ink : card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (m['from'] != me.name) Text('${m['from']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: brandDeep)),
                          Text('${m['text']}', style: TextStyle(color: m['from'] == me.name ? paper : ink, height: 1.3)),
                          const SizedBox(height: 2),
                          Text(DateFormat('h:mm a').format(DateTime.parse(m['createdAt'])), style: TextStyle(fontSize: 10, color: (m['from'] == me.name ? paper : ink).withValues(alpha: .5))),
                        ]),
                      ),
                    ),
                ]);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(children: [
              Expanded(child: TextField(controller: ctrl, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Message…', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14)))),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: brand, foregroundColor: ink, minimumSize: const Size(50, 50)),
                onPressed: () {
                  final t = ctrl.text.trim();
                  if (t.isEmpty) return;
                  widget.crm.sendChat(widget.channel, me.name, t);
                  ctrl.clear();
                },
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ───────────── Games ─────────────
/// Called when a run ends: score and the level reached.
typedef GameDone = void Function(int score, int level);

class MemoryGame extends StatefulWidget {
  final GameDone? onDone;
  const MemoryGame({this.onDone, super.key});
  @override
  State<MemoryGame> createState() => _MemoryState();
}

class _MemoryState extends State<MemoryGame> {
  static const icons = [Icons.star, Icons.favorite, Icons.bolt, Icons.cloud, Icons.pets, Icons.rocket_launch, Icons.local_cafe, Icons.music_note, Icons.cake, Icons.eco, Icons.umbrella, Icons.anchor, Icons.emoji_events, Icons.lightbulb, Icons.park, Icons.diamond];
  int level = 1;
  late List<int> cards;
  final shown = <int>{}, matched = <int>{};
  int moves = 0, score = 0;
  bool busy = false, done = false;

  int get pairs => math.min(4 + level * 2, 16);

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset({bool keepLevel = true}) => setState(() {
        if (!keepLevel) level = 1;
        cards = [...List.generate(pairs, (i) => i), ...List.generate(pairs, (i) => i)]..shuffle(math.Random());
        shown.clear();
        matched.clear();
        moves = 0;
        done = false;
        busy = false;
      });

  void _tap(int i) async {
    if (busy || shown.contains(i) || matched.contains(i)) return;
    HapticFeedback.selectionClick();
    setState(() => shown.add(i));
    if (shown.length == 2) {
      moves++;
      final a = shown.first, b = shown.last;
      if (cards[a] == cards[b]) {
        setState(() { matched.addAll([a, b]); shown.clear(); });
        if (matched.length == cards.length) {
          score = math.max(10, level * 100 - moves * 4);
          setState(() => done = true);
          widget.onDone?.call(score, level);
        }
      } else {
        busy = true;
        await Future.delayed(const Duration(milliseconds: 650));
        if (!mounted) return;
        setState(() { shown.clear(); busy = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [Text('Level $level  ·  Moves $moves', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const Spacer(), TextButton(onPressed: () => _reset(keepLevel: false), child: const Text('Start over', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          if (done)
            Container(
              margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity,
              decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Expanded(child: Text('Level $level done in $moves moves  ·  +$score', style: const TextStyle(fontWeight: FontWeight.w800))),
                FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 40)), onPressed: () { level++; _reset(); }, child: const Text('Next level')),
              ]),
            ),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10),
              itemCount: cards.length,
              itemBuilder: (_, i) {
                final up = shown.contains(i) || matched.contains(i);
                return GestureDetector(
                  onTap: () => _tap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    decoration: BoxDecoration(color: matched.contains(i) ? sage : up ? butter : ink, borderRadius: BorderRadius.circular(16), border: Border.all(color: ink, width: 1.2)),
                    child: Icon(up ? icons[cards[i] % icons.length] : Icons.help_outline_rounded, color: up ? ink : brand, size: 30),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

class SnakeGame extends StatefulWidget {
  final GameDone? onDone;
  const SnakeGame({this.onDone, super.key});
  @override
  State<SnakeGame> createState() => _SnakeState();
}

class _SnakeState extends State<SnakeGame> {
  static const n = 16;
  List<Point<int>> snake = [];
  final walls = <Point<int>>{};
  Point<int> food = const Point(8, 8), dir = const Point(1, 0);
  Timer? timer;
  int score = 0, foods = 0, level = 1;
  bool dead = false;
  String? flash;
  final rnd = math.Random();

  int get ms => math.max(70, 190 - (level - 1) * 16);

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    timer?.cancel();
    // leaving mid-run still banks the score
    if (!dead && score > 0) {
      final done = widget.onDone, sc = score, lv = level;
      Future.microtask(() => done?.call(sc, lv));
    }
    super.dispose();
  }

  void _start() {
    timer?.cancel();
    snake = [const Point(5, 8), const Point(4, 8), const Point(3, 8)];
    dir = const Point(1, 0);
    score = 0;
    foods = 0;
    level = 1;
    dead = false;
    flash = null;
    walls.clear();
    _food();
    _runTimer();
    setState(() {});
  }

  void _runTimer() {
    timer?.cancel();
    timer = Timer.periodic(Duration(milliseconds: ms), (_) => _tick());
  }

  void _food() {
    do {
      food = Point(rnd.nextInt(n), rnd.nextInt(n));
    } while (snake.contains(food) || walls.contains(food));
  }

  /// From level 3 stones appear, two more each level, never on the snake's row.
  void _makeWalls() {
    walls.clear();
    final count = math.min((level - 2) * 2, 16);
    var guard = 0;
    while (walls.length < count && guard++ < 200) {
      final p = Point(rnd.nextInt(n), rnd.nextInt(n));
      if (p.y == 8 || snake.contains(p) || (p.x - snake.first.x).abs() + (p.y - snake.first.y).abs() < 4) continue;
      walls.add(p);
    }
  }

  void _tick() {
    final head = Point(snake.first.x + dir.x, snake.first.y + dir.y);
    if (head.x < 0 || head.y < 0 || head.x >= n || head.y >= n || snake.contains(head) || walls.contains(head)) {
      timer?.cancel();
      HapticFeedback.heavyImpact();
      setState(() => dead = true);
      widget.onDone?.call(score, level);
      return;
    }
    snake.insert(0, head);
    if (head == food) {
      foods++;
      score += level;
      if (foods % 5 == 0 && level < 10) {
        level++;
        _makeWalls();
        flash = 'Level $level';
        HapticFeedback.mediumImpact();
        Future.delayed(const Duration(milliseconds: 1400), () { if (mounted) setState(() => flash = null); });
        _runTimer();
      }
      _food();
    } else {
      snake.removeLast();
    }
    setState(() {});
  }

  void _steer(Point<int> d) {
    if (d.x == -dir.x && d.y == -dir.y) return;
    dir = d;
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [Text('Level $level  ·  Score $score', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const Spacer(), TextButton(onPressed: _start, child: const Text('Start again', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: level >= 10 ? 1 : (foods % 5) / 5, minHeight: 6, backgroundColor: hair, color: brand)),
          const SizedBox(height: 10),
          if (dead) Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity, decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(14)), child: Text('Game over at level $level. You scored $score', style: const TextStyle(fontWeight: FontWeight.w800))),
          AspectRatio(
            aspectRatio: 1,
            child: GestureDetector(
              onPanUpdate: (d) {
                if (d.delta.dx.abs() > d.delta.dy.abs()) {
                  _steer(Point(d.delta.dx > 0 ? 1 : -1, 0));
                } else {
                  _steer(Point(0, d.delta.dy > 0 ? 1 : -1));
                }
              },
              child: Stack(children: [
                Container(
                  decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.4)),
                  child: CustomPaint(size: Size.infinite, painter: _SnakePainter(snake, food, n, walls)),
                ),
                if (flash != null) Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12), decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.4)), child: Text(flash!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          DPad(onUp: () => _steer(const Point(0, -1)), onDown: () => _steer(const Point(0, 1)), onLeft: () => _steer(const Point(-1, 0)), onRight: () => _steer(const Point(1, 0))),
        ]),
      );
}

class _SnakePainter extends CustomPainter {
  final List<Point<int>> snake;
  final Point<int> food;
  final int n;
  final Set<Point<int>> walls;
  _SnakePainter(this.snake, this.food, this.n, this.walls);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / n;
    for (final w in walls) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w.x * c + 1, w.y * c + 1, c - 2, c - 2), Radius.circular(c * .2)), Paint()..color = brandDeep);
    }
    canvas.drawCircle(Offset(food.x * c + c / 2, food.y * c + c / 2), c * .38, Paint()..color = brand);
    for (var i = 0; i < snake.length; i++) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(snake[i].x * c + 1.5, snake[i].y * c + 1.5, c - 3, c - 3), Radius.circular(c * .3));
      canvas.drawRRect(r, Paint()..color = i == 0 ? ink : inkSoft);
    }
  }

  @override
  bool shouldRepaint(covariant _SnakePainter old) => true;
}

/// On-screen arrow controller.
class DPad extends StatelessWidget {
  final VoidCallback onUp, onDown, onLeft, onRight;
  const DPad({required this.onUp, required this.onDown, required this.onLeft, required this.onRight, super.key});

  Widget _b(IconData i, VoidCallback f) => GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); f(); },
        child: Container(
          width: 64, height: 64, alignment: Alignment.center,
          decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(20)),
          child: Icon(i, color: brand, size: 34),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        _b(Icons.keyboard_arrow_up_rounded, onUp),
        const SizedBox(height: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          _b(Icons.keyboard_arrow_left_rounded, onLeft),
          const SizedBox(width: 72),
          _b(Icons.keyboard_arrow_right_rounded, onRight),
        ]),
        const SizedBox(height: 8),
        _b(Icons.keyboard_arrow_down_rounded, onDown),
      ]);
}

// ───────────── 2048 ─────────────
class Game2048 extends StatefulWidget {
  final GameDone? onDone;
  const Game2048({this.onDone, super.key});
  @override
  State<Game2048> createState() => _Game2048State();
}

class _Game2048State extends State<Game2048> {
  List<List<int>> g = [];
  int score = 0;
  bool over = false;
  final rnd = math.Random();

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    g = List.generate(4, (_) => List.filled(4, 0));
    score = 0;
    over = false;
    _add();
    _add();
    setState(() {});
  }

  void _add() {
    final e = <Point<int>>[for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) if (g[r][c] == 0) Point(r, c)];
    if (e.isEmpty) return;
    final p = e[rnd.nextInt(e.length)];
    g[p.x][p.y] = rnd.nextInt(10) == 0 ? 4 : 2;
  }

  List<int> _slide(List<int> row) {
    final v = row.where((x) => x != 0).toList(), o = <int>[];
    for (var i = 0; i < v.length; i++) {
      if (i + 1 < v.length && v[i] == v[i + 1]) {
        o.add(v[i] * 2);
        score += v[i] * 2;
        i++;
      } else {
        o.add(v[i]);
      }
    }
    while (o.length < 4) { o.add(0); }
    return o;
  }

  void _move(int dr, int dc) {
    if (over) return;
    final before = [for (final r in g) [...r]];
    for (var i = 0; i < 4; i++) {
      final line = [for (var j = 0; j < 4; j++) dr != 0 ? g[dr > 0 ? 3 - j : j][i] : g[i][dc > 0 ? 3 - j : j]];
      final s = _slide(line);
      for (var j = 0; j < 4; j++) {
        if (dr != 0) { g[dr > 0 ? 3 - j : j][i] = s[j]; } else { g[i][dc > 0 ? 3 - j : j] = s[j]; }
      }
    }
    var changed = false;
    for (var r = 0; r < 4; r++) { for (var c = 0; c < 4; c++) { if (before[r][c] != g[r][c]) changed = true; } }
    if (changed) {
      HapticFeedback.selectionClick();
      _add();
      if (!_canMove()) {
        over = true;
        final top = g.expand((r) => r).reduce(math.max);
        widget.onDone?.call(score, (math.log(top) / math.ln2).round());
      }
    }
    setState(() {});
  }

  bool _canMove() {
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        if (g[r][c] == 0) return true;
        if (c < 3 && g[r][c] == g[r][c + 1]) return true;
        if (r < 3 && g[r][c] == g[r + 1][c]) return true;
      }
    }
    return false;
  }

  Color _col(int v) => switch (v) { 0 => hair, 2 => butter, 4 => sage, 8 => sky, 16 => blush, 32 => brand, 64 => brandDeep, _ => ink };

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [Text('Score  $score', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const Spacer(), TextButton(onPressed: _reset, child: const Text('Start again', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          if (over) Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity, decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(14)), child: Text('No more moves. You scored $score', style: const TextStyle(fontWeight: FontWeight.w800))),
          AspectRatio(
            aspectRatio: 1,
            child: GestureDetector(
              onPanEnd: (d) {
                final v = d.velocity.pixelsPerSecond;
                if (v.distance < 100) return;
                if (v.dx.abs() > v.dy.abs()) { _move(0, v.dx > 0 ? 1 : -1); } else { _move(v.dy > 0 ? 1 : -1, 0); }
              },
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.4)),
                child: GridView.count(
                  crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final row in g)
                      for (final v in row)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160), alignment: Alignment.center,
                          decoration: BoxDecoration(color: _col(v), borderRadius: BorderRadius.circular(12)),
                          child: v == 0 ? null : Text('$v', style: TextStyle(fontWeight: FontWeight.w800, fontSize: v > 999 ? 18 : 24, color: v >= 32 ? paper : ink)),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          DPad(onUp: () => _move(-1, 0), onDown: () => _move(1, 0), onLeft: () => _move(0, -1), onRight: () => _move(0, 1)),
        ]),
      );
}

// ───────────── Tic-Tac-Toe ─────────────
class TicTacToe extends StatefulWidget {
  final GameDone? onDone;
  const TicTacToe({this.onDone, super.key});
  @override
  State<TicTacToe> createState() => _TicTacToeState();
}

class _TicTacToeState extends State<TicTacToe> {
  List<String> b = List.filled(9, '');
  int wins = 0, losses = 0, draws = 0, streak = 0;
  String? result; // 'X', 'O' or 'draw'
  static const lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]];

  String? _winner(List<String> x) {
    for (final l in lines) {
      if (x[l[0]] != '' && x[l[0]] == x[l[1]] && x[l[1]] == x[l[2]]) return x[l[0]];
    }
    return x.contains('') ? null : 'draw';
  }

  int? _find(String who) {
    for (final l in lines) {
      final v = [b[l[0]], b[l[1]], b[l[2]]];
      if (v.where((e) => e == who).length == 2 && v.contains('')) return l[v.indexOf('')];
    }
    return null;
  }

  void _end(String r) {
    result = r;
    if (r == 'X') {
      wins++;
      streak++;
      widget.onDone?.call(streak * 10, streak);
    } else if (r == 'O') {
      losses++;
      streak = 0;
    } else {
      draws++;
    }
  }

  void _tap(int i) {
    if (result != null || b[i] != '') return;
    HapticFeedback.selectionClick();
    setState(() {
      b[i] = 'X';
      var w = _winner(b);
      if (w != null) { _end(w); return; }
      final free = [for (var k = 0; k < 9; k++) if (b[k] == '') k];
      final m = _find('O') ?? _find('X') ?? (b[4] == '' ? 4 : free[math.Random().nextInt(free.length)]);
      b[m] = 'O';
      w = _winner(b);
      if (w != null) _end(w);
    });
  }

  void _reset() => setState(() { b = List.filled(9, ''); result = null; });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [Text('Won $wins  ·  Lost $losses  ·  Draw $draws', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)), const Spacer(), TextButton(onPressed: _reset, child: const Text('New round', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          if (result != null) Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity, decoration: BoxDecoration(color: result == 'X' ? sage : result == 'O' ? blush : butter, borderRadius: BorderRadius.circular(14)), child: Text(result == 'X' ? 'You win!' : result == 'O' ? 'The computer wins' : 'A draw', style: const TextStyle(fontWeight: FontWeight.w800))),
          AspectRatio(
            aspectRatio: 1,
            child: GridView.count(
              crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 9; i++)
                  GestureDetector(
                    onTap: () => _tap(i),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: b[i] == 'X' ? butter : b[i] == 'O' ? sage : card, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.3)),
                      child: Text(b[i], style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      );
}

// ───────────── Header tools ─────────────
void showNotepad(BuildContext context, CrmStore crm) {
  final c = TextEditingController(text: crm.notepad);
  showModalBottomSheet(
    context: context, isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Notepad', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Saved on this phone.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 12),
        TextField(controller: c, maxLines: 9, decoration: const InputDecoration(hintText: 'Jot something down…')),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () { crm.saveNotepad(c.text); Navigator.pop(ctx); }, child: const Text('Save'))),
      ]),
    ),
  );
}

void showAccessibility(BuildContext context, CrmStore crm) => showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: crm,
        builder: (_, __) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Accessibility & display', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Larger text', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Increase text size across the app'), value: crm.largeText, activeThumbColor: brand, onChanged: (v) => crm.setPref(large: v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Reduce motion', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Turn off sliding and fading effects'), value: crm.reduceMotion, activeThumbColor: brand, onChanged: (v) => crm.setPref(motion: v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Easier on the eyes at night'), value: crm.darkMode, activeThumbColor: brand, onChanged: (v) => crm.setPref(dark: v)),
          ]),
        ),
      ),
    );

/// Rush Hour, Break Time, Prayer Time... what the floor is called to.
void showFloorCalls(BuildContext context, CrmStore crm, String who) => showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: crm,
        builder: (_, __) {
          final items = crm.list('moments').where((m) => m['is_active'] != 'No').toList();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Call the floor', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const Text('Everyone sees a banner until it ends.', style: TextStyle(color: Colors.black54)),
              const SizedBox(height: 12),
              if (crm.floorCall != null)
                Container(
                  padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 12), width: double.infinity,
                  decoration: BoxDecoration(color: butter, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(child: Text('Live: ${crm.floorCall!['message']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    TextButton(onPressed: () { crm.callFloor(null); crm.log(who, 'Ended', 'Floor call'); }, child: const Text('End', style: TextStyle(color: ink, fontWeight: FontWeight.w800))),
                  ]),
                ),
              for (final m in items)
                Column(children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${m['minutes']} min  ·  ${m['message']}'),
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(72, 42)),
                      onPressed: () {
                        crm.callFloor({'name': m['name'], 'message': m['message'], 'tone': m['tone'], 'until': DateTime.now().add(Duration(minutes: ((m['minutes'] ?? 5) as num).toInt())).toIso8601String(), 'by': who});
                        crm.log(who, 'Started', '${m['name']} for ${m['minutes']} min');
                        Navigator.pop(ctx);
                      },
                      child: const Text('Start'),
                    ),
                  ),
                  const Divider(),
                ]),
              if (items.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No moments are switched on. Add them under Floor Decorum.')),
            ]),
          );
        },
      ),
    );

/// Banner shown to everyone while a floor call is live.
class FloorBanner extends StatefulWidget {
  final CrmStore crm;
  const FloorBanner(this.crm, {super.key});
  @override
  State<FloorBanner> createState() => _FloorBannerState();
}

class _FloorBannerState extends State<FloorBanner> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.crm.floorCall;
    if (c == null) return const SizedBox();
    final left = DateTime.parse(c['until']).difference(DateTime.now());
    if (left.isNegative) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.crm.callFloor(null));
      return const SizedBox();
    }
    final mm = left.inMinutes.toString().padLeft(2, '0'), ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.4)),
      child: Row(children: [
        const Icon(Icons.campaign_rounded), const SizedBox(width: 10),
        Expanded(child: Text('${c['message']}', style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: .3))),
        Text('$mm:$ss', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ]),
    );
  }
}
