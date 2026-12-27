///Boss savaşında belli bir süre açık kalan etki.
///
///Örnek: Veil of Discord = 16 saniye boyunca 0.16 spell amp
class ActiveEffect {
  ActiveEffect({
    required this.remainingSeconds,
    this.damage = 0,
    this.spellAmp = 0,
    this.manaRegen = 0,
    this.burstRate = 0,
  });

  int remainingSeconds;

  ///Saniyede verilen büyü hasarı. Örnek: Meteor Hammer = 100
  final double damage;

  ///Büyü hasarı artışı. Örnek: Veil of Discord = 0.16 (%16)
  final double spellAmp;

  ///Saniyede verilen ek mana. Örnek: Aghanim's Shard ile Ghost Walk = 10
  final double manaRegen;

  ///Süre bitince, son 5 saniyede verilen hasarın ne kadarının patlayacağı.
  ///
  ///Örnek: Orchid = 0.10 (%10), Bloodthorn = 0.15 (%15)
  final double burstRate;
}
