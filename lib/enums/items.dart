import '../constants/app_image_paths.dart';
import '../constants/locale_keys.g.dart';
import '../extensions/string_extension.dart';

enum DamageType {
  Physical,
  Magical,
  Pure,
}

enum AttackModifiers {
  CriticalStrike(damageType: DamageType.Physical),
  Pierce(damageType: DamageType.Magical);

  final DamageType damageType;

  const AttackModifiers({required this.damageType});
}

enum ItemType {
  Basic,
  Advanced,
}

enum Items {

  Null_talisman(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      mana: 60,
      manaRegen: 1.0,
    ),
    activeProps: ItemActiveProps(),
    cost: 500,
  ),

  Void_stone(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      manaRegen: 1.75,
    ),
    activeProps: ItemActiveProps(),
    cost: 700,
  ),

  Arcane_boots(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      mana: 250,
    ),
    activeProps: ItemActiveProps(
      cooldown: 40,
      manaCost: 0,
      activeBonuses: ItemActiveBonuses(
        mana: 175,
      ),
    ),
    cost: 1300, 
    hasSound: true,
  ),

  Power_treads(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      mana: 120,
      damage: 12,
    ),
    activeProps: ItemActiveProps(),
    cost: 1400,
  ),

  Phase_boots(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      damage: 18,
    ),
    activeProps: ItemActiveProps(),
    cost: 1450,
  ),

  Falcon_blade(
    itemType: ItemType.Basic,
    bonuses: ItemBonuses(
      damage: 14,
      manaRegen: 1.8,
    ),
    activeProps: ItemActiveProps(),
    cost: 1600,
  ),

  Veil_of_discord(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 24,
      manaCost: 25,
      duration: 16,
      activeBonuses: ItemActiveBonuses(
        extraSpellDamageTaken: 0.16,
      ),
    ),
    cost: 1700, 
    buyOnce: true,
    hasSound: true,
  ),

  Kaya(
    bonuses: ItemBonuses(
      spellAmp: 0.08,
      manaRegenAmp: 0.24,
    ),
    activeProps: ItemActiveProps(),
    cost: 2000,
    buyOnce: true,
  ),

  Hand_of_midas(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(),
    cost: 2200,
    buyOnce: true,
    hasSound: true,
  ),

  Aether_lens(
    bonuses: ItemBonuses(
      mana: 300,
      manaRegen: 2.5,
    ), 
    activeProps: ItemActiveProps(),
    cost: 2100,
    requiredItems: [Items.Void_stone],
  ),

  Meteor_hammer(
    bonuses: ItemBonuses(
      spellAmp: 0.12,
      manaRegenAmp: 0.50,
    ),
    activeProps: ItemActiveProps(
      cooldown: 24, 
      manaCost: 75, 
      duration: 6,
      effectDelay: Duration(seconds: 2),
      activeBonuses: ItemActiveBonuses(
        impactDamage: 150,
        magicalDamage: 75,
      ),
    ),
    cost: 2750,
    buyOnce: true,
    hasSound: true,
    requiredItems: [Items.Kaya],
  ),

  Vladmirs_offering(
    bonuses: ItemBonuses(
      bonusDamageRate: 0.18,
      manaRegen: 1.75,
    ),
    activeProps: ItemActiveProps(),
    cost: 2200,
  ),

  Crystalys(
    bonuses: ItemBonuses(
      damage: 24,
    ),
    activeProps: ItemActiveProps(),
    itemProcModifier: ItemProcModifier(
      modifier: AttackModifiers.CriticalStrike, 
      procChance: 20,
      critDamagePercent: 140,
    ),
    cost: 2250,
  ),

  Orchid(
    bonuses: ItemBonuses(
      damage: 20,
      mana: 200,
      manaRegen: 2.0,
    ),
    activeProps: ItemActiveProps(
      cooldown: 20,
      duration: 5,
      manaCost: 125,
      activeBonuses: ItemActiveBonuses(
        burstRate: 0.20,
      ),
    ),
    cost: 3275,
    hasSound: true,
  ),

  Ristuls_devotion(
    bonuses: ItemBonuses(
      damage: 10,
      bonusDamageRate: 0.24,
      manaRegen: 2.0,
    ),
    activeProps: ItemActiveProps(),
    cost: 3800,
    requiredItems: [Items.Vladmirs_offering],
  ),

  Ethereal_blade(
    bonuses: ItemBonuses(
      mana: 400,
      manaRegen: 3.0,
    ),
    activeProps: ItemActiveProps(
      cooldown: 30, 
      manaCost: 150, 
      duration: 8,
      activeBonuses: ItemActiveBonuses(
        magicResistReduction: 0.40,
        magicalDamage: 40,
      ),
    ),
    cost: 5200, 
    buyOnce: true,
    hasSound: true,
    requiredItems: [Items.Aether_lens],
  ),

  Monkey_king_bar(
    bonuses: ItemBonuses(
      damage: 40,
    ),
    activeProps: ItemActiveProps(),
    itemProcModifier: ItemProcModifier(
      modifier: AttackModifiers.Pierce, 
      procChance: 80,
      procDamage: 70,
    ),
    cost: 5000,
  ),

  Refresher_orb(
    bonuses: ItemBonuses(
      manaRegen: 8,
    ),
    activeProps: ItemActiveProps(
      cooldown: 180, 
      manaCost: 325,
    ),
    cost: 5000, 
    hasSound: true,
  ),

  Daedalus(
    bonuses: ItemBonuses(
      damage: 60,
    ),
    activeProps: ItemActiveProps(),
    itemProcModifier: ItemProcModifier(
      modifier: AttackModifiers.CriticalStrike, 
      procChance: 25,
      critDamagePercent: 180,
    ),
    cost: 5650,
    requiredItems: [Items.Crystalys],
  ),
  
  Starforge(
    bonuses: ItemBonuses(
      mana: 400,
      spellAmp: 0.12,
      manaRegenAmp: 0.50,
    ),
    activeProps: ItemActiveProps(
      cooldown: 24,
      manaCost: 175,
      duration: 6,
      effectDelay: Duration(seconds: 2),
      activeBonuses: ItemActiveBonuses(
        impactDamage: 150,
        impactMaxHealthRate: 0.01,
        magicalDamage: 100,
      ),
    ),
    cost: 6000,
    buyOnce: true,
    hasSound: true,
    requiredItems: [Items.Meteor_hammer],
  ),

  Eye_of_skadi(
    bonuses: ItemBonuses(
      mana: 1600,
      //damage: 40,
    ),
    activeProps: ItemActiveProps(),
    cost: 5200,
    isVisibleInShop: false,  
  ),
  
  Bloodthorn(
    bonuses: ItemBonuses(
      damage: 40,
      mana: 400,
      manaRegen: 4.0,
    ),
    activeProps: ItemActiveProps(
      cooldown: 20,
      duration: 5,
      manaCost: 125,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 40,
        burstRate: 0.25,
      ),
    ),
    cost: 6625,
    hasSound: true,
    requiredItems: [Items.Orchid],
  ),

  Witch_blade(
    bonuses: ItemBonuses(
      damage: 24,
      mana: 160,
      manaRegen: 1.2,
    ),
    activeProps: ItemActiveProps(
      cooldown: 16,
      duration: 4,
      manaCost: 0,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 40,
      ),
    ),
    cost: 2775,
    buyOnce: true,
    canAutoUse: true,
    //hasSound: true,
  ),
  
  Parasma(
    bonuses: ItemBonuses(
      damage: 40,
      mana: 480,
      manaRegen: 1.6,
    ),
    activeProps: ItemActiveProps(
      cooldown: 12,
      duration: 4,
      manaCost: 0,
      activeBonuses: ItemActiveBonuses(
        magicResistReduction: 0.20,
        magicalDamage: 64,
      ),
    ),
    cost: 5975,
    buyOnce: true,
    canAutoUse: true,
    //hasSound: true,
    requiredItems: [Items.Witch_blade],
  ),
  
  Dagon1(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 640,
      ),
    ),
    cost: 1480,
    hasSound: true,
    isVisibleInShop: false,
  ),  
  
  Dagon2(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 1280,
      ),
    ),
    cost: 2960,
    requiredItems: [Items.Dagon1],
    hasSound: true,
    isVisibleInShop: false,
  ),  
  
  Dagon3(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 1920,
      ),
    ),
    requiredItems: [Items.Dagon2],
    cost: 4440,
    hasSound: true,
    isVisibleInShop: false,
  ),  
  
  Dagon4(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 2560,
      ),
    ),
    requiredItems: [Items.Dagon3],
    cost: 5920,
    hasSound: true,
    isVisibleInShop: false,
  ),  
  
  Dagon5(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 3200,
      ),
    ),
    requiredItems: [Items.Dagon4],
    cost: 7400,
    hasSound: true,
    isVisibleInShop: false,
  ),

  Dagon(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(
      cooldown: 30,
      manaCost: 200,
      duration: 1,
      activeBonuses: ItemActiveBonuses(
        magicalDamage: 3200,
      ),
    ),
    cost: 7400,
    hasSound: true,
  ),
  
  Divine_rapier(
    bonuses: ItemBonuses(
      damage: 160,
    ),
    activeProps: ItemActiveProps(),
    cost: 9900,
  ),

  Aghanims_scepter(
    bonuses: ItemBonuses(
      mana: 400,
      damage: 10,
    ),
    activeProps: ItemActiveProps(),
    cost: 4200,
    consumable: true,
  ),
  
  Aghanims_shard(
    bonuses: ItemBonuses(),
    activeProps: ItemActiveProps(),
    cost: 1400,
    consumable: true,
  );

  // Aegis( //TODO:
  //   bonus: "",
  //   cost: 0,
  // );

  const Items({
    this.itemType = ItemType.Advanced,
    required this.bonuses, 
    required this.activeProps, 
    required this.cost, 
    this.hasSound = false, 
    this.consumable = false,
    this.buyOnce = false,
    this.canAutoUse = false,
    this.isVisibleInShop = true,
    this.itemProcModifier,
    this.requiredItems,
  });

  final ItemType itemType;
  final ItemBonuses bonuses;
  final ItemActiveProps activeProps;
  final ItemProcModifier? itemProcModifier;
  final int cost;

  final bool hasSound;

  final bool consumable;

  /// Whether only one can be owned at a time. Example: Kaya
  final bool buyOnce;

  ///Uzun basınca otomatik kullanıma alınabilir mi? Sadece mana harcamayan itemlerde.
  ///
  ///Örnek: Parasma = true, Dagon = false
  final bool canAutoUse;

  final bool isVisibleInShop;

  //final Items? upgradeTo;
  final List<Items>? requiredItems;
}

