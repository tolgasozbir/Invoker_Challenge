import 'package:dota2_invoker_game/enums/items.dart';
import 'package:dota2_invoker_game/models/Item.dart';
import 'package:dota2_invoker_game/providers/boss_battle_provider.dart';
import 'package:dota2_invoker_game/services/user_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BossBattleProvider provider;

  void setLevel(int level) => UserManager.instance.user.level = level;

  void giveItems(List<Items> items) {
    for (final item in items) {
      final list = item.consumable ? provider.consumableItems : provider.inventory;
      list.add(Item(item: item));
    }
  }

  setUp(() {
    setLevel(10);
    provider = BossBattleProvider();
  });

  group('attack damage', () {
    test('base damage grows with level and doubles at level 25', () {
      expect(provider.baseDamage, 80);
      setLevel(24);
      expect(provider.baseDamage, 136);
      setLevel(25);
      expect(provider.baseDamage, 280);
    });

    test('is zero without items', () {
      expect(provider.bonusDamage, 0);
      expect(provider.bonusDamageRate, 0);
    });

    test('sums flat damage of inventory and consumed items', () {
      giveItems([Items.Phase_boots, Items.Daedalus, Items.Aghanims_scepter]);
      expect(provider.bonusDamage, 18 + 56 + 10);
    });

    test('Vladmir adds 16% and goes away when removed', () {
      giveItems([Items.Vladmirs_offering]);
      expect(provider.bonusDamageRate, 0.16);
      provider.inventory.clear();
      expect(provider.bonusDamageRate, 0);
    });
  });

  group('mana', () {
    test('max mana includes the level 10 talent', () {
      setLevel(9);
      expect(provider.maxMana, 1590 + 243);
      setLevel(10);
      expect(provider.maxMana, 1590 + 270 + 400);
    });

    test('max mana includes inventory and consumed items', () {
      giveItems([Items.Arcane_boots, Items.Aghanims_scepter]);
      expect(provider.maxMana, 2260 + 250 + 400);
    });

    test('starts with full mana', () {
      expect(provider.currentMana, provider.maxMana);
    });

    test('regen includes flat and percentage item bonuses', () {
      expect(provider.manaRegen, closeTo(6.6, 0.001));
      giveItems([Items.Void_stone, Items.Kaya]);
      expect(provider.manaRegen, closeTo((6.6 + 1.75) * 1.24, 0.001));
    });
  });

  group('Ghost Walk mana regen', () {
    void castGhostWalk() {
      provider.started = true;
      provider.isLastClickGhostWalk = true;
      provider.ghostWalkManaRegen();
    }

    testWidgets('adds a flat 10 even with Kaya and ends after 15 seconds', (tester) async {
      giveItems([Items.Kaya]);
      final normalRegen = provider.manaRegen;
      castGhostWalk();
      expect(provider.manaRegen, closeTo(normalRegen + 10, 0.001));
      await tester.pump(const Duration(seconds: 14));
      expect(provider.manaRegen, closeTo(normalRegen + 10, 0.001));
      await tester.pump(const Duration(seconds: 1));
      expect(provider.manaRegen, normalRegen);
    });

    testWidgets('ends when another spell or item is used', (tester) async {
      final normalRegen = provider.manaRegen;
      castGhostWalk();
      provider.isLastClickGhostWalk = false;
      await tester.pump(const Duration(seconds: 1));
      expect(provider.manaRegen, normalRegen);
    });

    testWidgets('does not reduce regen in the next round', (tester) async {
      final normalRegen = provider.manaRegen;
      castGhostWalk();
      await tester.pump(const Duration(seconds: 5));

      provider.started = false; //boss died
      await tester.pump(const Duration(seconds: 4));
      expect(provider.manaRegen, normalRegen);

      provider.started = true; //next round
      await tester.pump(const Duration(seconds: 15));
      expect(provider.manaRegen, normalRegen);
    });
  });

  group('spell amp', () {
    test('comes from items in the inventory', () {
      expect(provider.spellAmp, 0);
      giveItems([Items.Kaya]);
      expect(provider.spellAmp, closeTo(0.08, 0.001));
    });

    testWidgets('Veil adds to Kaya for 16 seconds', (tester) async {
      final veil = Item(item: Items.Veil_of_discord);
      giveItems([Items.Kaya]);
      provider.inventory.add(veil);
      provider.started = true;

      provider.onPressedItem(veil);
      expect(provider.spellAmp, closeTo(0.24, 0.001));
      await tester.pump(const Duration(seconds: 15));
      expect(provider.spellAmp, closeTo(0.24, 0.001));
      await tester.pump(const Duration(seconds: 1));
      expect(provider.spellAmp, closeTo(0.08, 0.001));
    });

    testWidgets('Kaya bought between rounds survives an old Veil ending', (tester) async {
      final veil = Item(item: Items.Veil_of_discord);
      provider.inventory.add(veil);
      provider.started = true;
      provider.onPressedItem(veil);

      provider.started = false; //boss died
      provider.addItemToInventory(Item(item: Items.Kaya));
      await tester.pump(const Duration(seconds: 16));
      expect(provider.spellAmp, closeTo(0.08, 0.001));
    });
  });

  group('shop', () {
    test('buying and selling updates gold and refills mana', () {
      final boots = Item(item: Items.Arcane_boots);
      provider.userGold = 2000;
      provider.addItemToInventory(boots);
      expect(provider.userGold, 700);
      expect(provider.currentMana, 2260 + 250);
      provider.removeItemToInventory(boots);
      expect(provider.userGold, 700 + 975);
      expect(provider.currentMana, 2260);
    });

    test('upgrading replaces the old item and spends the given gold', () {
      giveItems([Items.Kaya, Items.Phase_boots]);
      provider.userGold = 1000;
      provider.upgradeItem(Item(item: Items.Meteor_hammer), 900, [Item(item: Items.Kaya)]);
      expect(provider.inventory.map((e) => e.item), [Items.Phase_boots, Items.Meteor_hammer]);
      expect(provider.spellAmp, closeTo(0.12, 0.001));
      expect(provider.userGold, 100);
    });
  });
}
