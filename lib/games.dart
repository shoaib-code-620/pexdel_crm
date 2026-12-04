import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'extras.dart';
import 'store.dart';
import 'theme.dart';

/// The solo games, in the order they appear.
const _solo = <(String, String, String, IconData, Color)>[
  ('snake', 'Snake', 'Ten levels. Faster, with stones from level 3', Icons.timeline, butter),
  ('memory', 'Memory', 'Match the pairs, more cards each level', Icons.grid_view_rounded, sage),
  ('2048', '2048', 'Slide and merge the tiles', Icons.apps_rounded, blush),
  ('ttt', 'Tic-Tac-Toe', 'Win in a row to build a streak', Icons.close_rounded, sky),
];

const _xpPerLevel = 150;
String _today() => DateFormat('yyyy-MM-dd').format(DateTime.now());

/// Scores and levels worked out from the stored runs.
class _Board {
  final CrmStore crm;
  _Board(this.crm);

  List<Rec> get runs => crm.list('scores');

  /// Best score of one person in one game.
  int best(String game, String user) => runs.where((r) => r['game'] == game && r['user'] == user).fold(0, (a, r) => a > (r['score'] as num).toInt() ? a : (r['score'] as num).toInt());
  int bestLevel(String game, String user) => runs.where((r) => r['game'] == game && r['user'] == user).fold(0, (a, r) => a > (r['level'] as num).toInt() ? a : (r['level'] as num).toInt());

  /// Everyone's points: the sum of their best score in each solo game.
  int points(String user) => _solo.fold(0, (a, g) => a + best(g.$1, user));
  int levelOf(String user) => 1 + points(user) ~/ _xpPerLevel;

  List<MapEntry<String, int>> ranking(String game, List<String> people) {
    final l = [for (final p in people) MapEntry(p, game == 'all' ? points(p) : best(game, p))]..sort((a, b) => b.value.compareTo(a.value));
    return l;
  }

  // ----- team game
  int goal() => ((crm.rules['team_rush_goal'] ?? 1000) as num).toInt();
  int pool(String day) => runs.where((r) => r['game'] == 'team_rush' && '${r['createdAt']}'.startsWith(day)).fold(0, (a, r) => a + (r['score'] as num).toInt());
  int playsToday(String user) => runs.where((r) => r['game'] == 'team_rush' && r['user'] == user && '${r['createdAt']}'.startsWith(_today())).length;

  /// Days in a row the team reached its goal (today counts once it is reached).
  int streak() {
    var d = DateTime.now();
    var n = 0;
    if (pool(DateFormat('yyyy-MM-dd').format(d)) >= goal()) n++;
    d = d.subtract(const Duration(days: 1));
    while (pool(DateFormat('yyyy-MM-dd').format(d)) >= goal()) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }
}

class GamesScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const GamesScreen(this.s, this.crm, {super.key});
  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  String view = 'all';

  void _open(String game, String title, Widget Function(GameDone done) build) {
    final me = widget.s.me!.name;
    Navigator.push(context, MaterialPageRoute(builder: (ctx) {
      void done(int score, int level) {
        final b = _Board(widget.crm);
        final before = b.best(game, me);
        widget.crm.addScore(game, me, score, level);
        if (score > before && score > 0 && ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('New personal best: $score')));
        }
      }

      return Scaffold(backgroundColor: paper, appBar: topBar(ctx, title), body: SafeArea(child: build(done)));
    }));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, crm = widget.crm;
    final me = s.me!.name;
    final people = s.users.where((u) => u.active).map((u) => u.name).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Games'),
      body: ListenableBuilder(
        listenable: crm,
        builder: (_, __) {
          final b = _Board(crm);
          final pts = b.points(me), lvl = b.levelOf(me);
          final rank = b.ranking('all', people).indexWhere((e) => e.key == me) + 1;
          final pool = b.pool(_today()), goal = b.goal();
          final left = 3 - b.playsToday(me);
          final board = b.ranking(view, people).where((e) => e.value > 0).take(10).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
            // ── your level
            Tile(
              color: ink, padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 58, height: 58, alignment: Alignment.center, decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18), border: Border.all(color: paper, width: 1.4)), child: Text('$lvl', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Player level $lvl', style: const TextStyle(color: paper, fontSize: 18, fontWeight: FontWeight.w700)),
                    Text('$pts points${rank > 0 && pts > 0 ? '  ·  rank #$rank on the team' : ''}', style: TextStyle(color: paper.withValues(alpha: .65))),
                  ])),
                ]),
                const SizedBox(height: 14),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (pts % _xpPerLevel) / _xpPerLevel, minHeight: 8, backgroundColor: paper.withValues(alpha: .18), color: brand)),
                const SizedBox(height: 6),
                Text('${_xpPerLevel - pts % _xpPerLevel} points to level ${lvl + 1}', style: TextStyle(color: paper.withValues(alpha: .55), fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 10),
            // ── team game
            Tile(
              color: sage, padding: const EdgeInsets.all(20),
              onTap: left <= 0 ? null : () => _open('team_rush', 'Team Rush', (done) => TeamRushGame(onDone: done, pool: pool, goal: goal)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.groups_2_rounded, size: 28),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Team Rush', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
                  if (b.streak() > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(20)), child: Text('${b.streak()} day streak', style: const TextStyle(color: paper, fontWeight: FontWeight.w700, fontSize: 12))),
                ]),
                const SizedBox(height: 4),
                const Text('Everyone taps for 20 seconds. All the taps go into one team total for today.'),
                const SizedBox(height: 14),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (pool / goal).clamp(0, 1).toDouble(), minHeight: 10, backgroundColor: paper.withValues(alpha: .6), color: ink)),
                const SizedBox(height: 8),
                Row(children: [
                  Text('$pool of $goal taps today', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text(pool >= goal ? 'Goal reached' : left <= 0 ? 'You are done for today' : '$left ${left == 1 ? 'turn' : 'turns'} left', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
            const SectionTitle('Play'),
            for (final g in _solo)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Tile(
                  color: g.$5, padding: const EdgeInsets.all(18),
                  onTap: () => _open(g.$1, g.$2, (done) => switch (g.$1) { 'snake' => SnakeGame(onDone: done), 'memory' => MemoryGame(onDone: done), '2048' => Game2048(onDone: done), _ => TicTacToe(onDone: done) }),
                  child: Row(children: [
                    Icon(g.$4, size: 30), const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(g.$3, style: const TextStyle(fontSize: 12.5)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${b.best(g.$1, me)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const Text('your best', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                    ]),
                  ]),
                ),
              ),
            // ── scoreboard
            const SectionTitle('Scoreboard'),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final c in [('all', 'Team total'), ..._solo.map((g) => (g.$1, g.$2))])
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(c.$2), selected: view == c.$1, onSelected: (_) => setState(() => view = c.$1))),
              ]),
            ),
            const SizedBox(height: 8),
            if (board.isEmpty) const EmptyState(Icons.emoji_events_outlined, 'No scores yet. Be the first on the board.'),
            for (var i = 0; i < board.length; i++)
              Column(children: [
                Container(
                  color: board[i].key == me ? butter.withValues(alpha: .45) : Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  child: Row(children: [
                    SizedBox(width: 34, child: i < 3 ? Icon(Icons.emoji_events_rounded, color: [const Color(0xFFD9A400), const Color(0xFF9AA0A6), const Color(0xFFB0703B)][i]) : Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black54))),
                    Expanded(child: Text(board[i].key == me ? '${board[i].key} (you)' : board[i].key, style: const TextStyle(fontWeight: FontWeight.w700))),
                    if (view != 'all' && view != 'ttt') Padding(padding: const EdgeInsets.only(right: 12), child: Text('level ${b.bestLevel(view, board[i].key)}', style: const TextStyle(color: Colors.black54, fontSize: 12.5))),
                    if (view == 'all') Padding(padding: const EdgeInsets.only(right: 12), child: Text('level ${b.levelOf(board[i].key)}', style: const TextStyle(color: Colors.black54, fontSize: 12.5))),
                    Text('${board[i].value}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ]),
                ),
                const Divider(),
              ]),
            const SizedBox(height: 10),
            Text('Scores are saved on this phone for now. Once the CRM API is connected they are shared across the whole team.', style: TextStyle(color: Colors.black.withValues(alpha: .45), fontSize: 12)),
          ]);
        },
      ),
    );
  }
}

/// A 20 second tap challenge. Every tap goes into the team's total for the day.
class TeamRushGame extends StatefulWidget {
  final GameDone onDone;
  final int pool, goal;
  const TeamRushGame({required this.onDone, required this.pool, required this.goal, super.key});
  @override
  State<TeamRushGame> createState() => _TeamRushState();
}

class _TeamRushState extends State<TeamRushGame> {
  static const secs = 20;
  int left = secs, taps = 0;
  bool running = false, finished = false;
  Timer? t;

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  void _begin() {
    setState(() { running = true; left = secs; taps = 0; });
    t = Timer.periodic(const Duration(seconds: 1), (x) {
      if (left <= 1) {
        x.cancel();
        setState(() { left = 0; running = false; finished = true; });
        HapticFeedback.heavyImpact();
        widget.onDone(taps, 1);
      } else {
        setState(() => left--);
      }
    });
  }

  void _tap() {
    if (!running) return;
    HapticFeedback.selectionClick();
    setState(() => taps++);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.pool + (finished ? taps : 0) + (running ? taps : 0);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Tile(
          color: sage, padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Team total today: $total / ${widget.goal}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (total / widget.goal).clamp(0, 1).toDouble(), minHeight: 10, backgroundColor: paper.withValues(alpha: .6), color: ink)),
          ]),
        ),
        const Spacer(),
        Text(finished ? 'You added $taps taps' : running ? '$left s' : 'Ready?', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
        if (running) Text('$taps taps', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black54)),
        const SizedBox(height: 24),
        GestureDetector(
          onTapDown: (_) => running ? _tap() : null,
          onTap: running || finished ? null : _begin,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: 210, height: 210, alignment: Alignment.center,
            decoration: BoxDecoration(color: running ? brand : ink, shape: BoxShape.circle, border: Border.all(color: ink, width: 2)),
            child: Text(finished ? 'Done' : running ? 'TAP' : 'Start', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: running ? ink : paper)),
          ),
        ),
        const Spacer(),
        Text(finished ? 'Nice. Your taps are in the team total. Come back for your next turn.' : 'Tap as fast as you can for $secs seconds.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
      ]),
    );
  }
}