class ItemBonuses {
  final double mana;
  final double manaRegen;
  final double manaRegenAmp;
  final double damage;
  final double bonusDamageRate;
  final double spellAmp;

  const ItemBonuses({
    this.mana = 0,
    this.manaRegen = 0,
    this.manaRegenAmp = 0,
    this.damage = 0,
    this.bonusDamageRate = 0,
    this.spellAmp = 0,
  });
}

class ItemActiveBonuses {
  final double mana;
  //final double physicalDamage;
  final double magicalDamage;

  /// Extra spell damage the boss takes. Example: Veil of Discord = 0.16 (16%)
  final double extraSpellDamageTaken;

  /// Lowers the boss's magic resistance. Example: Ethereal Blade = 0.40 (40%)
  final double magicResistReduction;

  /// Share of the damage dealt while active that bursts at the end. Example: Orchid = 0.20 (20%)
  final double burstRate;

  /// Damage dealt once when the effect lands. Example: Meteor Hammer = 150
  final double impactDamage;

  /// Share of the boss's max health added to [impactDamage]. Example: Starforge = 0.01 (1%)
  final double impactMaxHealthRate;

  const ItemActiveBonuses({
    this.mana = 0,
    this.magicalDamage = 0,
    this.extraSpellDamageTaken = 0,
    this.magicResistReduction = 0,
    this.burstRate = 0,
    this.impactDamage = 0,
    this.impactMaxHealthRate = 0,
    //this.physicalDamage = 0,
  });
}

