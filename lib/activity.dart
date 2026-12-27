import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'coin_hud.dart';
import 'shop.dart';
import 'ui.dart';
import 'wallet.dart';
import 'play.dart';

const mint = Color(0xff98f5dd),
    secondary = Color(0xffbdd6da),
    paper = Color(0xff092329);
const starters = {
  'Water plants': Icons.spa_outlined,
  'Feed the cat': Icons.pets,
  'Change sheets': Icons.bed_outlined,
  'Clean filter': Icons.air,
  'Call home': Icons.call_outlined,
};
List<Map> events(Map m) =>
    List<Map>.from(m['events'])..sort((a, b) => b['at'].compareTo(a['at']));
DateTime dateOf(Map e) => DateTime.fromMillisecondsSinceEpoch(e['at']);
String ago(Duration diff, bool seconds) {
  if (diff.isNegative) return 'Clock changed';
  if (diff.inSeconds < 60 && !seconds) return 'Just now';
  if (seconds && diff.inMinutes < 1) return '${diff.inSeconds}s';
  return [
    if (diff.inDays > 0) '${diff.inDays}d',
    if (diff.inHours > 0) '${diff.inHours % 24}h',
    '${diff.inMinutes % 60}m',
    if (seconds) '${diff.inSeconds % 60}s',
  ].join(' ');
}

Duration? average(Map m) {
  final a = events(m);
  return a.length < 2
      ? null
      : dateOf(a.first).difference(dateOf(a.last)) ~/ (a.length - 1);
}

Future<String> createTracker(Wallet w, String name) => w.change((s, l) {
  final id = uid();
  l.insert(0, {'name': name, 'id': id, 'events': []});
  return id;
});
Future<String?> stamp(Wallet w, String tracker, DateTime instant) =>
    w.change((s, l) {
      final m = l.where((e) => e['id'] == tracker).firstOrNull;
      if (m == null || instant.isAfter(DateTime.now())) return null;
      final a = events(m);
      if (a.isNotEmpty &&
          instant.difference(dateOf(a.first)).inMilliseconds.abs() < 1000) {
        return null;
      }
      final id = uid();
      m['events'] = [
        {'id': id, 'at': instant.millisecondsSinceEpoch},
        ...a,
      ];
      if (m['paid'] != w.today && dayKey(instant) == w.today) {
        w.reward(s);
        m['paid'] = w.today;
      }
      return id;
    });
Future<void> revise(Wallet w, String tracker, String id, [DateTime? time]) =>
    w.change((s, l) {
      final m = l.where((e) => e['id'] == tracker).firstOrNull;
      if (m == null) return;
      final a = events(m);
      if (time == null) {
        a.removeWhere((e) => e['id'] == id);
      } else if (!time.isAfter(DateTime.now())) {
        for (final e in a) {
          if (e['id'] == id) e['at'] = time.millisecondsSinceEpoch;
        }
      }
      m['events'] = a;
    });

class Dial extends CustomPainter {
  final Color tint;
  final double value;
  Dial(this.tint, this.value);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide * .46;
    final brush = Paint()..strokeCap = StrokeCap.round;
    Offset at(double f, double length) =>
        c + Offset.fromDirection(2 * math.pi * f - math.pi / 2, length);
    for (int i = 0; i < 60; i++) {
      brush
        ..strokeWidth = r * .035
        ..color = i / 60 <= value ? tint : Colors.white24;
      canvas.drawLine(
        at(i / 60, r),
        at(i / 60, r * (i % 5 == 0 ? 0.80 : 0.92)),
        brush,
      );
    }
    canvas.drawCircle(at(value, .80 * r), r * .09, Paint()..color = tint);
  }

  @override
  bool shouldRepaint(Dial old) => old.tint != tint || old.value != value;
}

