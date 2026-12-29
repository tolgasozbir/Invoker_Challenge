import '../enums/items.dart';
import '../services/sound_manager.dart';
import 'base_models/base_cooldown_model.dart';

class Item extends ICooldownModel {
  Items item;
  Item({required this.item});

  ///Uzun basınca açılıp kapanır. Açıkken bekleme dolunca item kendiliğinden kullanılır.
  bool isAutoUse = false;

  ///Bekleme süresi doldu mu?
  bool get isReady {
    final cooldown = Duration(seconds: (item.activeProps.cooldown ?? 0).toInt());
    return DateTime.now().difference(lastPressedAt) > cooldown;
  }

  @override
  bool onPressed(double currentMana) {
    if (item.activeProps.cooldown == null) return false;

    if (!isReady) {
      SoundManager.instance.playCooldownSound();
      return false;
    }

    if (currentMana < (item.activeProps.manaCost ?? 0)) {
      SoundManager.instance.playNoManaSound();
      return false;
    }

    lastPressedAt = DateTime.now();
    return true;
    //TODO: İTEM SOUND //BOSS PROVİDER'DAN BURAYA TAŞIYABİLİRSİN- SWİTCH-CASE'DE DAHİL
  }

}