class ItemActiveProps {
  final double? cooldown;
  final double? manaCost;
  final double? duration;

  /// Time between using the item and its effect. Example: Meteor Hammer = 2 seconds
  final Duration effectDelay;
  final ItemActiveBonuses activeBonuses;

  const ItemActiveProps({this.cooldown, this.manaCost, this.duration, this.effectDelay = Duration.zero, this.activeBonuses = const ItemActiveBonuses()});
}

class ItemProcModifier {
  final AttackModifiers modifier;
  final int procChance;
  final int? critDamagePercent;
  final int? procDamage;

  const ItemProcModifier({
    required this.modifier, 
    required this.procChance, 
    this.critDamagePercent, 
    this.procDamage, 
  });
}

extension ItemExtension on Items {
  String get getName => name.replaceAll('_', ' ');
  String get image => '${ImagePaths.items}$name.png';
  String get activeTranslation => _ItemTranslations._translations[this]?.active.locale ?? '';
  String get bonusTranslation => _ItemTranslations._translations[this]?.bonus.locale ?? '';
}

class _ItemTranslations {
  static final Map<Items, _Translation> _translations = {
    for (var item in Items.values)
      item: _Translation(
        bonus: _itemBonuses[item] ?? '',
        active: _itemActives[item] ?? '',
      ),
  };

