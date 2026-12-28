import 'dart:convert';
import 'dart:io';

import 'package:dota2_invoker_game/constants/app_image_paths.dart';
import 'package:dota2_invoker_game/enums/items.dart';
import 'package:dota2_invoker_game/models/Item.dart';
import 'package:dota2_invoker_game/providers/boss_battle_provider.dart';
import 'package:dota2_invoker_game/screens/dashboard/boss_mode/widgets/item_description_widget.dart';
import 'package:dota2_invoker_game/widgets/app_dialogs.dart';
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  const screens = [Size(320, 568), Size(360, 640), Size(360, 780), Size(412, 915)];

  //The default test font is much wider than Roboto
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final name in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(File('$fonts/Roboto-$name.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  });

  ///Opens the item dialog on every screen size and collects the overflows
  Future<List<String>> findOverflows(
    WidgetTester tester,
    String lang, {
    List<Items> owned = const [],
    required Iterable<Items> items,
    bool isItemSellable = false,
  }) async {
    final json = jsonDecode(File('assets/lang/$lang.json').readAsStringSync()) as Map<String, dynamic>;
    Localization.load(Locale(lang), translations: Translations(json));
    final provider = BossBattleProvider()..inventory.addAll(owned.map((e) => Item(item: e)));
    final overflows = <String>[];
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;

    for (final screen in screens) {
      tester.view.physicalSize = screen;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            navigatorKey: AppDialogs.navigatorKey,
            theme: ThemeData.dark(),
            home: const Scaffold(),
          ),
        ),
      );
      //Images have no width until they are loaded
      final context = AppDialogs.navigatorKey.currentContext!;
      await tester.runAsync(() async {
        for (final image in [ImagePaths.gold, ...Items.values.map((e) => e.image)]) {
          await precacheImage(AssetImage(image), context);
        }
      });
      for (final item in items) {
        AppDialogs.showScaleDialog(content: ItemDescriptionWidget(item: Item(item: item), isItemSellable: isItemSellable));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        for (Object? error = tester.takeException(); error != null; error = tester.takeException()) {
          overflows.add('${item.name} $screen: ${error.toString().split('\n').first}');
        }
        AppDialogs.navigatorKey.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
      }
    }
    return overflows;
  }

  testWidgets('buying Starforge with only Kaya uses it and lowers the price', (tester) async {
    final provider = BossBattleProvider()
      ..inventory.addAll([Items.Kaya, ...List.filled(5, Items.Phase_boots)].map((e) => Item(item: e)))
      ..userGold = 4100;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(navigatorKey: AppDialogs.navigatorKey, home: const Scaffold()),
      ),
    );
    AppDialogs.showScaleDialog(content: ItemDescriptionWidget(item: Item(item: Items.Starforge)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byIcon(Icons.sell_outlined));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(provider.userGold, 100);
    expect(provider.inventory.map((e) => e.item), [...List.filled(5, Items.Phase_boots), Items.Starforge]);
  });

  for (final lang in ['tr', 'en', 'ru']) {
    testWidgets('$lang item dialogs fit on every screen', (tester) async {
      final items = Items.values.where((e) => e.isVisibleInShop);
      expect(await findOverflows(tester, lang, items: items), isEmpty);
    });

    testWidgets('$lang upgrade dialogs fit on every screen', (tester) async {
      final items = Items.values.where((e) => e.isVisibleInShop && e.requiredItems != null);
      final owned = items.expand((e) => e.requiredItems!).toList();
      expect(await findOverflows(tester, lang, items: items, owned: owned), isEmpty);
    });

    testWidgets('$lang sell dialogs fit on every screen', (tester) async {
      final items = Items.values.where((e) => !e.consumable && e != Items.Dagon);
      expect(await findOverflows(tester, lang, items: items, isItemSellable: true), isEmpty);
    });
  }
}
