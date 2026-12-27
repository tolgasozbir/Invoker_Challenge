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
import '../models/score_models/boss_battle.dart';
import '../services/achievement_manager.dart';
import '../services/sound_manager.dart';
import '../services/user_manager.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/dialog_contents/boss_result_dialog_content.dart';

class BossBattleProvider extends ChangeNotifier {
  Timer? _timer;
  final rng = math.Random();

  ///-----     Attack Damage     -----///
  //Oyuncunun boss'a her saniye yaptığı normal vuruşun hasarı.
  //
  //Örnek: 10. seviye, envanterde Phase Boots (+18) ve Vladmir (%16) var
  //  Seviyeden gelen hasar (baseDamage)       = 80
  //  Itemlerden gelen hasar (bonusDamage)     = 18
  //  Yüzdelik artış (bonusDamageRate)         = 0.16
  //  Toplam = (80 + 18) * 1.16 = 113.68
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

  ///Itemlerden gelen sabit hasarın toplamı.
  ///
  ///Örnek: Phase Boots (18) + Daedalus (56) = 74
  double get bonusDamage {
    double total = 0;
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.damage;
    }
    return total;
  }

  ///Itemlerden gelen yüzdelik hasar artışı. Sadece fiziksel hasarı etkiler.
  ///
  ///Örnek: Vladmir varsa 0.16 (%16), yoksa 0
  double get bonusDamageRate {
    double total = 0;
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.bonusDamageRate;
    }
    return total;
  }
  ///-----     End Attack Damage     -----///

  //Boss Game Values
  int elapsedTime = 0;
  int get getRemainingTime => timeUnits - elapsedTime;
  bool started = false;
  bool isHornSoundPlaying = false;
  bool hornSoundPlayed = false;
  bool hasHornSoundStopped = false;
  double spellDamage = 0; //Ability Damage
  double spellAmp = 0;
  double dps = 0; //Damage Per Seconds
  double averageDps = 0;
  double maxDps = 0;
  double physicalDamage = 0;
  double physicalPercentage = 0;
  double magicalDamage = 0;
  double magicalPercentage = 0;
  List<double> last5AttackDamage = [];
  bool isSavingEnabled = false;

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
  //

  //Circle Values
  int roundUnit = Bosses.values.length;
  int healthUnit = 48;
  int timeUnits = 180;
  int roundProgress = -1;
  double healthProgress = 0;
  double timeProgress = 0;
  //

  //Boss Values
  final bossList = Bosses.values;
  Bosses currentBoss = Bosses.values.first;
  bool currentBossAlive = false;
  double currentBossHp = 0;
  bool isWraithKingReincarnated = false;

  ///--- Snap Boss ---///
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
  //

  ///-----     Mana Bar Values     -----///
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

  late double currentMana = maxMana;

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

  ///Itemlerden gelen yüzdelik regen artışı.
  ///
  ///Örnek: Kaya varsa 0.24 (%24), yoksa 0
  double get manaRegenMultiplier {
    double total = 0;
    for (final item in [...inventory, ...consumableItems]) {
      total += item.item.bonuses.manaRegenAmp;
    }
    return total;
  }

  ///Aghanim's Shard varken Ghost Walk'un verdiği regen. Açıkken 10, kapalıyken 0.
  double ghostWalkManaRegenBonus = 0;

  ///Saniyede yenilenen toplam mana.
  ///
  ///Örnek: 10. seviye ve Kaya = 6.6 * 1.24 = 8.18, Ghost Walk açıkken 18.18
  double get manaRegen => baseManaRegen + (baseManaRegen * manaRegenMultiplier) + ghostWalkManaRegenBonus;

  ///Increases the player's current mana by the base mana regeneration rate per second.
  ///
  ///If the current mana is greater than the total mana, it sets currentMana to maxMana.
  ///
  ///this function is called inside the [_timer] object
  void _manaRegenFn() {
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
  ///-----     End Mana Bar Values     -----///

  ///-----     Inventory - Items     -----///
  
  int _userGold = 1000;
  int get userGold => _userGold;
  set userGold(int gold) => _userGold = gold;
  //kazanılan
  int get gainedGold => ((roundProgress+1) * 512) + 420;
  //erken bitirme bonusu
  int get bonusGold => (getRemainingTime ~/ 4) * (roundProgress+1);
  // total
  int get totalEarnedGold => gainedGold + bonusGold;

  bool isAdWatched = false;
  void addGoldAfterWatchingAd(int goldAmount) {
    _addGold(goldAmount);
    isAdWatched = true;
    notifyListeners();
  }

  void _addGold(int val) {
    _userGold += val;
    SoundManager.instance.playItemSellSound();
  }

  void _spendGold(int val) {
    _userGold -= val;
    SoundManager.instance.playItemBuySound();
  }

  final List<Item> _consumableItems = [];
  List<Item> get consumableItems => _consumableItems;
  ///Her Yeteneğe %6 hasar ekler + SS 2x damage
  bool get hasAghanimScepter => _consumableItems.any((element) => element.item == Items.Aghanims_scepter);
  ///EMP mana çalar
  bool get hasAghanimShard => _consumableItems.any((element) => element.item == Items.Aghanims_shard);

  final List<Item> _inventory = [];
  List<Item> get inventory => _inventory;

  bool _isActiveMidas = false;
  final int midasGold = 360;
  void _handOfMidasFn() {
    if (_isActiveMidas) {
      _addGold(midasGold);
      SoundManager.instance.playItemSound(Items.Hand_of_midas.name);
    }
  }

  void addItemToInventory(Item item) {
    item.item.consumable 
      ? _consumableItems.add(item) 
      : _inventory.add(item);
    _updateStats(item: item, isBuying: true); //buy item
    _spendGold(item.item.cost);
    currentMana = maxMana;
    updateView();
  }
  
  void removeItemToInventory(Item item) {
    _inventory.remove(item);
    _updateStats(item: item, isBuying: false); //sell item
    _addGold((item.item.cost * 0.75).toInt());
    currentMana = maxMana;
    updateView();
  }

  void upgradeItem(Item upgradedItem, int spendedGold, List<Item> removeItems) async {
    for (final item in removeItems) {
      final invItem = _inventory.firstWhere((element) => element.item == item.item);
      _inventory.remove(invItem);
      _updateStats(item: item, isBuying: false);
      await Future.delayed(Duration.zero);
    }
    _inventory.add(upgradedItem);
    _updateStats(item: upgradedItem, isBuying: true);
    currentMana = maxMana;
    _spendGold(spendedGold);
    updateView();
  }

  void _updateStats({required Item item, required bool isBuying}) {
    final itemBonus = item.item.bonuses;
    final int multiplier = isBuying ? 1 : -1;

    if (item.item == Items.Hand_of_midas) {
      final itemHasInventory = _inventory.any((element) => element.item == Items.Hand_of_midas);
      _isActiveMidas = itemHasInventory;
      return;
    }

    spellAmp += itemBonus.spellAmp * multiplier;
  }

  void applyCooldownForSimilarItems(List<Items> group) {
    for (final item in inventory) {
      if (group.contains(item.item)) {
        item.startCooldown();
      }
    }
  }

  void onPressedItem(Item item) async {
    if (!started) { // If the started variable is false, play a meep merp sound and return from the function.
      SoundManager.instance.playMeepMerp();
      return;
    }

    final bool isItemUsed = item.onPressed(currentMana);

    if (isItemUsed) {
      isLastClickGhostWalk = false;
      _spendMana(item.item.activeProps.manaCost ?? 0);

      if (item.item.hasSound) {
        if (item.item.name.contains(Items.Dagon.name)) {
          SoundManager.instance.playItemSound(Items.Dagon.name);
        } else {
          SoundManager.instance.playItemSound(item.item.name);
        }  
      }

      if (item.item == Items.Arcane_boots) {
        _useArcaneBoots(item);
        return;
      } else if (item.item == Items.Refresher_orb) {
        _useRefresherOrb(item);
        return;
      } else if (item.item == Items.Bloodthorn) {
        _useBloodThorn();
        applyCooldownForSimilarItems([Items.Bloodthorn, Items.Orchid]);
      }
      else if (item.item == Items.Orchid) {
        _useOrchid();
        applyCooldownForSimilarItems([Items.Bloodthorn, Items.Orchid]);
        return;
      }
      else if (item.item == Items.Witch_blade || item.item == Items.Parasma) {
        applyCooldownForSimilarItems([Items.Witch_blade, Items.Parasma]);
      }
      _modifyBonuses(item, true);
      await Future.delayed(
        Duration(seconds: item.item.activeProps.duration?.toInt() ?? 0), 
        () => _modifyBonuses(item, false),
      );
    }
  }

  void _useBloodThorn() {
    final duration = Duration(seconds: Items.Bloodthorn.activeProps.duration?.toInt() ?? 0);
    Future.delayed(duration, () {
      final burnDamage = last5AttackDamage.fold<double>(0, (a, b) => a + b) * 0.15;
      spellDamage += burnDamage;
      Future.delayed(Durations.extralong4, () => spellDamage -= burnDamage);
    });
  }

  void _useOrchid() {
    final duration = Duration(seconds: Items.Orchid.activeProps.duration?.toInt() ?? 0);
    Future.delayed(duration, () {
      final burnDamage = last5AttackDamage.fold<double>(0, (a, b) => a + b) * 0.10;
      spellDamage += burnDamage;
      Future.delayed(Durations.extralong4, () => spellDamage -= burnDamage);
    });
  }

  void _useArcaneBoots(Item item) {
    _addMana(item.item.activeProps.activeBonuses.mana);
    updateView();
  }

  void _useRefresherOrb(Item item) {
    _resetCooldowns(withRefresherOrb: false);
    _updateAbilityHudView();
  }

  bool triggerView = false; ////trigger update view after using refresher orb
  void _updateAbilityHudView() {
    triggerView = !triggerView; 
    updateView();
  }

  /// Resets the cooldown for all items of the same type.
  /// Only one item of the specified type can be used.
  /// Calls the onPressed method for the selected item.
  /// 
  /// Example usage:
  /// 
  /// ```dart
  /// _useItem(Items.Dagon);
  /// _useItem(Items.Ethereal_blade);
  /// ```
  // void _useItem(Items item) {
  //   final items = inventory.where((element) => element.item == item);
  //   for (final item in items) {
  //     item.onPressed(currentMana);
  //   }
  // }

  void _modifyBonuses(Item item, bool apply) {
    final activeBonuses = item.item.activeProps.activeBonuses;

    final multiplier = apply ? 1 : -1;

    spellDamage += multiplier * activeBonuses.magicalDamage;
    spellAmp    += multiplier * activeBonuses.spellAmp;

    ///Boss öldükten sonra spellAmp _updateManaAndBaseDamage() fonksiyonunda sıfırlanıyor.
    ///Bu sebeble e.blade veil gibi itemlerin durationları bittikten sonra çıkarma işlemi yapıldığından eksiye düşüyor
    ///Bunun önüne geçmek için aşşağıdaki kodu yazdık
    if (spellAmp < cSpellAmp) {
      spellAmp = cSpellAmp;
    }
    updateView();
  }

  //TODO: Buna bi çözüm bulalım _updateManaAndBaseDamage() içerisini değişkenleri getter yapsak ?
  double cSpellAmp = 0;
  void calculateSpellAmp() {
    cSpellAmp = 0;
    for (final item in inventory) {
      cSpellAmp += item.item.bonuses.spellAmp;
    }
  }

  ///-----     End Inventory - Items     -----///



  //F-D Keys Casted Abilities
  //Creates a list of Ability objects to hold the abilities casted with the F and D keys.
  final List<Ability> _castedAbility = [];
  List<Ability> get castedAbility => _castedAbility;
  bool abilitySwitch = true; //trigger update view

  ///Adds the selected ability to the castedAbility list and removes the old ability if it exists.
  ///
  ///If two abilities with the same combine property follow each other, the second one is not added.
  ///
  ///[ability] An Ability object representing the used ability.
  void switchAbility(Ability ability) {
    if (_castedAbility.isNotEmpty && ability.spell.combination == _castedAbility.first.spell.combination) return;
    _castedAbility.insert(0, ability);
    while (_castedAbility.length > 2) {
      _castedAbility.removeLast();
    }
    abilitySwitch = !abilitySwitch;
    updateView();
  }

  //Creates a list of Ability objects, each corresponding to a spell in the Spells enum.
  //Return A list of Ability objects representing spell cooldowns.
  List<Ability> spellCooldowns = Spell.values.map((e) => Ability(spell: e)).toList();

  bool isLastClickGhostWalk = false; //ghost walk'da mı değilmi diye kontrol ediyoruz shard varsa ve ghost walkdaysa mana regenleniyor
  ///Ghost Walk'un mana regen bonusunu açar.
  ///
  ///15 saniye dolunca, başka bir yetenek/item kullanılınca veya round bitince kapanır.
  void ghostWalkManaRegen() {
    ghostWalkManaRegenBonus = 10;

    var time = 0;
    Timer.periodic(const Duration(seconds: 1), (timer) {
      time++;
      if (time >= 15 || !isLastClickGhostWalk || !started) {
        timer.cancel();
        ghostWalkManaRegenBonus = 0;
      }
    });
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
      isLastClickGhostWalk = spell == Spell.ghost_walk;
      _spendMana(spell.mana); // Mana is spent equal to the mana value of the chosen spell.
      final double abilityDamageMultiplier = spell.damage * ((UserManager.instance.user.level + (hasAghanimScepter ? 1 : 0)) * 0.02); //max level 0.6 - %60
      double fullDamage = spell.damage + abilityDamageMultiplier;
      updateView(); // Update the player's view.
      await Future.delayed(spell.effectDelay);
      if (hasAghanimShard && spell == Spell.emp) {
        _addMana(225);
        updateView();
      } 
      else if (hasAghanimScepter && spell == Spell.sun_strike) {
        fullDamage *= 2;
      }
      else if(hasAghanimShard && spell == Spell.ghost_walk) {
        ghostWalkManaRegen();
      }
      spellDamage += fullDamage; // Adds the spell damage to the spellDamage variable.
      await Future.delayed(Duration(seconds: spell.duration), () => spellDamage -= fullDamage); // Wait for the spell's duration and subtract the spell damage from the spellDamage variable.
    }
  }
  //

  //-----     Game Functions    -----//

  ///Itemlerden gelen spell amp'i yeniden hesaplar ve manayı doldurur.
  void _updateManaAndBaseDamage({bool updateUI = true}) {
    //Reset Values
    spellAmp = 0;
    //Re-added item buffs
    for (final item in inventory) {
      _updateStats(item: item, isBuying: true);
    }
    for (final consumableItem in consumableItems) {
      _updateStats(item: consumableItem, isBuying: true);
    }
    currentMana = maxMana;
    if (updateUI) {
      updateView();
    }
  }

  void _calcDPS() {
    final lastHit = dps;
    last5AttackDamage.insert(0, lastHit);
    if (last5AttackDamage.length > 5) {
      last5AttackDamage.removeLast();
    }
    final total = last5AttackDamage.fold<double>(0, (a, b) => a + b);
    averageDps = total/last5AttackDamage.length;
    if (maxDps < averageDps) maxDps = averageDps;
    dps = averageDps;
    _calcDamagePercentage();
  }

  void _calcDamagePercentage() {
    final double totalDamage = physicalDamage + magicalDamage;
    physicalPercentage = (physicalDamage / totalDamage) * 100;
    magicalPercentage = (magicalDamage / totalDamage) * 100;
  }

  // A common function to get the highest critical strike rate or pierce damage.
  double getHighestModifierValue(AttackModifiers modifierType) {
    // Initial value is 100 for critical strike rate (1x normal), 0 for pierce damage.
    int highestValue = modifierType == AttackModifiers.CriticalStrike ? 100 : 0;

    // Iterate through each item in the inventory.
    for (final element in inventory) {
      final itemProcModifier = element.item.itemProcModifier;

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
              ? itemProcModifier.critRate 
              : itemProcModifier.procDamage;

          // Update the highest value if the current value is not null and greater than the highest value.
          if (value != null && value > highestValue) {
            highestValue = value;
          }
        }
      }
    }

    // Return the highest value, adjusted for critical strike rate if applicable.
    return modifierType == AttackModifiers.CriticalStrike 
        ? highestValue / 100 
        : highestValue.toDouble();
  }

  // Function to get the highest critical strike rate.
  double getHighestCriticalStrikeRate() => getHighestModifierValue(AttackModifiers.CriticalStrike);

  // Function to get the highest pierce damage.
  double getHighestPierceDamage() => getHighestModifierValue(AttackModifiers.Pierce);

  /// This function is triggered to perform an auto-hit every second.
  /// ```dart
  /// double baseDamage = level * 5 + (0-15)
  /// ```
  /// The [health] variable is the quotient of the boss's health value divided by [healthUnit].
  /// 
  /// The [totalDamage] variable is the ratio of the base damage to the boss's health.
  /// 
  /// [healthProgress] is added as the boss's health reduction progress.
  /// 
  /// [dps] adds the damage per second as DPS.
  /// 
  /// [currentBossHp] is updated as the boss's new health value.
  /// 
  /// this function is called inside the [_timer] object
  void _autoHit(){
    final double fullDamage = ((baseDamage+bonusDamage) + (bonusDamageRate * (baseDamage+bonusDamage)) + rng.nextInt(16)) * getHighestCriticalStrikeRate();
    final double health = currentBoss.health / healthUnit;
    final double totalDamage = fullDamage /health;
    healthProgress += totalDamage;
    physicalDamage += fullDamage;
    dps += fullDamage;
    currentBossHp = currentBoss.health - (healthProgress * health);
  }


  /// This function calculates the damage when a spell is used.
  /// ```dart
  /// double spellDamage = Spells.any.damage
  /// ```
  /// [damage] is the amount of damage itself, referred to as [spellDamage].
  /// 
  /// The [health] variable is the quotient of the boss's health value divided by [healthUnit].
  /// 
  /// The [totalDamage] variable is the ratio of the total damage to the boss's health.
  /// 
  /// [healthProgress] is added as the boss's health reduction progress.
  /// 
  /// [dps] adds the damage per second as DPS.
  /// 
  /// [currentBossHp] is updated as the boss's new health value.
  /// 
  ///this function is called inside the [_timer] object
  void _hitWithSpell() {
    final double pierceDamage = getHighestPierceDamage();

    // Calculate the total damage with spell damage, pierce damage, and spell amplification.
    final double rawDamage = spellDamage + pierceDamage;
    final double totalDamage = rawDamage + (rawDamage * spellAmp);

    // Update the DPS and magical damage.
    dps += totalDamage;
    magicalDamage += totalDamage;

    // Calculate the boss's health progress and update current HP.
    final double health = currentBoss.health / healthUnit;
    healthProgress += totalDamage / health;
    currentBossHp = currentBoss.health - (healthProgress * health);
  }

  ///This function increments the time variable by one to increase the game time.
  ///
  ///this function is called inside the [_timer] object
  void _increaseTime() {
    timeProgress++;
    elapsedTime++;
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
    calculateSpellAmp();
    started = true;
    currentBossAlive = true;
    roundProgress++;
    currentBoss = bossList[roundProgress];
    currentBossHp = currentBoss.health;
    SoundManager.instance.playBossEnteringSound(currentBoss);
    healthProgress = 0;
    timeProgress = 0;
    elapsedTime = 0;
    last5AttackDamage.clear();
    maxDps = 0;
    physicalDamage = 0;
    physicalPercentage = 0;
    magicalDamage = 0;
    magicalPercentage = 0;
    isAdWatched = false;
    updateView();
  }

  ///is boss dead or time's up
  ///
  ///This expression queries whether the game should be terminated by checking,
  ///if either the boss is dead or the time limit has been reached, 
  ///both of which are termination conditions.
  ///
  ///this function is called inside the [_timer] object
  void _isGameFinished() async {
    if (healthProgress >= healthUnit) {
      if (currentBoss == Bosses.wraith_king && !isWraithKingReincarnated) {
        await wraithKingReincarnation();
        return;
      }
      log('Boss down');
      _timer?.cancel();
      _timer = null;
      started = false;
      isRoundEnding = true; //snap animasyonu boyunca yeni round başlatılmasını engeller
      currentBossHp = 0; // eksi değer göstermemesi için
      dps = 0;

      ///Sonuç değerleri, aşağıdaki animasyon beklemelerinden ÖNCE dondurulur.
      ///Aksi halde bekleme sırasında state değişirse (bkz. [isRoundEnding])
      ///skor modeli yanlış boss/süre/hasar ile kurulur.
      final defeatedBoss = currentBoss;
      final defeatedRound = roundProgress + 1;
      final model = _createScoreModel(boss: defeatedBoss, round: defeatedRound);
      final int expGain = (defeatedRound * 6) + (getRemainingTime ~/ 8);
      final int earnedGold = totalEarnedGold;
      final int bonusGold = UserManager.instance.user.isPremium ? (defeatedRound + 3) * 100 : 0;
      final bool isLastRound = defeatedRound == Bosses.values.length;

      _addGold(earnedGold + bonusGold);
      await Future.delayed(const Duration(milliseconds: 100)); //snap işleminde 100 ms sonrasını baz almak için
      SoundManager.instance.playBossDeathSound(defeatedBoss);
      await snapBoss();

      ///Bekleme sırasında oyun resetlendiyse (ekrandan çıkış / disposeGame)
      ///bayrak temizlenmiş olur; artık geçersiz bir sonuç göstermemeliyiz.
      if (!isRoundEnding) return;
      isRoundEnding = false;

      currentBossAlive = false;
      _handOfMidasFn();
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

    if (timeProgress >= timeUnits) {
      log('Time out');
      SoundManager.instance.playBossTauntSound(currentBoss);
      final timedOutRound = roundProgress + 1;
      _showRoundResultDialog(
        model: _createScoreModel(boss: currentBoss, round: timedOutRound),
        boss: currentBoss,
        expGain: (timedOutRound * 6) + (getRemainingTime ~/ 8),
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

  Future<void> wraithKingReincarnation() async {
    currentBossHp = 0;
    SoundManager.instance.playWraithKingReincarnation();
    isWraithKingReincarnated = true;
    _timer?.cancel();
    _timer = null;
    started = false;
    //Canlanma arası da bir geçiş durumu: started false olduğu için shop/ayar
    //ekranları ve yeni round bu 3 saniyede açılabiliyordu.
    isRoundEnding = true;
    updateView();
    await Future.delayed(const Duration(seconds: 3)); //TODO: 4 5 sn yap ve healthprogressi yükselt
    //Bu sırada oyundan çıkıldıysa (_reset bayrağı temizler) timer'ı yeniden
    //başlatmıyoruz; aksi halde ekran kapandıktan sonra arka planda çalışmaya devam ederdi.
    if (!isRoundEnding) return;
    isRoundEnding = false;
    healthProgress = 30;
    started = true;
    timerFn();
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
      maxDps: maxDps,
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
    _updateManaAndBaseDamage();
    _resetCooldowns();
    _updateAbilityHudView();

    AppDialogs.showScaleFadeDialog(
      content: BossResultRoundDialogContent(
        model: model,
        boss: boss,
        totalEarnedGold: earnedGold + (_isActiveMidas ? midasGold : 0),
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
    timerFn();
  }

  void timerFn() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      dps = 0;
      _increaseTime();
      _autoHit();
      _hitWithSpell();
      _calcDPS();
      _manaRegenFn();
      _isGameFinished();
      //if (!started) timer.cancel();
      updateView();
    });
  }

  ///Update listened variables
  void updateView() {
    notifyListeners();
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
    averageDps = 0;
    maxDps = 0;
    physicalDamage = 0;
    physicalPercentage = 0;
    magicalDamage = 0;
    magicalPercentage = 0;
    last5AttackDamage.clear();
    elapsedTime = 0;
    roundProgress = -1;
    healthProgress = 0;
    timeProgress = 0;
    _resetCooldowns();
    _castedAbility.clear();
    _inventory.clear();
    _consumableItems.clear();
    snapIsDone = true;
    currentBossAlive = false;
    currentBoss = Bosses.values.first;
    isWraithKingReincarnated = false;
    _updateManaAndBaseDamage(updateUI: false);
    _isActiveMidas = false;
    isSavingEnabled = false;
    _userGold = 1000;
    if (clearAbilityHud) {
      _updateAbilityHudView();
    }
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
      else element.onPressed(currentMana); //fazladan refresher orb alınmışsa tıklanma fonksiyonunu çağırarak hepsini cooldown'a sokar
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

}
