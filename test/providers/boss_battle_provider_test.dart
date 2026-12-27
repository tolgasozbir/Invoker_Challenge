import 'package:dota2_invoker_game/enums/Bosses.dart';
import 'package:dota2_invoker_game/enums/items.dart';
import 'package:dota2_invoker_game/enums/spells.dart';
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

  void startRound({Bosses boss = Bosses.pudge}) {
    provider.currentBoss = boss;
    provider.currentBossHp = boss.health;
    provider.started = true;
    provider.timerFn();
  }

  Item giveAndUse(Items item) {
    final newItem = Item(item: item);
    provider.inventory.add(newItem);
    provider.onPressedItem(newItem);
    return newItem;
  }

  void killBossOnNextTick() => provider.currentBossHp = 1;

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

  group('duplicate items', () {
    test('Vladmir increases base damage only', () {
      giveItems([Items.Phase_boots, Items.Vladmirs_offering]);
      expect(provider.bonusDamage, closeTo(18 + 80 * 0.16, 0.001));

      setLevel(30);
      provider.inventory.clear();
      giveItems([Items.Daedalus, Items.Divine_rapier, Items.Vladmirs_offering]);
      expect(provider.baseDamage + provider.bonusDamage, closeTo(555.2, 0.001));
    });

    test('a second Vladmir only adds mana regen', () {
      giveItems([Items.Vladmirs_offering, Items.Vladmirs_offering]);
      expect(provider.bonusDamageRate, 0.16);
      expect(provider.baseManaRegen, closeTo(6.6 + 1.75 * 2, 0.001));
    });

    test('the highest of Kaya and Meteor Hammer is used', () {
      giveItems([Items.Kaya, Items.Meteor_hammer, Items.Kaya]);
      expect(provider.spellAmp, closeTo(0.12, 0.001));
      expect(provider.manaRegenMultiplier, closeTo(0.50, 0.001));
    });

    //Share of rolls that proc, measured over many attempts
    double procShare(double Function() roll, double normalValue) {
      const rolls = 20000;
      int procs = 0;
      for (int i = 0; i < rolls; i++) {
        if (roll() > normalValue) procs++;
      }
      return procs / rolls;
    }

    test('two Monkey King Bars keep a 40% pierce chance but add damage', () {
      giveItems([Items.Monkey_king_bar, Items.Monkey_king_bar]);
      expect(provider.bonusDamage, 96);
      expect(procShare(provider.getHighestPierceDamage, 0), closeTo(0.40, 0.03));
    });

    test('two Daedalus roll separately for a 36% crit chance', () {
      giveItems([Items.Daedalus, Items.Daedalus]);
      expect(procShare(provider.getHighestCriticalStrikeRate, 1), closeTo(0.36, 0.03));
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
    Future<void> castGhostWalk(WidgetTester tester) async {
      provider.onPressedAbility(Spell.ghost_walk);
      await tester.pump(const Duration(milliseconds: 1));
    }

    testWidgets('adds a flat 10 even with Kaya and ends after 15 seconds', (tester) async {
      giveItems([Items.Kaya, Items.Aghanims_shard]);
      final normalRegen = provider.manaRegen;
      startRound();
      await castGhostWalk(tester);
      expect(provider.manaRegen, closeTo(normalRegen + 10, 0.001));
      await tester.pump(const Duration(seconds: 14));
      expect(provider.manaRegen, closeTo(normalRegen + 10, 0.001));
      await tester.pump(const Duration(seconds: 1));
      expect(provider.manaRegen, normalRegen);
      provider.disposeGame();
    });

    testWidgets("needs Aghanim's Shard", (tester) async {
      final normalRegen = provider.manaRegen;
      startRound();
      await castGhostWalk(tester);
      expect(provider.manaRegen, normalRegen);
      provider.disposeGame();
    });

    testWidgets('ends when another spell or item is used', (tester) async {
      giveItems([Items.Aghanims_shard]);
      final normalRegen = provider.manaRegen;
      startRound();
      await castGhostWalk(tester);
      provider.onPressedAbility(Spell.alacrity);
      expect(provider.manaRegen, normalRegen);
      await tester.pump(const Duration(milliseconds: 1));

      provider.spellCooldowns[Spell.values.indexOf(Spell.ghost_walk)].resetCooldown();
      await castGhostWalk(tester);
      expect(provider.manaRegen, closeTo(normalRegen + 10, 0.001));
      giveAndUse(Items.Dagon1);
      expect(provider.manaRegen, normalRegen);
      provider.disposeGame();
    });
  });

  group('spell amp', () {
    test('comes from items in the inventory', () {
      expect(provider.spellAmp, 0);
      giveItems([Items.Kaya]);
      expect(provider.spellAmp, closeTo(0.08, 0.001));
    });

    test('bosses have no magic resistance for now', () {
      for (final boss in Bosses.values) {
        expect(boss.magicResist, 0);
      }
      expect(provider.bossSpellDamageMultiplier, 1);
    });

    testWidgets('Veil weakens the boss for 16 seconds without changing spell amp', (tester) async {
      giveItems([Items.Kaya]);
      startRound();
      giveAndUse(Items.Veil_of_discord);
      expect(provider.spellAmp, closeTo(0.08, 0.001));
      expect(provider.bossSpellDamageMultiplier, closeTo(1.16, 0.001));
      await tester.pump(const Duration(seconds: 15));
      expect(provider.bossSpellDamageMultiplier, closeTo(1.16, 0.001));
      await tester.pump(const Duration(seconds: 1));
      expect(provider.bossSpellDamageMultiplier, 1);
      provider.disposeGame();
    });

    testWidgets('Kaya and Veil multiply each other', (tester) async {
      giveItems([Items.Kaya]);
      startRound();
      giveAndUse(Items.Veil_of_discord);
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 1));
      expect(provider.magicalDamage, closeTo(640 * 1.08 * 1.16, 0.001));
      provider.disposeGame();
    });

    testWidgets('all spell damage items together hit about 2.18 times', (tester) async {
      giveItems([Items.Meteor_hammer]);
      startRound();
      giveAndUse(Items.Veil_of_discord);
      giveAndUse(Items.Ethereal_blade); //25 damage per second
      giveAndUse(Items.Parasma); //64 damage per second
      await tester.pump(const Duration(seconds: 1));
      expect(provider.magicalDamage, closeTo((25 + 64) * 1.12 * 1.16 * 1.40 * 1.20, 0.001));
      provider.disposeGame();
    });
  });

  group('active effects', () {
    //level 10 adds 20% to spell damage
    const iceWallHit = 48 * 1.2;

    testWidgets('Ice Wall hits once per second for 9 seconds', (tester) async {
      startRound();
      provider.onPressedAbility(Spell.ice_wall);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(seconds: 5));
      expect(provider.magicalDamage, closeTo(iceWallHit * 5, 0.001));
      await tester.pump(const Duration(seconds: 10));
      expect(provider.magicalDamage, closeTo(iceWallHit * 9, 0.001));
      provider.disposeGame();
    });

    testWidgets('Dagon hits once and is increased by spell amp', (tester) async {
      giveItems([Items.Kaya]);
      startRound();
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 3));
      expect(provider.magicalDamage, closeTo(640 * 1.08, 0.001));
      provider.disposeGame();
    });

    testWidgets('are cleared when the boss dies', (tester) async {
      startRound();
      giveAndUse(Items.Veil_of_discord);
      provider.onPressedAbility(Spell.ice_wall);
      await tester.pump(const Duration(milliseconds: 1));
      expect(provider.activeEffects, hasLength(2));

      killBossOnNextTick();
      await tester.pump(const Duration(seconds: 1));
      expect(provider.started, false);
      expect(provider.activeEffects, isEmpty);
      expect(provider.bossSpellDamageMultiplier, 1);
      provider.disposeGame();
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a spell that has not landed is lost when the boss dies', (tester) async {
      startRound();
      provider.onPressedAbility(Spell.emp);
      killBossOnNextTick();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect(provider.activeEffects, isEmpty);
      provider.disposeGame();
      await tester.pump(const Duration(seconds: 4));
    });

    for (final (item, rate) in [(Items.Orchid, 0.10), (Items.Bloodthorn, 0.15)]) {
      testWidgets('${item.name} bursts once and is increased by Kaya', (tester) async {
        giveItems([Items.Kaya]);
        startRound();
        giveAndUse(item);
        await tester.pump(const Duration(seconds: 5));
        final magicalBefore = provider.magicalDamage;
        final dealt = provider.physicalDamage + magicalBefore;

        await tester.pump(const Duration(seconds: 1));
        expect(provider.magicalDamage - magicalBefore, closeTo(dealt * rate * 1.08, 0.001));
        await tester.pump(const Duration(seconds: 1));
        expect(provider.magicalDamage - magicalBefore, closeTo(dealt * rate * 1.08, 0.001));
        provider.disposeGame();
      });
    }

    testWidgets('keep running out while Wraith King revives', (tester) async {
      startRound(boss: Bosses.wraith_king);
      giveAndUse(Items.Veil_of_discord); //16 seconds
      giveAndUse(Items.Witch_blade); //4 seconds
      killBossOnNextTick();
      await tester.pump(const Duration(seconds: 1));
      expect(provider.isWraithKingReviving, true);
      expect(provider.activeEffects, hasLength(2));

      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(provider.started, true);
      expect(provider.isWraithKingReviving, false);
      expect(provider.activeEffects.single.extraSpellDamageTaken, 0.16);
      expect(provider.activeEffects.single.remainingSeconds, 12);
      provider.disposeGame();
    });
  });

  group("Aghanim's Scepter", () {
    test('spells gain 2% damage per level without it', () {
      expect(provider.getSpellDamage(Spell.ice_wall), closeTo(48 * 1.20, 0.001));
      expect(provider.getSpellDamage(Spell.sun_strike), closeTo(480 * 1.20, 0.001));
    });

    test('adds 3 levels to every spell and doubles only Sun Strike', () {
      giveItems([Items.Aghanims_scepter]);
      for (final spell in Spell.values) {
        final multiplier = spell == Spell.sun_strike ? 2 : 1;
        expect(provider.getSpellDamage(spell), closeTo(spell.damage * 1.26 * multiplier, 0.001));
      }
    });

    testWidgets('Sun Strike deals the doubled damage to the boss', (tester) async {
      giveItems([Items.Aghanims_scepter]);
      startRound();
      provider.onPressedAbility(Spell.sun_strike);
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump(const Duration(seconds: 3));
      expect(provider.magicalDamage, closeTo(480 * 1.26 * 2, 0.001));
      provider.disposeGame();
    });
  });

  group('Refresher Orb', () {
    bool isOnCooldown(Item item) =>
        DateTime.now().difference(item.lastPressedAt) < Duration(seconds: item.item.activeProps.cooldown!.toInt());

    testWidgets('resets spells and other items but not itself', (tester) async {
      startRound();
      final dagon = giveAndUse(Items.Dagon1);
      provider.onPressedAbility(Spell.alacrity);
      await tester.pump(const Duration(milliseconds: 1));
      expect(isOnCooldown(dagon), true);

      final refresher = giveAndUse(Items.Refresher_orb);
      expect(isOnCooldown(dagon), false);
      expect(isOnCooldown(refresher), true);

      provider.onPressedAbility(Spell.alacrity);
      await tester.pump(const Duration(milliseconds: 1));
      expect(provider.activeEffects.where((e) => e.damage == provider.getSpellDamage(Spell.alacrity)), hasLength(2));
      provider.disposeGame();
    });

    testWidgets('puts a second one on cooldown even with low mana', (tester) async {
      final second = Item(item: Items.Refresher_orb);
      provider.inventory.add(second);
      startRound();
      provider.currentMana = 500;
      giveAndUse(Items.Refresher_orb);
      expect(provider.currentMana, 150);
      expect(isOnCooldown(second), true);
      provider.disposeGame();
    });
  });

  group('using an item again with Refresher Orb', () {
    //Resets the cooldown like Refresher Orb and uses the item again
    void useAgain(Item item) {
      provider.currentMana = provider.maxMana;
      giveAndUse(Items.Refresher_orb);
      provider.currentMana = provider.maxMana;
      provider.onPressedItem(item);
    }

    for (final item in [
      Items.Veil_of_discord,
      Items.Ethereal_blade,
      Items.Parasma,
      Items.Witch_blade,
      Items.Meteor_hammer,
    ]) {
      testWidgets('${item.name} refreshes its duration without getting stronger', (tester) async {
        startRound();
        final used = giveAndUse(item);
        final multiplier = provider.bossSpellDamageMultiplier;
        final damage = provider.spellDamage;
        await tester.pump(const Duration(seconds: 2));

        useAgain(used);
        expect(provider.bossSpellDamageMultiplier, multiplier);
        expect(provider.spellDamage, damage);
        expect(provider.activeEffects.single.remainingSeconds, item.activeProps.duration);
        provider.disposeGame();
      });
    }

    testWidgets('Dagon hits twice even within the same second', (tester) async {
      startRound();
      final dagon = giveAndUse(Items.Dagon1);
      useAgain(dagon);
      await tester.pump(const Duration(seconds: 1));
      expect(provider.magicalDamage, 640 * 2);
      provider.disposeGame();
    });

    testWidgets('Orchid keeps its damage and bursts once', (tester) async {
      startRound();
      final orchid = giveAndUse(Items.Orchid);
      await tester.pump(const Duration(seconds: 3));
      useAgain(orchid);
      await tester.pump(const Duration(seconds: 5));
      expect(provider.magicalDamage, 0);
      final dealt = provider.physicalDamage; //8 seconds of damage

      await tester.pump(const Duration(seconds: 1));
      expect(provider.magicalDamage, closeTo(dealt * 0.10, 0.001));
      await tester.pump(const Duration(seconds: 6));
      expect(provider.magicalDamage, closeTo(dealt * 0.10, 0.001));
      provider.disposeGame();
    });

    testWidgets('Orchid and Bloodthorn burst separately', (tester) async {
      startRound();
      giveAndUse(Items.Orchid);
      final bloodthorn = Item(item: Items.Bloodthorn);
      provider.inventory.add(bloodthorn);
      useAgain(bloodthorn);
      expect(provider.activeEffects, hasLength(2));
      await tester.pump(const Duration(seconds: 5));
      final magicalBefore = provider.magicalDamage;
      final dealt = provider.physicalDamage + magicalBefore;

      await tester.pump(const Duration(seconds: 1));
      expect(provider.magicalDamage - magicalBefore, closeTo(dealt * (0.10 + 0.15), 0.001));
      provider.disposeGame();
    });
  });

  testWidgets('Orchid burst is increased by an open Veil', (tester) async {
    startRound();
    giveAndUse(Items.Orchid);
    giveAndUse(Items.Veil_of_discord);
    await tester.pump(const Duration(seconds: 5));
    final dealt = provider.physicalDamage;
    await tester.pump(const Duration(seconds: 1));
    expect(provider.magicalDamage, closeTo(dealt * 0.10 * 1.16, 0.001));
    provider.disposeGame();
  });

  group('boss health', () {
    test('is full before the first round', () {
      expect(provider.bossLostHpRate, 0);
    });

    testWidgets('drops by the damage dealt', (tester) async {
      startRound();
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 10));
      final dealt = provider.physicalDamage + provider.magicalDamage;
      expect(provider.currentBossHp, closeTo(Bosses.pudge.health - dealt, 0.001));
      expect(provider.bossLostHpRate, closeTo(dealt / Bosses.pudge.health, 0.001));
      provider.disposeGame();
    });

    testWidgets('never goes below zero and ends the round', (tester) async {
      startRound();
      killBossOnNextTick();
      await tester.pump(const Duration(seconds: 1));
      expect(provider.currentBossHp, 0);
      expect(provider.bossLostHpRate, 1);
      expect(provider.started, false);
      provider.disposeGame();
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('Wraith King comes back with 45000 health', (tester) async {
      startRound(boss: Bosses.wraith_king);
      killBossOnNextTick();
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(provider.started, true);
      expect(provider.currentBossHp, 45000);
      provider.disposeGame();
    });
  });

  group('dps', () {
    double totalDamage() => provider.physicalDamage + provider.magicalDamage;

    testWidgets('is the average of the last 5 seconds', (tester) async {
      startRound();
      await tester.pump(const Duration(seconds: 7));
      final before = totalDamage();
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 5));
      expect(provider.dps, closeTo((totalDamage() - before) / 5, 0.001));
      provider.disposeGame();
    });

    testWidgets('average covers the whole round', (tester) async {
      startRound();
      expect(provider.averageDps, 0);
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 20));
      expect(provider.averageDps, closeTo(totalDamage() / 20, 0.001));
      provider.disposeGame();
    });

    testWidgets('max is not inflated by a big first hit', (tester) async {
      startRound();
      giveAndUse(Items.Dagon1);
      await tester.pump(const Duration(seconds: 4));
      expect(provider.maxDps, 0);
      await tester.pump(const Duration(seconds: 1));
      final firstFiveSeconds = totalDamage() / 5;
      expect(provider.maxDps, closeTo(firstFiveSeconds, 0.001));
      await tester.pump(const Duration(seconds: 10));
      expect(provider.maxDps, closeTo(firstFiveSeconds, 0.001));
      provider.disposeGame();
    });
  });

  group('shop', () {
    test('items that add nothing twice can be owned once', () {
      for (final item in [
        Items.Kaya,
        Items.Meteor_hammer,
        Items.Veil_of_discord,
        Items.Hand_of_midas,
        Items.Ethereal_blade,
      ]) {
        provider.inventory.clear();
        expect(provider.isBuyOnceItemOwned(item), false);
        giveItems([item]);
        expect(provider.isBuyOnceItemOwned(item), true);
      }
    });

    test('Kaya can be upgraded to Meteor Hammer but not bought next to it', () {
      giveItems([Items.Kaya]);
      expect(provider.isBuyOnceItemOwned(Items.Meteor_hammer), false);
      provider.inventory.clear();
      giveItems([Items.Meteor_hammer]);
      expect(provider.isBuyOnceItemOwned(Items.Kaya), true);
    });

    test('other items can be bought more than once', () {
      giveItems([Items.Vladmirs_offering, Items.Daedalus]);
      expect(provider.isBuyOnceItemOwned(Items.Vladmirs_offering), false);
      expect(provider.isBuyOnceItemOwned(Items.Daedalus), false);
      expect(provider.isBuyOnceItemOwned(Items.Crystalys), false);
    });

    testWidgets('Arcane Boots share their cooldown', (tester) async {
      final second = Item(item: Items.Arcane_boots);
      provider.inventory.add(second);
      startRound();
      provider.currentMana = 1000;
      giveAndUse(Items.Arcane_boots);
      expect(provider.currentMana, 1175);
      provider.onPressedItem(second);
      expect(provider.currentMana, 1175);
      provider.disposeGame();
    });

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