Future<void> initialize(Wallet w) async {}

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Wallet get w => widget.w;

  late final Timer ticker;
  final now = ValueNotifier(DateTime.now());
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => now.value = DateTime.now(),
    );
  }

  @override
  void dispose() {
    ticker.cancel();
    now.dispose();
    super.dispose();
  }

  Future<void> edit([Map? m]) async {
    String name = m?['name'] ?? '';
    final result = await form<String>(
      context,
      m == null ? 'New tracker' : 'Rename tracker',
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          input('Activity', name, (v) => set(() => name = v)),
          FilledButton(
            onPressed: name.trim().isEmpty
                ? null
                : () => Navigator.pop(c, name.trim()),
            child: Text(m == null ? 'Create tracker' : 'Save'),
          ),
          if (m != null)
            TextButton(
              onPressed: () async {
                if (await confirm(c, 'Delete tracker and all events?') &&
                    c.mounted) {
                  Navigator.pop(c, '');
                }
              },
              child: const Text('Delete tracker'),
            ),
        ],
      ),
    );
    if (result == null) return;
    if (m == null) {
      await createTracker(w, result);
    } else if (result.isEmpty) {
      await w.remove(m['id']);
    } else {
      await w.change((s, l) {
        l.firstWhere((e) => e['id'] == m['id'])['name'] = result;
      });
    }
  }

  Future<void> logNow(String id) async {
    final key = await stamp(w, id, DateTime.now());
    if (!mounted || key == null) return;
    now.value = DateTime.now();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Event recorded'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => revise(w, id, key),
          ),
        ),
      );
  }

  Future<void> adjust(BuildContext c, String tracker, [Map? e]) async {
    final current = DateTime.now();
    final initial = e == null ? current : dateOf(e);
    final date = await showDatePicker(
      context: c,
      firstDate: DateTime(1900),
      lastDate: current,
      initialDate: initial.isAfter(current) ? current : initial,
    );
    if (date == null || !c.mounted) return;
    final time = await showTimePicker(
      context: c,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !c.mounted) return;
    final at = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (at.isAfter(DateTime.now())) {
      await showDialog<void>(
        context: c,
        builder: (ctx) => AlertDialog(
          title: const Text('Pick a past time'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    if (e == null) {
      await stamp(w, tracker, at);
    } else {
      await revise(w, tracker, e['id'], at);
    }
  }

  void history(String id) => form(
    context,
    'Event log',
    (c, set) => ListenableBuilder(
      listenable: w,
      builder: (ctx, _) {
        final m = w.groups.firstWhere((e) => e['id'] == id);
        final a = events(m);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(m['name'], style: txt(19, w.tone)),
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: () => adjust(c, id),
                  icon: const Icon(Icons.add),
                  label: const Text('Add past event'),
                ),
                if (w.active(Item.toolC))
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: [
                            m['name'],
                            for (final e in a)
                              dateOf(e).toUtc().toIso8601String(),
                          ].join('\n'),
                        ),
                      );
                      if (c.mounted) {
                        Navigator.pop(c);
                        toast(context, 'Event log copied');
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy log'),
                  ),
              ],
            ),
            if (a.isEmpty) const Text('No events yet.'),
            for (final e in a)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit_calendar_outlined),
                title: Text(dayKey(dateOf(e))),
                subtitle: Text(dateOf(e).toString().substring(11, 19)),
                onTap: () => adjust(c, id, e),
                trailing: IconButton(
                  tooltip: 'Delete event',
                  onPressed: () async {
                    if (await confirm(c, 'Delete this event?')) {
                      await revise(w, id, e['id']);
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
        );
      },
    ),
  );

  Widget tile(Map m) {
    final a = events(m);
    final avg = w.active(Item.toolA) ? average(m) : null;
    final seconds = w.active(Item.toolB);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Color.alphaBlend(w.tone.withValues(alpha: .46), paper),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(starters[m['name']] ?? Icons.timer_outlined, color: mint),
              space,
              Expanded(child: Text(m['name'], style: txt(21, Colors.white))),
              IconButton(
                tooltip: 'Edit tracker',
                onPressed: () => edit(m),
                icon: const Icon(Icons.more_horiz, color: secondary),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: now,
                  builder: (_, time, child) {
                    final diff = a.isEmpty
                        ? Duration.zero
                        : time.difference(dateOf(a.first));
                    return Row(
                      children: [
                        CustomPaint(
                          painter: Dial(
                            w.mark(mint),
                            diff.isNegative
                                ? 0
                                : diff.inSeconds % 86400 / 86400,
                          ),
                          size: const Size(47, 47),
                        ),
                        space,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  a.isEmpty ? 'Ready' : ago(diff, seconds),
                                  style: txt(26, Colors.white),
                                ),
                              ),
                              if (a.isNotEmpty)
                                Text(
                                  '${dayKey(dateOf(a.first))}  ${TimeOfDay.fromDateTime(dateOf(a.first)).format(context)}',
                                  style: txt(13, secondary, 650),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              space,
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: mint,
                  foregroundColor: paper,
                  padding: const EdgeInsets.all(14),
                ),
                onPressed: () => logNow(m['id']),
                child: const Text('Tap'),
              ),
            ],
          ),
          if (avg != null)
            Text(
              'Average interval · ${ago(avg, true)}',
              style: txt(13, secondary),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: mint),
              onPressed: () => history(m['id']),
              icon: const Icon(Icons.history),
              label: Text('Log · ${a.length}'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = w.groups;
    final suggestions = starters.keys.where(
      (name) => !list.any((m) => m['name'] == name),
    );
    return Scaffold(
      backgroundColor: w.surface(paper),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 6),
              child: Row(
                children: [
                  const Icon(Icons.touch_app_rounded, color: mint, size: 28),
                  space,
                  Expanded(
                    child: Text('LastTap', style: txt(26, Colors.white, 950)),
                  ),
                  CoinButton(w, () => openShop(context, w, widget.p)),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: pad,
                itemCount: list.length + 2,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return list.isEmpty
                        ? Column(
                            children: [
                              gap,
                              ValueListenableBuilder(
                                valueListenable: now,
                                builder: (_, time, child) => CustomPaint(
                                  painter: Dial(w.mark(mint), time.second / 60),
                                  child: SizedBox.square(
                                    dimension: 180,
                                    child: Center(
                                      child: Text(
                                        '${time.hour.toString().padLeft(2, "0")}:${time.minute.toString().padLeft(2, "0")}',
                                        style: txt(31, mint),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              gap,
                              Text(
                                'When did I last…',
                                style: txt(30, Colors.white, 950),
                              ),
                              gap,
                              Text(
                                'Choose an activity, then tap each time you do it.',
                                textAlign: TextAlign.center,
                                style: txt(16, secondary, 600),
                              ),
                              gap,
                            ],
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              'Since your last tap',
                              style: txt(23, secondary),
                            ),
                          );
                  }
                  if (i <= list.length) return tile(list[i - 1]);
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final name in suggestions)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: mint,
                            side: const BorderSide(color: Color(0xff376367)),
                          ),
                          onPressed: () => createTracker(w, name),
                          icon: Icon(starters[name], size: 18),
                          label: Text(name),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: edit,
                  icon: const Icon(Icons.add),
                  label: const Text('New tracker'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
