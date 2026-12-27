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
  }
}
