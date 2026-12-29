// ignore_for_file: unnecessary_getters_setters

import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:snappable_thanos/snappable_thanos.dart';

import '../enums/Bosses.dart';
import '../enums/items.dart';
import '../enums/spells.dart';
import '../models/Item.dart';
import '../models/ability.dart';
import '../models/active_effect.dart';
import '../models/score_models/boss_battle.dart';
import '../services/achievement_manager.dart';
import '../services/sound_manager.dart';
import '../services/user_manager.dart';
import '../utils/game_save_handler.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/dialog_contents/boss_result_dialog_content.dart';

class BossBattleProvider extends ChangeNotifier {
  ///-----     Game State     -----///
  Timer? _timer;
  final rng = math.Random();

  bool started = false;
  bool isSavingEnabled = false;

  bool isHornSoundPlaying = false;
  bool hornSoundPlayed = false;
  bool hasHornSoundStopped = false;

  ///Boss öldüğü an true olur, sonuç diyaloğu gösterilene kadar true kalır.
  ///
  ///Ölüm ile snap animasyonunun bitişi arasında `started` false, `snapIsDone` ise
  ///henüz true olduğu için start butonu kısa süreliğine tıklanabilir hale geliyordu.
  ///Oyuncu o aralıkta yeni round başlatınca sonuç modeli bir sonraki boss'un
  ///taze değerleriyle (3 sn / çok düşük hasar) kuruluyor ve skor tablosuna
  ///imkansız kayıtlar düşüyordu. Bu bayrak o aralığı kapatır.
  bool isRoundEnding = false;

  ///Oyuncu şu an iki round arasında mı?
  ///
  ///Shop / oyun bilgisi / renk ayarları ekranlarına girmek ve yeni round
  ///başlatmak sadece bu true iken serbesttir. `started` tek başına yeterli
  ///değil: round bitiş animasyonu, horn ve WK canlanma aralıklarında da false
  ///oluyor ama round aslında bitmiş olmuyor.
  bool get isBetweenRounds => !started && !isRoundEnding && snapIsDone && !isHornSoundPlaying;
  ///-----     End Game State     -----///

  ///-----     Round & Time     -----///
  int totalRounds = Bosses.values.length;
  int roundProgress = -1;
  int roundDuration = 180;
  int elapsedTime = 0;
  double timeProgress = 0;
  int get remainingTime => roundDuration - elapsedTime;

  ///This function increments the time variable by one to increase the game time.
  ///
  ///this function is called inside the [_timer] object
  void _increaseTime() {
    timeProgress++;
    elapsedTime++;
  }
  ///-----     End Round & Time     -----///

  ///-----     Boss     -----///
  final bossList = Bosses.values;
  Bosses currentBoss = Bosses.values.first;
  bool currentBossAlive = false;
  late double currentBossHp = currentBoss.health;

  bool isWraithKingReincarnated = false;
  bool isWraithKingReviving = false; //canlanma animasyonu sürerken true

  ///Boss'un kaybettiği canın oranı, can dairesi bunu gösterir.
  ///
  ///Örnek: 16000 candan 12000 kaldıysa 0.25
  double get bossLostHpRate => 1 - (currentBossHp / currentBoss.health);

  ///Boss'un canını azaltır. Can 0'ın altına düşmez.
  ///
  ///Örnek: 16000 canlı Warlock'a 500 hasar = 15500 can kalır
  void _damageBoss(double damage) {
    currentBossHp = math.max(0, currentBossHp - damage);
    _damageThisSecond += damage;
    for (final effect in activeEffects) {
      effect.accumulatedDamage += damage;
    }
  }

  ///Boss shattering effect upon boss's death
  final snappableKey = GlobalKey<SnappableState>();
  bool snapIsDone = true;

  ///Toggle yerine doğrudan atama yapıyoruz; animasyon sırasında oyun resetlenirse
  ///(_reset snapIsDone = true yapıyor) toggle mantığı bayrağı ters çeviriyordu.
  void _setSnapStatus({required bool isDone}) {
    snapIsDone = isDone;
    updateView();
  }

  Future<void> snapBoss() async {
    _setSnapStatus(isDone: false);
    await snappableKey.currentState?.snap();
    await Future.delayed(const Duration(milliseconds: 3000));
    _setSnapStatus(isDone: true);
    snappableKey.currentState?.reset();
  }
  ///-----     End Boss     -----///

  ///-----     Attack Damage     -----///
  //Oyuncunun boss'a her saniye yaptığı normal vuruşun hasarı.
  //
  //Örnek: 10. seviye, envanterde Phase Boots (+18) ve Vladmir (%18) var
  //  Seviyeden gelen hasar (baseDamage)       = 80
  //  Itemlerden gelen hasar (bonusDamage)     = 18 + (80 * 0.18) = 32.4
  //  Toplam = 80 + 32.4 = 112.4
  //
  //Vuruş anında bu toplama 0-15 arası rastgele hasar eklenir,
  //kritik gelirse sonuç kritik oranıyla çarpılır (bkz. [_autoHit]).

