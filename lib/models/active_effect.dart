import '../enums/items.dart';

///Boss savaşında belli bir süre açık kalan etki.
///
///Örnek: Veil of Discord = 16 saniye boyunca boss %16 fazla büyü hasarı alır
class ActiveEffect {
  ActiveEffect({
    required this.remainingSeconds,
    this.item,
    this.damage = 0,
    this.extraSpellDamageTaken = 0,
    this.magicResistReduction = 0,
    this.manaRegen = 0,
    this.burstRate = 0,
  });

  int remainingSeconds;

  ///Etkiyi açan item. Yeteneklerde null olur.
  final Items? item;

  ///Saniyede verilen büyü hasarı. Örnek: Meteor Hammer = 100
  final double damage;

  ///Boss'un aldığı büyü hasarındaki artış. Örnek: Veil of Discord = 0.16 (%16)
  final double extraSpellDamageTaken;

  ///Boss'un magic resist'indeki düşüş. Örnek: Ethereal Blade = 0.40 (%40)
  final double magicResistReduction;

  ///Saniyede verilen ek mana. Örnek: Aghanim's Shard ile Ghost Walk = 10
  final double manaRegen;

  ///Etki açıkken boss'a verilen toplam hasar.
  double accumulatedDamage = 0;

  ///Süre bitince [accumulatedDamage] değerinin ne kadarının patlayacağı.
  ///
  ///Örnek: Orchid = 0.10 (%10), Bloodthorn = 0.15 (%15)
  final double burstRate;
}