  static final Map<Items, String> _itemBonuses = {
    Items.Null_talisman: LocaleKeys.Item_Null_talisman_bonus,
    Items.Void_stone: LocaleKeys.Item_Void_stone_bonus,
    Items.Falcon_blade: LocaleKeys.Item_Falcon_blade_bonus,
    Items.Arcane_boots: LocaleKeys.Item_Arcane_boots_bonus,
    Items.Power_treads: LocaleKeys.Item_Power_treads_bonus,
    Items.Phase_boots: LocaleKeys.Item_Phase_boots_bonus,
    Items.Veil_of_discord: LocaleKeys.Item_Veil_of_discord_bonus,
    Items.Kaya: LocaleKeys.Item_Kaya_bonus,
    Items.Hand_of_midas: LocaleKeys.Item_Hand_of_midas_bonus,
    Items.Aether_lens: LocaleKeys.Item_Aether_lens_bonus,
    Items.Meteor_hammer: LocaleKeys.Item_Meteor_hammer_bonus,
    Items.Vladmirs_offering: LocaleKeys.Item_Vladmirs_offering_bonus,
    Items.Crystalys: LocaleKeys.Item_Crystalys_bonus,
    Items.Orchid: LocaleKeys.Item_Orchid_bonus,
    Items.Ristuls_devotion: LocaleKeys.Item_Ristuls_devotion_bonus,
    Items.Ethereal_blade: LocaleKeys.Item_Ethereal_blade_bonus,
    Items.Monkey_king_bar: LocaleKeys.Item_Monkey_king_bar_bonus,
    Items.Refresher_orb: LocaleKeys.Item_Refresher_orb_bonus,
    Items.Daedalus: LocaleKeys.Item_Daedalus_bonus,
    Items.Starforge: LocaleKeys.Item_Starforge_bonus,
    Items.Eye_of_skadi: LocaleKeys.Item_Eye_of_skadi_bonus,
    Items.Bloodthorn: LocaleKeys.Item_Bloodthorn_bonus,
    Items.Witch_blade: LocaleKeys.Item_Witch_blade_bonus,
    Items.Parasma: LocaleKeys.Item_Parasma_bonus,
    Items.Dagon: LocaleKeys.Item_Dagon_bonus,
    Items.Dagon1: LocaleKeys.Item_Dagon1_bonus,
    Items.Dagon2: LocaleKeys.Item_Dagon2_bonus,
    Items.Dagon3: LocaleKeys.Item_Dagon3_bonus,
    Items.Dagon4: LocaleKeys.Item_Dagon4_bonus,
    Items.Dagon5: LocaleKeys.Item_Dagon5_bonus,
    Items.Divine_rapier: LocaleKeys.Item_Divine_rapier_bonus,
    Items.Aghanims_scepter: LocaleKeys.Item_Aghanims_scepter_bonus,
    Items.Aghanims_shard: LocaleKeys.Item_Aghanims_shard_bonus,
  };

