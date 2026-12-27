///Boss savaşında belli bir süre açık kalan etki.
///
///Örnek: Veil of Discord = 16 saniye boyunca boss %16 fazla büyü hasarı alır
class ActiveEffect {
  ActiveEffect({
    required this.remainingSeconds,
    this.damage = 0,
    this.extraSpellDamageTaken = 0,
    this.magicResistReduction = 0,
    this.manaRegen = 0,
    this.burstRate = 0,
  });

  int remainingSeconds;

  ///Saniyede verilen büyü hasarı. Örnek: Meteor Hammer = 100
  final double damage;

  ///Boss'un aldığı büyü hasarındaki artış. Örnek: Veil of Discord = 0.16 (%16)
  final double extraSpellDamageTaken;

  ///Boss'un magic resist'indeki düşüş. Örnek: Ethereal Blade = 0.40 (%40)
  final double magicResistReduction;

  ///Saniyede verilen ek mana. Örnek: Aghanim's Shard ile Ghost Walk = 10
  final double manaRegen;

  ///Süre bitince, son 5 saniyede verilen hasarın ne kadarının patlayacağı.
  ///
  ///Örnek: Orchid = 0.10 (%10), Bloodthorn = 0.15 (%15)
  final double burstRate;
}