  ///Seviyeden gelen hasar. 25. seviye yeteneği hasarı 2 katına çıkarır.
  ///
  ///Örnek: 10. seviye = 80, 24. seviye = 136, 25. seviye = 140 * 2 = 280
  int get baseDamage {
    final level = UserManager.instance.user.level;
    final damage = 40 + (level * 4);
    return level >= 25 ? damage * 2 : damage;
  }

  ///Itemlerden gelen hasar. Yüzdelik artış sadece [baseDamage] üzerinden hesaplanır.
  ///
  ///Örnek: 10. seviye (80), Phase Boots ve Vladmir = 18 + (80 * 0.18) = 32.4
  double get bonusDamage {
    double total = baseDamage * bonusDamageRate;
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.damage;
    }
    return total;
  }

  ///Itemlerden gelen yüzdelik hasar artışı. Toplanmaz, en yüksek olan geçerlidir.
  ///
  ///Örnek: Vladmir varsa 0.18 (%18), yoksa 0
  double get bonusDamageRate {
    double highest = 0;
    for (final item in [...inventory, ...consumableItems]) {
      highest = math.max(highest, item.item.bonuses.bonusDamageRate);
    }
    return highest;
  }
  ///-----     End Attack Damage     -----///

  ///-----     Crit & Pierce     -----///
  // Function to get the highest crit multiplier.
  double getHighestCritMultiplier() => getHighestModifierValue(AttackModifiers.CriticalStrike);

  // Function to get the highest pierce damage.
  double getHighestPierceDamage() => getHighestModifierValue(AttackModifiers.Pierce);

  // A common function to get the highest crit multiplier or pierce damage.
  double getHighestModifierValue(AttackModifiers modifierType) {
    // Initial value is 100 for crit damage percent (1x normal), 0 for pierce damage.
    int highestValue = modifierType == AttackModifiers.CriticalStrike ? 100 : 0;

    final items = inventory.map((element) => element.item);
    //Delici vuruşta aynı item tek zar atar, kritikte her biri ayrı zar atar.
    //Örnek: iki MKB = %80 şans, iki Daedalus = %44 şans
    final rollingItems = modifierType == AttackModifiers.Pierce ? items.toSet() : items;
    for (final item in rollingItems) {
      final itemProcModifier = item.itemProcModifier;

      // Continue if the item does not have a proc modifier.
      if (itemProcModifier == null) {
        continue;
      }

      // Check if the item has the specified modifier type.
      if (itemProcModifier.modifier == modifierType) {
        // Generate a random number between 1 and 100.
        final randomNumber = rng.nextInt(100) + 1;

        // If the random number is less than or equal to the proc chance, use the modifier value.
        if (randomNumber <= itemProcModifier.procChance) {
          final value = modifierType == AttackModifiers.CriticalStrike
              ? itemProcModifier.critDamagePercent
              : itemProcModifier.procDamage;

          // Update the highest value if the current value is not null and greater than the highest value.
          if (value != null && value > highestValue) {
            highestValue = value;
          }
        }
      }
    }

    // Return the highest value, crit damage percent is converted to a multiplier (180 -> 1.8).
    return modifierType == AttackModifiers.CriticalStrike
        ? highestValue / 100
        : highestValue.toDouble();
  }
  ///-----     End Crit & Pierce     -----///

  ///-----     Spell Damage     -----///
  ///Açık olan etkilerin saniyede verdiği toplam büyü hasarı.
  ///
  ///Örnek: Meteor Hammer (75) + Witch Blade (40) = 115
  double get spellDamage {
    double total = 0;
    for (final effect in activeEffects) {
      total += effect.damage;
    }
    return total;
  }

  ///Orchid veya Bloodthorn bitince bir sonraki vuruşa eklenecek hasar.
  double burstDamage = 0;

  ///Oyuncunun büyü hasarı artışı. Toplanmaz, en yüksek olan geçerlidir.
  ///
  ///Örnek: Kaya (0.08) ve Meteor Hammer (0.12) varsa 0.12
  double get spellAmp {
    double highest = 0;
    for (final item in [...inventory, ...consumableItems]) {
      highest = math.max(highest, item.item.bonuses.spellAmp);
    }
    return highest;
  }

  ///Boss'un aldığı büyü hasarının çarpanı.
  ///Magic resist hasarı azaltır, Veil / Ethereal Blade / Parasma artırır.
  ///
  ///Örnek: resist 0 ve açık Veil (0.16) = 1.16
  ///Örnek: resist 0.25 ve açık Ethereal Blade (0.40) = 0.75 * 1.40 = 1.05
  double get bossSpellDamageMultiplier {
    double multiplier = 1 - currentBoss.magicResist;
    for (final effect in activeEffects) {
      multiplier *= (1 + effect.extraSpellDamageTaken) * (1 + effect.magicResistReduction);
    }
    return multiplier;
  }
  ///-----     End Spell Damage     -----///

  ///-----     Active Effects     -----///
  ///Şu an açık olan süreli etkiler. Round bitince boşaltılır.
  ///
  ///Örnek: Ice Wall (9 sn) ve Veil (16 sn) kullanıldıysa listede 2 etki vardır.
  final List<ActiveEffect> activeEffects = [];

  ///Item'ın süreli etkisini açar. Etki zaten açıksa sadece süresi yenilenir.
  ///
  ///Örnek: Veil'in bitmesine 6 sn varken tekrar kullanılırsa süre yine 16 sn olur.
  void _addItemEffect(Items item) {
    final activeProps = item.activeProps;
    final duration = activeProps.duration?.toInt() ?? 0;

    //Darbe hasarı (impact) tek vuruştur, her kullanımda ayrı vurur.
    //Örnek: 120000 canlı boss'ta Starforge = 150 + 1200 = 1350
    final impactDamage = activeProps.activeBonuses.impactDamage
        + (currentBoss.health * activeProps.activeBonuses.impactMaxHealthRate);
    if (impactDamage > 0) {
      activeEffects.add(ActiveEffect(remainingSeconds: 1, damage: impactDamage));
    }

    //Süresi 1 olan etki tek vuruştur (Dagon), her kullanımda ayrı vurur
    final isInstantHit = duration == 1;
    if (!isInstantHit) {
      for (final effect in activeEffects) {
        if (effect.item == item) {
          effect.remainingSeconds = duration;
          return;
        }
      }
    }

    activeEffects.add(
      ActiveEffect(
        item: item,
        remainingSeconds: duration,
        damage: activeProps.activeBonuses.magicalDamage,
        extraSpellDamageTaken: activeProps.activeBonuses.extraSpellDamageTaken,
        magicResistReduction: activeProps.activeBonuses.magicResistReduction,
        burstRate: activeProps.activeBonuses.burstRate,
      ),
    );
  }

  ///Her saniye açık etkilerin süresini 1 azaltır, süresi dolanları kaldırır.
  ///
  ///Örnek: Orchid açıkken 5000 hasar verildiyse bitince 1000 hasar patlar.
  void _updateActiveEffects() {
    for (final effect in activeEffects) {
      effect.remainingSeconds--;
      if (effect.remainingSeconds == 0) {
        burstDamage += effect.accumulatedDamage * effect.burstRate;
      }
    }
    activeEffects.removeWhere((effect) => effect.remainingSeconds <= 0);
  }

  void _clearActiveEffects() {
    activeEffects.clear();
    burstDamage = 0;
  }
  ///-----     End Active Effects     -----///

  ///-----     Hits & DPS     -----///
  double physicalDamage = 0;
  double physicalPercentage = 0;
  double magicalDamage = 0;
  double magicalPercentage = 0;

  double _damageThisSecond = 0; //bu saniyede verilen toplam hasar
  List<double> last5SecondsDamage = [];

  ///Anlık DPS: son 5 saniyede verilen hasarın ortalaması.
  ///
  ///Örnek: son 5 saniyede 200, 200, 1200, 200, 200 hasar = 400
  double dps = 0;

  ///Round boyunca ulaşılan en yüksek 5 saniyelik DPS.
  double maxDps = 0;

  ///Round boyunca saniye başına verilen ortalama hasar.
  ///
  ///Örnek: 60 saniyede 60000 hasar = 1000
  double get averageDps => elapsedTime == 0 ? 0 : (physicalDamage + magicalDamage) / elapsedTime;

  ///Oyuncunun her saniye yaptığı normal vuruş.
  ///
  ///Örnek: 80 + 32.4 + 10 rastgele hasar = 122.4, %180 kritikle 220.32
  void _autoHit(){
    final double fullDamage = (baseDamage + bonusDamage + rng.nextInt(16)) * getHighestCritMultiplier();
    physicalDamage += fullDamage;
    _damageBoss(fullDamage);
  }

  ///Açık büyülerin, MKB'nin ve Orchid/Bloodthorn patlamasının bu saniyede verdiği hasar.
  ///
  ///Örnek: 200 büyü hasarı, Kaya (0.08) ve açık Veil (0.16) = 200 * 1.08 * 1.16 = 250.56
  void _hitWithSpell() {
    final double pierceDamage = getHighestPierceDamage();

    final double rawDamage = spellDamage + pierceDamage + burstDamage;
    final double totalDamage = rawDamage * (1 + spellAmp) * bossSpellDamageMultiplier;
    burstDamage = 0;

    magicalDamage += totalDamage;
    _damageBoss(totalDamage);
  }

  ///Bu saniyenin hasarını son 5 saniyeye ekler ve DPS değerlerini günceller.
  void _updateDps() {
    last5SecondsDamage.insert(0, _damageThisSecond);
    _damageThisSecond = 0;
    if (last5SecondsDamage.length > 5) {
      last5SecondsDamage.removeLast();
    }
    final total = last5SecondsDamage.fold<double>(0, (a, b) => a + b);
    dps = total / last5SecondsDamage.length;
    //Max DPS için 5 saniyelik veri dolmalı
    if (last5SecondsDamage.length == 5 && dps > maxDps) maxDps = dps;
    _calcDamagePercentage();
  }

  void _calcDamagePercentage() {
    final double totalDamage = physicalDamage + magicalDamage;
    physicalPercentage = (physicalDamage / totalDamage) * 100;
    magicalPercentage = (magicalDamage / totalDamage) * 100;
  }
  ///-----     End Hits & DPS     -----///

  ///-----     Mana     -----///
  late double currentMana = maxMana;

  ///Seviyeden ve itemlerden gelen maksimum mana. 10. seviye yeteneği +400 verir.
  ///
  ///Örnek: 10. seviye ve Arcane Boots (+250) = 1590 + 270 + 400 + 250 = 2510
  double get maxMana {
    final level = UserManager.instance.user.level;
    double total = 1590 + (level * 27);
    if (level >= 10) total += 400;
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.mana;
    }
    return total;
  }

  ///Saniyede yenilenen toplam mana.
  ///
  ///Örnek: 10. seviye ve Kaya = 6.6 * 1.24 = 8.18, Ghost Walk açıkken 18.18
  double get manaRegen => baseManaRegen + (baseManaRegen * manaRegenAmp) + ghostWalkManaRegenBonus;

  ///Seviyeden ve itemlerden gelen saniyelik mana yenilenmesi.
  ///
  ///Örnek: 10. seviye ve Void Stone (+1.75) = 3.9 + 2.7 + 1.75 = 8.35
  double get baseManaRegen {
    double total = 3.9 + (UserManager.instance.user.level * 0.27);
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.manaRegen;
    }
    return total;
  }

  ///Itemlerden gelen yüzdelik regen artışı. Toplanmaz, en yüksek olan geçerlidir.
  ///
  ///Örnek: Kaya (0.24) ve Meteor Hammer (0.50) varsa 0.50
  double get manaRegenAmp {
    double highest = 0;
    for (final item in [...inventory, ...consumableItems]) {
      highest = math.max(highest, item.item.bonuses.manaRegenAmp);
    }
    return highest;
  }

  ///Aghanim's Shard varken Ghost Walk'un verdiği regen. Açıkken 10, kapalıyken 0.
  double get ghostWalkManaRegenBonus {
    double total = 0;
    for (final effect in activeEffects) {
      total += effect.manaRegen;
    }
    return total;
  }

  ///Başka bir yetenek veya item kullanılınca Ghost Walk'un mana regen'ini kapatır.
  void _endGhostWalkManaRegen() {
    activeEffects.removeWhere((effect) => effect.manaRegen > 0);
  }

  ///Increases the player's current mana by the base mana regeneration rate per second.
  ///
  ///If the current mana is greater than the total mana, it sets currentMana to maxMana.
  ///
  ///this function is called inside the [_timer] object
  void _regenerateMana() {
    if (currentMana < maxMana) {
      currentMana += manaRegen;
      if (currentMana > maxMana) {
        currentMana = maxMana;
      }
    }
  }

  ///Decreases the player's current mana by the specified amount.
  ///
  ///[val] The amount of mana to be spent.
  void _spendMana(double val) {
    currentMana -= val;
  }

  void _addMana(double val) {
    currentMana += val;
    if (currentMana > maxMana) {
      currentMana = maxMana;
    }
  }
  ///-----     End Mana     -----///

  ///-----     Gold     -----///
  int _userGold = 1000;
  int get userGold => _userGold;
  set userGold(int gold) => _userGold = gold;

  //kazanılan
  int get gainedGold => ((roundProgress+1) * 512) + 420;
  //erken bitirme bonusu
  int get bonusGold => (remainingTime ~/ 4) * (roundProgress+1);
  // total
  int get totalEarnedGold => gainedGold + bonusGold;

  void _addGold(int val) {
    _userGold += val;
    SoundManager.instance.playItemSellSound();
  }

  void _spendGold(int val) {
    _userGold -= val;
    SoundManager.instance.playItemBuySound();
  }

  bool isAdWatched = false;

  void addGoldAfterWatchingAd(int goldAmount) {
    _addGold(goldAmount);
    isAdWatched = true;
    notifyListeners();
  }

  final int midasGold = 360;
  bool get _hasMidas => inventory.any((element) => element.item == Items.Hand_of_midas);

  void _addMidasGold() {
    if (_hasMidas) {
      _addGold(midasGold);
      SoundManager.instance.playItemSound(Items.Hand_of_midas.name);
    }
  }
  ///-----     End Gold     -----///

  ///-----     Inventory     -----///
  final List<Item> _inventory = [];
  List<Item> get inventory => _inventory;

  final List<Item> _consumableItems = [];
  List<Item> get consumableItems => _consumableItems;

  ///Her Yeteneğe %6 hasar ekler + SS 2x damage
  bool get hasAghanimScepter => _consumableItems.any((element) => element.item == Items.Aghanims_scepter);
  ///EMP mana çalar
  bool get hasAghanimShard => _consumableItems.any((element) => element.item == Items.Aghanims_shard);

  void addItemToInventory(Item item) {
    item.item.consumable
      ? _consumableItems.add(item)
      : _inventory.add(item);
    _spendGold(item.item.cost);
    currentMana = maxMana;
    updateView();
  }

  void removeItemFromInventory(Item item) {
    _inventory.remove(item);
    _addGold((item.item.cost * 0.75).toInt());
    currentMana = maxMana;
    updateView();
  }

  void upgradeItem(Item upgradedItem, int cost, List<Item> removeItems) {
    for (final item in removeItems) {
      final invItem = _inventory.firstWhere((element) => element.item == item.item);
      _inventory.remove(invItem);
      //Witch Blade otomatikteyse Parasma da otomatik başlar
      upgradedItem.isAutoUse = invItem.isAutoUse;
    }
    _inventory.add(upgradedItem);
    _spendGold(cost);
    currentMana = maxMana;
    updateView();
  }

  ///Kayıtlı oyunu yükler. Kayıttaki altın itemlerin değerini de içerir,
  ///itemler güncel fiyattan geri alınır. Altın 0'ın altına düşmez.
  ///
  ///Örnek: kayıt 4575 altın ve MKB, MKB artık 5000 altın = 0 altın ve MKB
  void loadSavedGame(SaveProps savedGame) {
    roundProgress = savedGame.roundProgress;
    userGold = savedGame.userGold;
    for (final name in [...savedGame.inventoryItems, ...?savedGame.consumableItems]) {
      addItemToInventory(Item(item: Items.values.byName(name)));
    }
    userGold = math.max(0, userGold);
    updateView();
  }

  ///Tek sefer alınabilen item'ın kendisi veya yükseltilmiş hali envanterde mi?
  ///true ise mağaza satın almaya izin vermez.
  ///
  ///Örnek: Starforge varken Kaya alınamaz, Kaya varken Starforge alınabilir.
  ///Örnek: Daedalus'ta buyOnce olmadığı için istenildiği kadar alınabilir.
  bool isBuyOnceItemOwned(Items item) {
    if (!item.buyOnce) return false;
    return inventory.any((element) => _isSameOrBuiltFrom(element.item, item));
  }

  ///[item], [base]'in kendisi mi veya ondan mı yapılmış?
  ///requiredItems zincirini sonuna kadar geriye doğru takip eder.
  ///
  ///Örnek: item Starforge, base Kaya
  ///  Starforge = Kaya mı?     Hayır, Meteor Hammer'dan yapılmış, ona bak
  ///  Meteor Hammer = Kaya mı? Hayır, Kaya'dan yapılmış, ona bak
  ///  Kaya = Kaya mı?          Evet, true
  bool _isSameOrBuiltFrom(Items item, Items base) {
    if (item == base) return true;
    return item.requiredItems?.any((required) => _isSameOrBuiltFrom(required, base)) ?? false;
  }

  ///[item] alınırken harcanacak, envanterdeki alt itemler.
  ///Fiyatları yeni item'ın fiyatından düşer.
  ///
  ///Gereken item yoksa onun da alt item'ına bakılır.
  ///
  ///Örnek: Starforge (6000) alınıyor
  ///  Envanterde Meteor Hammer varsa: [Meteor Hammer], 6000 - 2750 = 3250 altın
  ///  Envanterde sadece Kaya varsa:   [Kaya],          6000 - 2000 = 4000 altın
  ///  İkisi de yoksa:                 [],              6000 altın
  List<Items> getOwnedComponents(Items item) {
    final components = <Items>[];
    for (final required in item.requiredItems ?? <Items>[]) {
      final isOwned = inventory.any((element) => element.item == required);
      if (isOwned) {
        components.add(required);
      } else {
        components.addAll(getOwnedComponents(required));
      }
    }
    return components;
  }
  ///-----     End Inventory     -----///

  ///-----     Item Usage     -----///
  void onPressedItem(Item item) async {
    if (!started) { // If the started variable is false, play a meep merp sound and return from the function.
      SoundManager.instance.playMeepMerp();
      return;
    }

    final bool isItemUsed = item.onPressed(currentMana);

    if (isItemUsed) {
      _endGhostWalkManaRegen();
      _spendMana(item.item.activeProps.manaCost ?? 0);

      if (item.item.hasSound) {
        if (item.item.name.contains(Items.Dagon.name)) {
          SoundManager.instance.playItemSound(Items.Dagon.name);
        } else if (item.item == Items.Starforge) {
          SoundManager.instance.playItemSound(Items.Meteor_hammer.name);
        } else {
          SoundManager.instance.playItemSound(item.item.name);
        }
      }

      if (item.item == Items.Arcane_boots) {
        startSharedCooldown([Items.Arcane_boots]);
        _useArcaneBoots(item);
        return;
      } else if (item.item == Items.Refresher_orb) {
        _useRefresherOrb(item);
        return;
      } else if (item.item == Items.Bloodthorn || item.item == Items.Orchid) {
        startSharedCooldown([Items.Bloodthorn, Items.Orchid]);
      } else if (item.item == Items.Witch_blade || item.item == Items.Parasma) {
        startSharedCooldown([Items.Witch_blade, Items.Parasma]);
      }

      final effectDelay = item.item.activeProps.effectDelay;
      if (effectDelay > Duration.zero) {
        updateView();
        await Future.delayed(effectDelay);
        //Meteor düşmeden round bittiyse etkisi olmaz
        if (!started && !isWraithKingReviving) return;
      }

      _addItemEffect(item.item);
      updateView();
    }
  }

  void _useArcaneBoots(Item item) {
    _addMana(item.item.activeProps.activeBonuses.mana);
    updateView();
  }

  ///Otomatiğe alınan itemi bekleme süresi dolunca kullanır.
  ///
  ///Örnek: Parasma otomatikte = yaklaşık 12 saniyede bir zehirler
  void _useAutoItems() {
    if (!started) return;
    for (final item in inventory) {
      if (item.isAutoUse && item.isReady) {
        item.startCooldown();
        _addItemEffect(item.item);
      }
    }
  }

  ///Otomatik kullanımı açar veya kapatır.
  void toggleAutoUse(Item item) {
    item.isAutoUse = !item.isAutoUse;
    updateView();
  }

  void _useRefresherOrb(Item item) {
    _resetCooldowns(withRefresherOrb: false);
    _updateAbilityHudView();
  }

  void startSharedCooldown(List<Items> group) {
    for (final item in inventory) {
      if (group.contains(item.item)) {
        item.startCooldown();
      }
    }
  }
  ///-----     End Item Usage     -----///

  ///-----     Abilities     -----///
  //F-D Keys Casted Abilities
  //Creates a list of Ability objects to hold the abilities casted with the F and D keys.
  final List<Ability> _castedAbilities = [];
  List<Ability> get castedAbilities => _castedAbilities;
  bool castedAbilitiesToggle = true; //trigger update view

  ///Adds the selected ability to the castedAbilities list and removes the old ability if it exists.
  ///
  ///If two abilities with the same combine property follow each other, the second one is not added.
  ///
  ///[ability] An Ability object representing the used ability.
  void switchAbility(Ability ability) {
    if (_castedAbilities.isNotEmpty && ability.spell.combination == _castedAbilities.first.spell.combination) return;
    _castedAbilities.insert(0, ability);
    while (_castedAbilities.length > 2) {
      _castedAbilities.removeLast();
    }
    castedAbilitiesToggle = !castedAbilitiesToggle;
    updateView();
  }

  //Creates a list of Ability objects, each corresponding to a spell in the Spells enum.
  //Return A list of Ability objects representing spell cooldowns.
  List<Ability> spellCooldowns = Spell.values.map((e) => Ability(spell: e)).toList();

  ///Yeteneğin saniyede verdiği hasar. Her seviye %2 ekler.
  ///Aghanim's Scepter 3 seviye ekler ve Sun Strike'ı 2 katına çıkarır.
  ///
  ///Örnek: 10. seviyede Ice Wall = 48 + %20 = 57.6, Scepter ile 48 + %26 = 60.48
  double getSpellDamage(Spell spell) {
    int level = UserManager.instance.user.level;
    if (hasAghanimScepter) level += 3;

    final damage = spell.damage + (spell.damage * level * 0.02);
    final isDoubled = hasAghanimScepter && spell == Spell.sun_strike;
    return isDoubled ? damage * 2 : damage;
  }

  //Executed when a spell button is pressed.
  void onPressedAbility(Spell spell) async {
    if (!started) { // If the started variable is false, play a meep merp sound and return from the function.
      SoundManager.instance.playMeepMerp();
      return;
    }
    final index = Spell.values.indexOf(spell); // Gets the index number of the selected spell.
    final bool isAbilityUsed = spellCooldowns[index].onPressed(currentMana); // Checks if the selected spell can be used, and assigns true to the isAbilityUsed variable if it can.
    if (isAbilityUsed) { // If the selected spell was used
      _endGhostWalkManaRegen();
      _spendMana(spell.mana); // Mana is spent equal to the mana value of the chosen spell.
      updateView(); // Update the player's view.
      await Future.delayed(spell.effectDelay);
      //Büyü inmeden round bittiyse etkisi olmaz
      if (!started && !isWraithKingReviving) return;
      if (hasAghanimShard && spell == Spell.emp) {
        _addMana(225);
        updateView();
      }
      else if(hasAghanimShard && spell == Spell.ghost_walk) {
        activeEffects.add(ActiveEffect(remainingSeconds: 15, manaRegen: 10));
      }
      activeEffects.add(ActiveEffect(remainingSeconds: spell.duration, damage: getSpellDamage(spell)));
      updateView();
    }
  }

  bool abilityHudToggle = false; ////trigger update view after using refresher orb

  void _updateAbilityHudView() {
    abilityHudToggle = !abilityHudToggle;
    updateView();
  }
  ///-----     End Abilities     -----///

  ///-----     Round Flow     -----///
  /// Function that starts the game. Creates a timer that repeats every second and initiates the game loop.
  // When the button that uses this function is clicked, it disappears until the next round.
  // Calculates the damage that the player deals to the bosses, manages the bosses' health, and the player's mana.
  // If the timer is already active, the function returns.
  // Also stops the timer depending on whether the boss is dead or the time is up.
  // Calls the updateView() function to update the display.
  void startGame() async {
    //Buton görünürlüğü Selector'ın son build'inden geliyor; bayrak set edildikten
    //sonraki ilk frame'e kadar eski değer geçerli olduğu için tıklama sızabilir.
    //Bu guard o frame boşluğunu kapatır.
    if (!isBetweenRounds) return;
    isSavingEnabled = false;
    await nextRound();
    if (!hasHornSoundStopped) return;
    startTimer();
  }

  ///This function prepares the game for the next round by setting various variables.
  Future<void> nextRound() async {
    if (!hornSoundPlayed) {
      SoundManager.instance.playHorn();
      isHornSoundPlaying = true;
      hornSoundPlayed = true;
      updateView();
      await Future.delayed(const Duration(seconds: 8));
      hasHornSoundStopped = true;
      isHornSoundPlaying = false;
    }
    if (hasHornSoundStopped == false) return;
    started = true;
    currentBossAlive = true;
    roundProgress++;
    currentBoss = bossList[roundProgress];
    currentBossHp = currentBoss.health;
    SoundManager.instance.playBossEnteringSound(currentBoss);
    timeProgress = 0;
    elapsedTime = 0;
    last5SecondsDamage.clear();
    maxDps = 0;
    physicalDamage = 0;
    physicalPercentage = 0;
    magicalDamage = 0;
    magicalPercentage = 0;
    isAdWatched = false;
    updateView();
  }

  void startTimer() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _increaseTime();
      _autoHit();
      _useAutoItems();
      _hitWithSpell();
      _updateDps();
      _regenerateMana();
      _updateActiveEffects();
      _checkRoundEnd();
      //if (!started) timer.cancel();
      updateView();
    });
  }

  ///is boss dead or time's up
  ///
  ///This expression queries whether the game should be terminated by checking,
  ///if either the boss is dead or the time limit has been reached,
  ///both of which are termination conditions.
  ///
  ///this function is called inside the [_timer] object
  void _checkRoundEnd() async {
    if (currentBossHp <= 0) {
      if (currentBoss == Bosses.wraith_king && !isWraithKingReincarnated) {
        await reviveWraithKing();
        return;
      }
      log('Boss down');
      _timer?.cancel();
      _timer = null;
      started = false;
      _clearActiveEffects();
      isRoundEnding = true; //snap animasyonu boyunca yeni round başlatılmasını engeller
      dps = 0;

      ///Sonuç değerleri, aşağıdaki animasyon beklemelerinden ÖNCE dondurulur.
      ///Aksi halde bekleme sırasında state değişirse (bkz. [isRoundEnding])
      ///skor modeli yanlış boss/süre/hasar ile kurulur.
      final defeatedBoss = currentBoss;
      final defeatedRound = roundProgress + 1;
      final model = _createScoreModel(boss: defeatedBoss, round: defeatedRound);
      final int expGain = (defeatedRound * 6) + (remainingTime ~/ 8);
      final int earnedGold = totalEarnedGold;
      final int premiumGold = UserManager.instance.user.isPremium ? (defeatedRound + 3) * 100 : 0;
      final bool isLastRound = defeatedRound == Bosses.values.length;

      _addGold(earnedGold + premiumGold);
      await Future.delayed(const Duration(milliseconds: 100)); //snap işleminde 100 ms sonrasını baz almak için
      SoundManager.instance.playBossDeathSound(defeatedBoss);
      await snapBoss();

      ///Bekleme sırasında oyun resetlendiyse (ekrandan çıkış / disposeGame)
      ///bayrak temizlenmiş olur; artık geçersiz bir sonuç göstermemeliyiz.
      if (!isRoundEnding) return;
      isRoundEnding = false;

      currentBossAlive = false;
      _addMidasGold();
      updateView();
      _showRoundResultDialog(
        model: model,
        boss: defeatedBoss,
        expGain: expGain,
        earnedGold: earnedGold,
        bossHpLeft: 0,
        bossDefeated: true,
      );
      isSavingEnabled = true;
      if (isLastRound) _reset();
      return;
    }

    if (timeProgress >= roundDuration) {
      log('Time out');
      SoundManager.instance.playBossTauntSound(currentBoss);
      final timedOutRound = roundProgress + 1;
      _showRoundResultDialog(
        model: _createScoreModel(boss: currentBoss, round: timedOutRound),
        boss: currentBoss,
        expGain: (timedOutRound * 6) + (remainingTime ~/ 8),
        earnedGold: totalEarnedGold,
        bossHpLeft: currentBossHp,
        timeUp: true,
      );
      //burada reklam izlerke başa sarcak
      //TODO:
      _reset();
      return;
    }
  }

  Future<void> reviveWraithKing() async {
    SoundManager.instance.playWraithKingReincarnation();
    isWraithKingReincarnated = true;
    _timer?.cancel();
    _timer = null;
    started = false;
    //Canlanma arası da bir geçiş durumu: started false olduğu için shop/ayar
    //ekranları ve yeni round bu 3 saniyede açılabiliyordu.
    isRoundEnding = true;
    isWraithKingReviving = true;
    updateView();
    //TODO: 4 5 sn yap ve canlandığı canı düşür
    for (int second = 0; second < 3; second++) {
      await Future.delayed(const Duration(seconds: 1));
      //Bu sırada oyundan çıkıldıysa (_reset bayrağı temizler) timer'ı yeniden
      //başlatmıyoruz; aksi halde ekran kapandıktan sonra arka planda çalışmaya devam ederdi.
      if (!isRoundEnding) return;
      _updateActiveEffects(); //canlanma sırasında etkilerin süresi işlemeye devam eder
    }
    isRoundEnding = false;
    isWraithKingReviving = false;
    currentBossHp = currentBoss.health * 0.375; //canının %37.5'i ile geri döner
    started = true;
    startTimer();
    updateView();
  }

  ///Round sonucu skor modelini o anki değerlerle oluşturur.
  ///
  ///Bu fonksiyon her zaman `await` içermeyen senkron bir blokta,
  ///yani round bittiği anda çağrılmalıdır. Aksi halde beklemeler sırasında
  ///değişen state yüzünden yanlış boss/süre/hasar kaydedilir.
  BossBattle _createScoreModel({required Bosses boss, required int round}) {
    return BossBattle(
      uid: UserManager.instance.user.uid,
      name: UserManager.instance.user.username,
      round: round,
      boss: boss.getDbName,
      time: elapsedTime,
      averageDps: averageDps,
      maxDps: math.max(maxDps, averageDps), //5 saniyeden kısa süren roundlarda maxDps 0 kalır
      physicalDamage: physicalDamage,
      magicalDamage: magicalDamage,
      items: inventory.map((e) => e.item.getName).toList(),
    );
  }

  void _showRoundResultDialog({
    required BossBattle model,
    required Bosses boss,
    required int expGain,
    required int earnedGold,
    required double bossHpLeft,
    bool timeUp = false,
    bool bossDefeated = false,
  }) {
    if (bossDefeated) {
      UserManager.instance.updateBestBossTimeScore(boss, model.time, model);
    }
    AchievementManager.instance.updateBoss();
    AchievementManager.instance.updateMiscGold(userGold);
    if (boss == Bosses.wraith_king && bossDefeated) {
      AchievementManager.instance.updateMiscKillWk();
    }
    if (boss == Bosses.wraith_king || timeUp) {
      AchievementManager.instance.updatePlayedGame();
    }

    UserManager.instance.addExp(expGain);
    currentMana = maxMana;
    _resetCooldowns();
    _updateAbilityHudView();

    AppDialogs.showScaleFadeDialog(
      content: BossResultRoundDialogContent(
        model: model,
        boss: boss,
        totalEarnedGold: earnedGold + (_hasMidas ? midasGold : 0),
        earnedExp: UserManager.instance.expCalc(expGain),
        timeUp: timeUp,
        isLast: model.round != Bosses.values.length,
        bossHpLeft: bossHpLeft,
      ),
      action: BossResultRoundDialogAction(
        boss: boss,
        timeUp: timeUp,
        model: model,
      ),
    );
  }
  ///-----     End Round Flow     -----///

  ///-----     Reset & Update     -----///
  ///Update listened variables
  void updateView() {
    notifyListeners();
  }

  void _resetCooldowns({bool withRefresherOrb = true}) {
    for (final element in spellCooldowns) {
      element.resetCooldown();
    }
    if (withRefresherOrb) {
      for (final element in inventory) {
        element.resetCooldown();
      }
      return;
    }
    //refresher orb dışındaki bütün eşyaların cooldown'larını sıfırla
    for (final element in inventory) {
      final bool isItemRefresherOrb = element.item == Items.Refresher_orb;
      if (!isItemRefresherOrb) element.resetCooldown();
      else element.startCooldown(); //envanterdeki bütün Refresher'lar cooldown'a girer
    }
  }

  ///Reset progress values
  void _reset({bool clearAbilityHud = true}) {
    _timer?.cancel();
    _timer = null;
    started = false;
    isRoundEnding = false;
    isHornSoundPlaying = false;
    hornSoundPlayed = false;
    hasHornSoundStopped = false;
    dps = 0;
    maxDps = 0;
    physicalDamage = 0;
    physicalPercentage = 0;
    magicalDamage = 0;
    magicalPercentage = 0;
    last5SecondsDamage.clear();
    elapsedTime = 0;
    roundProgress = -1;
    timeProgress = 0;
    _resetCooldowns();
    _castedAbilities.clear();
    _inventory.clear();
    _consumableItems.clear();
    snapIsDone = true;
    currentBossAlive = false;
    currentBoss = Bosses.values.first;
    currentBossHp = currentBoss.health;
    isWraithKingReincarnated = false;
    isWraithKingReviving = false;
    _clearActiveEffects();
    currentMana = maxMana;
    isSavingEnabled = false;
    _userGold = 10000;
    if (clearAbilityHud) {
      _updateAbilityHudView();
    }
  }

  ///Resets the game values and stops the timer object.
  ///Otherwise, when re-entering the mode,
  ///it would continue to work with the old values,
  ///and the timer would keep running in the background.
  ///
  ///That's why we call this function in the dispose method of the view."
  /// ```dart
  /// late BossProvider provider;
  ///
  ///@override
  ///void initState() {
  ///  provider = context.read<BossProvider>();
  ///  super.initState();
  ///}
  ///
  /// @override
  ///void dispose() {
  ///  provider.disposeGame(); //we used here
  ///  super.dispose();
  ///}
  /// ```
  void disposeGame() {
    _reset(clearAbilityHud: false);
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
  }
  ///-----     End Reset & Update     -----///
}
