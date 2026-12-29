import 'package:dota2_invoker_game/enums/items.dart';
import 'package:dota2_invoker_game/models/Item.dart';
import 'package:dota2_invoker_game/providers/boss_battle_provider.dart';
import 'package:dota2_invoker_game/screens/dashboard/boss_mode/widgets/inventory_hud.dart';
import 'package:dota2_invoker_game/widgets/auto_use_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  ///Shows the inventory with one item and returns that item
  Future<Item> showItem(WidgetTester tester, Items item, {bool isItemsSellable = false}) async {
    final newItem = Item(item: item);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: BossBattleProvider()..inventory.add(newItem),
        child: MaterialApp(
          home: Scaffold(body: Center(child: InventoryHud(isItemsSellable: isItemsSellable))),
        ),
      ),
    );
    return newItem;
  }

  Finder findBorder() => find.byType(AutoUseBorder);

  for (final item in [Items.Witch_blade, Items.Parasma]) {
    testWidgets('a long press toggles auto use of ${item.name}', (tester) async {
      final shown = await showItem(tester, item);
      expect(findBorder(), findsNothing);

      await tester.longPress(find.byType(InkWell));
      await tester.pump();
      expect(shown.isAutoUse, true);
      expect(findBorder(), findsOneWidget);

      await tester.longPress(find.byType(InkWell));
      await tester.pump();
      expect(shown.isAutoUse, false);
      expect(findBorder(), findsNothing);
    });
  }

  for (final (item, isItemsSellable) in [(Items.Dagon1, false), (Items.Parasma, true)]) {
    testWidgets('${item.name} has no long press, in shop: $isItemsSellable', (tester) async {
      await showItem(tester, item, isItemsSellable: isItemsSellable);
      expect(tester.widget<InkWell>(find.byType(InkWell)).onLongPress, isNull);
    });
  }
}
