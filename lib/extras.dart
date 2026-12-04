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
          Column(children: [
            ListTile(contentPadding: EdgeInsets.zero, leading: Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: butter, borderRadius: BorderRadius.circular(13), border: Border.all(color: ink, width: 1.2)), child: const Icon(Icons.tag, size: 20)), title: Text(c, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(last('ch:$c'), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => open('ch:$c', '# $c')),
            const Divider(),
          ]),
        const SectionTitle('Direct messages'),
        if (others.isEmpty) const EmptyState(Icons.chat_bubble_outline, 'No colleagues to message yet.'),
        for (final u in others)
          Column(children: [
            ListTile(contentPadding: EdgeInsets.zero, leading: Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(13), border: Border.all(color: ink, width: 1.2)), child: Text(u.name[0].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800))), title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(last(dmKey(me, u)), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => open(dmKey(me, u), u.name)),
            const Divider(),
          ]),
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

// ───────────── Games: Memory and Snake ─────────────
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Games'),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
          const Text('A few minutes of something that is not a call.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 14),
          for (final g in [('Memory', 'Match the pairs', Icons.grid_view_rounded, sage, const MemoryGame()), ('Snake', 'Swipe to steer', Icons.timeline, butter, const SnakeGame())])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Tile(
                color: g.$4, padding: const EdgeInsets.all(20),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: paper, appBar: topBar(context, g.$1), body: SafeArea(child: g.$5)))),
                child: Row(children: [
                  Icon(g.$3, size: 34), const SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.$1, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), Text(g.$2)])),
                  const Icon(Icons.arrow_outward),
                ]),
              ),
            ),
        ]),
      );
}

class MemoryGame extends StatefulWidget {
  const MemoryGame({super.key});
  @override
  State<MemoryGame> createState() => _MemoryState();
}

class _MemoryState extends State<MemoryGame> {
  static const icons = [Icons.star, Icons.favorite, Icons.bolt, Icons.cloud, Icons.pets, Icons.rocket_launch, Icons.local_cafe, Icons.music_note];
  late List<int> cards;
  final shown = <int>{}, matched = <int>{};
  int moves = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() => setState(() {
        cards = [...List.generate(8, (i) => i), ...List.generate(8, (i) => i)]..shuffle(math.Random());
        shown.clear();
        matched.clear();
        moves = 0;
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
          Row(children: [Text('Moves  $moves', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const Spacer(), TextButton(onPressed: _reset, child: const Text('Start again', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          if (matched.length == 16) Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity, decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(14)), child: Text('Done in $moves moves', style: const TextStyle(fontWeight: FontWeight.w800))),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10),
              itemCount: 16,
              itemBuilder: (_, i) {
                final up = shown.contains(i) || matched.contains(i);
                return GestureDetector(
                  onTap: () => _tap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    decoration: BoxDecoration(color: matched.contains(i) ? sage : up ? butter : ink, borderRadius: BorderRadius.circular(16), border: Border.all(color: ink, width: 1.2)),
                    child: Icon(up ? icons[cards[i]] : Icons.help_outline_rounded, color: up ? ink : brand, size: 30),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

class SnakeGame extends StatefulWidget {
  const SnakeGame({super.key});
  @override
  State<SnakeGame> createState() => _SnakeState();
}

class _SnakeState extends State<SnakeGame> {
  static const n = 16;
  List<Point<int>> snake = [];
  Point<int> food = const Point(8, 8), dir = const Point(1, 0);
  Timer? timer;
  int score = 0;
  bool dead = false;
  final rnd = math.Random();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _start() {
    timer?.cancel();
    snake = [const Point(5, 8), const Point(4, 8), const Point(3, 8)];
    dir = const Point(1, 0);
    score = 0;
    dead = false;
    _food();
    timer = Timer.periodic(const Duration(milliseconds: 170), (_) => _tick());
    setState(() {});
  }

  void _food() {
    do {
      food = Point(rnd.nextInt(n), rnd.nextInt(n));
    } while (snake.contains(food));
  }

  void _tick() {
    final head = Point(snake.first.x + dir.x, snake.first.y + dir.y);
    if (head.x < 0 || head.y < 0 || head.x >= n || head.y >= n || snake.contains(head)) {
      timer?.cancel();
      HapticFeedback.heavyImpact();
      setState(() => dead = true);
      return;
    }
    snake.insert(0, head);
    if (head == food) {
      score++;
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
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [Text('Score  $score', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const Spacer(), TextButton(onPressed: _start, child: const Text('Start again', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
          if (dead) Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), width: double.infinity, decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(14)), child: Text('Game over. You scored $score', style: const TextStyle(fontWeight: FontWeight.w800))),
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
              child: Container(
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.4)),
                child: CustomPaint(painter: _SnakePainter(snake, food, n)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Swipe on the board to steer.', style: TextStyle(color: Colors.black54)),
        ]),
      );
}

class _SnakePainter extends CustomPainter {
  final List<Point<int>> snake;
  final Point<int> food;
  final int n;
  _SnakePainter(this.snake, this.food, this.n);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / n;
    canvas.drawCircle(Offset(food.x * c + c / 2, food.y * c + c / 2), c * .38, Paint()..color = brand);
    for (var i = 0; i < snake.length; i++) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(snake[i].x * c + 1.5, snake[i].y * c + 1.5, c - 3, c - 3), Radius.circular(c * .3));
      canvas.drawRRect(r, Paint()..color = i == 0 ? ink : inkSoft);
    }
  }

  @override
  bool shouldRepaint(covariant _SnakePainter old) => true;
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
            const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.dark_mode_outlined), title: Text('Dark mode'), subtitle: Text('Coming in the next version')),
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
