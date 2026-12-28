import 'dart:typed_data';

/// Opens the full guide once when returning to the member room.
class TutorialReplayRequest {
  bool pending = true;
}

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
