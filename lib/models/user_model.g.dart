// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserModelAdapter extends TypeAdapter<UserModel> {
  @override
  final typeId = 0;

  @override
  UserModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0,
        field1,
        field2,
        field3,
        field4,
        field5,
        field6,
        field7,
        field8,
        field9,
        field10,
        field11,
        field12,
        field13,
        field14,
        field15,
        field16,
        field17,
        field18,
        field19,
        field20,
        field21;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        case 6:
          field6 = reader.read();
        case 7:
          field7 = reader.read();
        case 8:
          field8 = reader.read();
        case 9:
          field9 = reader.read();
        case 10:
          field10 = reader.read();
        case 11:
          field11 = reader.read();
        case 12:
          field12 = reader.read();
        case 13:
          field13 = reader.read();
        case 14:
          field14 = reader.read();
        case 15:
          field15 = reader.read();
        case 16:
          field16 = reader.read();
        case 17:
          field17 = reader.read();
        case 18:
          field18 = reader.read();
        case 19:
          field19 = reader.read();
        case 20:
          field20 = reader.read();
        case 21:
          field21 = reader.read();
        default:
          reader.read();
      }
    }
    return UserModel(
      uid: field0 as String?,
      username: field1 as String,
      challangerLife: (field2 as num).toInt(),
      bestChallengerScore: (field3 as num).toInt(),
      bestTimerScore: (field4 as num).toInt(),
      bestComboScore: (field5 as num).toInt(),
      level: (field6 as num).toInt(),
      exp: (field7 as num).toDouble(),
      expMultiplier: (field8 as num).toDouble(),
      talentTree: (field9 as Map?)?.cast<String, dynamic>(),
      achievements: (field10 as Map?)?.cast<String, dynamic>(),
      bestBossScores: (field11 as Map?)?.cast<String, dynamic>(),
      lastPlayed: field12 as String?,
      isSubscribed: field13 as bool?,
      subscriptionCount: (field14 as num?)?.toInt(),
      lastSubscriptionDate: field15 as String?,
      subscriptionHistory: (field16 as List?)?.cast<String>(),
      hasPurchased: field17 as bool?,
      purchaseCount: (field18 as num?)?.toInt(),
      lastPurchaseDate: field19 as String?,
      isAdminGrantedPremium: field20 as bool?,
      isPremiumSuspended: field21 as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, UserModel obj) {
    writer
      ..writeByte(22)
      ..writeByte(0)
      ..write(obj.uid)
      ..writeByte(1)
      ..write(obj.username)
      ..writeByte(2)
      ..write(obj.challangerLife)
      ..writeByte(3)
      ..write(obj.bestChallengerScore)
      ..writeByte(4)
      ..write(obj.bestTimerScore)
      ..writeByte(5)
      ..write(obj.bestComboScore)
      ..writeByte(6)
      ..write(obj.level)
      ..writeByte(7)
      ..write(obj.exp)
      ..writeByte(8)
      ..write(obj.expMultiplier)
      ..writeByte(9)
      ..write(obj.talentTree)
      ..writeByte(10)
      ..write(obj.achievements)
      ..writeByte(11)
      ..write(obj.bestBossScores)
      ..writeByte(12)
      ..write(obj.lastPlayed)
      ..writeByte(13)
      ..write(obj.isSubscribed)
      ..writeByte(14)
      ..write(obj.subscriptionCount)
      ..writeByte(15)
      ..write(obj.lastSubscriptionDate)
      ..writeByte(16)
      ..write(obj.subscriptionHistory)
      ..writeByte(17)
      ..write(obj.hasPurchased)
      ..writeByte(18)
      ..write(obj.purchaseCount)
      ..writeByte(19)
      ..write(obj.lastPurchaseDate)
      ..writeByte(20)
      ..write(obj.isAdminGrantedPremium)
      ..writeByte(21)
      ..write(obj.isPremiumSuspended);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
