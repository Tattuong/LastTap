import 'package:flutter/material.dart';
import 'config.dart';
import 'wallet.dart';
import 'play.dart';

class PurchaseSheet extends StatefulWidget {
  const PurchaseSheet(this.wallet, this.play, {super.key});
  final Wallet wallet;
  final Play play;
  @override
  State<PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<PurchaseSheet> {
  @override
  void initState() {
    super.initState();
    widget.play.addListener(_check);
    widget.wallet.addListener(_check);
  }

  void _check() {
    if (!mounted || widget.play.canBuy) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.play.removeListener(_check);
    widget.wallet.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final play = widget.play;
    final wallet = widget.wallet;
    return ListenableBuilder(
      listenable: Listenable.merge([play, wallet]),
      builder: (context, _) {
        if (!play.canBuy) return const SizedBox.shrink();
        return SizedBox(
          height: MediaQuery.sizeOf(context).height * .67,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Text(
                play.catalog.keys.any(packs.containsKey)
                    ? 'Buy coins'
                    : 'Marigold',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('Balance · ${wallet.coins} coins'),
              const SizedBox(height: 12),
              if (play.busy || play.refreshing) const LinearProgressIndicator(),
              for (final sku in [
                ...packs.keys,
                if (!wallet.owns(Item.rare)) rareId,
              ])
                if (play.catalog.containsKey(sku))
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            sku == rareId
                                ? 'Marigold · one time'
                                : '${packs[sku]} coins',
                          ),
                          FilledButton(
                            onPressed: play.busy || play.refreshing
                                ? null
                                : () => play.buy(sku),
                            child: Text(play.catalog[sku]!.price),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (play.catalog.keys.any(packs.containsKey))
                const Text(
                  'Coin packs can be purchased again. Coins stay on this device.',
                ),
            ],
          ),
        );
      },
    );
  }
}
