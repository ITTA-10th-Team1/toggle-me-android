import 'dart:typed_data';

/// Kept only for the duration of a guided recording and its follow-up routes.
class TutorialRun {
  int? itemId;
  int? typeId;
  Uint8List? photo;
  String furnitureCode = '';
  String furnitureName = '';
  bool skipped = false;
  bool finished = false;
}
