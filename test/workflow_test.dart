import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_lasttap/activity.dart';
import 'package:app_lasttap/wallet.dart';
import 'package:app_lasttap/config.dart';
import 'package:app_lasttap/main.dart';
import 'factory_test.dart' show Memory, FakePlay, tap;

void main() {
  test('Ordered intervals and no duplicate credit on undo', () async {
    final w = Wallet(Memory());
    final id = await createTracker(w, 'A');
    final n = DateTime.now();
    final key = await stamp(w, id, n);
    await stamp(w, id, n.subtract(const Duration(hours: 2)));
    expect(average(w.groups.first), const Duration(hours: 2));
    await revise(w, id, key!);
    await stamp(w, id, n);
    expect(w.coins, 2);
    expect(await stamp(w, id, n.add(const Duration(days: 1))), null);
  });
  testWidgets('First action offline, save state and return', (t) async {
    final box = Memory();
    final w = Wallet(box);
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await initialize(w);
    await t.pumpWidget(Root(w, FakePlay(w)));
    await t.pump();
    await tap(t, find.text('Water plants'));
    await tap(t, find.text('Tap'));
    expect(events(Wallet(box).groups.first), hasLength(1));
    await tap(t, find.text('Undo'));
    expect(events(w.groups.first), isEmpty);
    await tap(t, find.text('Log · 0'));
    expect(find.text('No events yet.'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Every shop option applies and can be toggled off and reused', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 715);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final w = Wallet(Memory());
    await initialize(w);
    final p = FakePlay(w);
    await w.deliver(packs.keys.last, 'credit');
    await t.pumpWidget(Root(w, p));
    await t.pumpAndSettle();
    for (final item in Item.values) {
      await tap(t, find.byKey(const Key('coin-shop')));
      await tap(
        t,
        find.text(switch (item.category) {
          Category.skin => 'Dials',
          Category.theme => 'Colors',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        }).last,
      );
      final target = find.byKey(ValueKey(item.name));
      if (target.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          target,
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tap(t, target);
      expect(w.active(item), true);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(Home), findsOneWidget);
      final balance = w.coins;
      await w.apply(item);
      await t.pump();
      expect(w.active(item), false);
      await w.apply(item);
      await t.pump();
      expect(w.coins, balance);
    }
    await w.resetLook();
    await t.pump();
    expect(w.active(Item.rare), false);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
