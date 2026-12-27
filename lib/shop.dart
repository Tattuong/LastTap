import 'package:flutter/material.dart';
import 'config.dart';
import 'play.dart';
import 'wallet.dart';
import 'sheet.dart';
import 'ui.dart';

class Shop extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Shop(this.w, this.p, {super.key});
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState extends State<Shop> {
  Category category = Category.skin;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.p.refresh();
    });
  }

  void topUp() {
    if (!widget.p.canBuy || widget.p.refreshing) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => PurchaseSheet(widget.w, widget.p),
    );
  }

  Future<void> choose(Item item) async {
    if (await widget.w.apply(item) || !mounted) return;
    if (widget.p.canBuy &&
        !widget.p.refreshing &&
        widget.p.catalog.keys.any(packs.containsKey)) {
      topUp();
    } else {
      toast(context, 'You need ${item.price - widget.w.coins} more coins.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w, p = widget.p;
    return ListenableBuilder(
      listenable: Listenable.merge([p, w]),
      builder: (_, child) => ListView(
        padding: pad,
        children: [
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${w.coins} coins', style: txt(26, Colors.white)),
                Text(
                  'Earn ${2 * w.multiplier} coins per first check-in per tracker per day. ${w.earned}/40 rewards today.',
                  style: txt(14, Colors.white, 650),
                ),
                gap,
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (w.claimed)
                      Text('Daily bonus collected', style: txt(14, gold))
                    else
                      sunny('Daily +${w.multiplier * 10}', w.daily),
                    if (p.canBuy && !p.refreshing)
                      FilledButton.tonal(
                        onPressed: topUp,
                        child: Text(
                          p.catalog.keys.any(packs.containsKey)
                              ? 'Buy coins'
                              : Item.rare.title,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            color: w.tone,
          ),
          gap,
          Wrap(
            spacing: 6,
            children: [
              for (final entry in const {
                Category.skin: 'Dials',
                Category.wallpaper: 'Scenes',
                Category.theme: 'Colors',
                Category.tools: 'Tools',
              }.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  showCheckmark: false,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                  selected: category == entry.key,
                  onSelected: (_) => setState(() => category = entry.key),
                ),
            ],
          ),
          gap,
          for (final i in Item.values.where((e) => e.category == category)) ...[
            panel(
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: switch (i) {
                      Item.coral => const Color(0xffa13b22),
                      Item.sea => const Color(0xff18558e),
                      Item.blue => const Color(0xff3647d1),
                      Item.rose => const Color(0xffcb4e4c),
                      _ => w.tone,
                    },
                    child: Icon(
                      switch (i) {
                        Item.first => Icons.timer,
                        Item.second => Icons.timer,
                        Item.rare => Icons.timer,
                        Item.twice => Icons.bolt,
                        Item.toolA => Icons.timeline,
                        Item.toolB => Icons.more_time,
                        Item.toolC => Icons.content_copy,
                        Item.rose || Item.blue => Icons.wallpaper,
                        _ => Icons.palette,
                      },
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  space,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.title, style: txt(16)),
                        Text(i.description, style: txt(13, mist, 600)),
                      ],
                    ),
                  ),
                  space,
                  Flexible(
                    fit: FlexFit.loose,
                    child: FilledButton.tonal(
                      key: ValueKey(i.name),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                      ),
                      onPressed: () => choose(i),
                      child: Text(
                        w.active(i)
                            ? (category == Category.tools
                                  ? 'Turn off'
                                  : 'Use default')
                            : w.owns(i)
                            ? 'Apply'
                            : '${i.price} coins',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(13),
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            onPressed: w.resetLook,
            child: const Text('Reset appearance'),
          ),
          if (p.enabled && p.catalog.isNotEmpty && !p.refreshing)
            TextButton(
              onPressed: () => p.restore(),
              child: const Text('Restore purchases'),
            ),
          const Text(
            'Coins and app data stay on this device. Uninstalling clears them.',
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: appName),
            child: const Text('Licenses'),
          ),
        ],
      ),
    );
  }
}

Future<void> openShop(BuildContext context, Wallet w, Play p) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Shop')),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Shop(w, p),
              ),
            ),
          ),
        ),
      ),
    );
