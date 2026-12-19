import 'dart:io';

import '../constants/app_strings.dart';

/// Platform and app version, added to Firestore records
/// (user, feedback, account deletion) so they can be told apart by platform.
Map<String, dynamic> get clientInfo => {
  'platform': Platform.operatingSystem,
  'appVersion': AppStrings.appVersion,
};
