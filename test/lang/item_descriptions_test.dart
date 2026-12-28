import 'dart:convert';
import 'dart:io';

import 'package:dota2_invoker_game/enums/items.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const buyOnceNotes = {
    'tr': 'bir kez satın alınabilir',
    'en': 'purchased only once',
    'ru': 'только один раз',
  };

  for (final MapEntry(key: lang, value: note) in buyOnceNotes.entries) {
    test('$lang has a description for every item', () {
      final json = jsonDecode(File('assets/lang/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final descriptions = json['Item'] as Map<String, dynamic>;

      for (final item in Items.values) {
        final description = descriptions[item.name] as Map<String, dynamic>?;
        expect(description?['bonus'], isNotEmpty, reason: item.name);
        expect(description?['active'], isA<String>(), reason: item.name);
        if (item.buyOnce) {
          expect(description?['bonus'], contains(note), reason: item.name);
        }
      }
    });

    test('$lang descriptions show the current item values', () {
      final json = jsonDecode(File('assets/lang/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final descriptions = json['Item'] as Map<String, dynamic>;

      for (final item in Items.values) {
        final description = descriptions[item.name] as Map<String, dynamic>;
        final bonus = numbersIn(description['bonus'] as String);
        final active = numbersIn(description['active'] as String);
        expect(bonus, containsAll(bonusValues(item)), reason: item.name);
        expect(active, containsAll(activeValues(item)), reason: item.name);
      }
    });
  }
}

List<double> numbersIn(String text) =>
    RegExp(r'\d+(\.\d+)?').allMatches(text).map((e) => double.parse(e[0]!)).toList();

double percent(double rate) => (rate * 100).roundToDouble();

///Values the bonus text has to mention
List<double> bonusValues(Items item) {
  final bonuses = item.bonuses;
  final proc = item.itemProcModifier;
  return [
    bonuses.mana,
    bonuses.manaRegen,
    bonuses.damage,
    percent(bonuses.manaRegenAmp),
    percent(bonuses.bonusDamageRate),
    percent(bonuses.spellAmp),
    (proc?.procChance ?? 0).toDouble(),
    (proc?.critDamagePercent ?? 0).toDouble(),
    (proc?.procDamage ?? 0).toDouble(),
  ].where((e) => e != 0).toList();
}

///Values the active text has to mention
List<double> activeValues(Items item) {
  final active = item.activeProps.activeBonuses;
  //Ethereal Blade shows its total damage instead of damage per second
  final damage = item == Items.Ethereal_blade
      ? active.magicalDamage * item.activeProps.duration!
      : active.magicalDamage;
  return [
    active.mana,
    damage,
    percent(active.extraSpellDamageTaken),
    percent(active.magicResistReduction),
    percent(active.burstRate),
    active.impactDamage,
    percent(active.impactMaxHealthRate),
    item.activeProps.effectDelay.inSeconds.toDouble(),
  ].where((e) => e != 0).toList();
}