  static final Map<Items, String> _itemActives = {
    Items.Null_talisman: LocaleKeys.Item_Null_talisman_active,
    Items.Void_stone: LocaleKeys.Item_Void_stone_active,
    Items.Falcon_blade: LocaleKeys.Item_Falcon_blade_active,
    Items.Arcane_boots: LocaleKeys.Item_Arcane_boots_active,
    Items.Power_treads: LocaleKeys.Item_Power_treads_active,
    Items.Phase_boots: LocaleKeys.Item_Phase_boots_active,
    Items.Veil_of_discord: LocaleKeys.Item_Veil_of_discord_active,
    Items.Kaya: LocaleKeys.Item_Kaya_active,
    Items.Hand_of_midas: LocaleKeys.Item_Hand_of_midas_active,
    Items.Aether_lens: LocaleKeys.Item_Aether_lens_active,
    Items.Meteor_hammer: LocaleKeys.Item_Meteor_hammer_active,
    Items.Vladmirs_offering: LocaleKeys.Item_Vladmirs_offering_active,
    Items.Crystalys: LocaleKeys.Item_Crystalys_active,
    Items.Orchid: LocaleKeys.Item_Orchid_active,
    Items.Ristuls_devotion: LocaleKeys.Item_Ristuls_devotion_active,
    Items.Ethereal_blade: LocaleKeys.Item_Ethereal_blade_active,
    Items.Monkey_king_bar: LocaleKeys.Item_Monkey_king_bar_active,
    Items.Refresher_orb: LocaleKeys.Item_Refresher_orb_active,
    Items.Daedalus: LocaleKeys.Item_Daedalus_active,
    Items.Starforge: LocaleKeys.Item_Starforge_active,
    Items.Eye_of_skadi: LocaleKeys.Item_Eye_of_skadi_active,
    Items.Bloodthorn: LocaleKeys.Item_Bloodthorn_active,
    Items.Witch_blade: LocaleKeys.Item_Witch_blade_active,
    Items.Parasma: LocaleKeys.Item_Parasma_active,
    Items.Dagon: LocaleKeys.Item_Dagon_active,
    Items.Dagon1: LocaleKeys.Item_Dagon1_active,
    Items.Dagon2: LocaleKeys.Item_Dagon2_active,
    Items.Dagon3: LocaleKeys.Item_Dagon3_active,
    Items.Dagon4: LocaleKeys.Item_Dagon4_active,
    Items.Dagon5: LocaleKeys.Item_Dagon5_active,
    Items.Divine_rapier: LocaleKeys.Item_Divine_rapier_active,
    Items.Aghanims_scepter: LocaleKeys.Item_Aghanims_scepter_active,
    Items.Aghanims_shard: LocaleKeys.Item_Aghanims_shard_active,
  };

}

class _Translation {
  final String bonus;
  final String active;

  const _Translation({
    required this.bonus,
    required this.active,
  });
}
