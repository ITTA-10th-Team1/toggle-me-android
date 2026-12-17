import 'room_data.dart';

class RoomFurnitureCatalog {
  const RoomFurnitureCatalog(this.label, this.asset, this.node);

  final String label;
  final String asset;
  final String node;

  static const byCode = {
    'mirror': RoomFurnitureCatalog('거울', 'img_room_edit_mirror.webp', 'stand'),
    'fridge': RoomFurnitureCatalog('냉장고', 'img_room_edit_fridge.webp', 'body'),
    'desk': RoomFurnitureCatalog('책상', 'img_room_edit_desk.webp', 'desk'),
    'vanity': RoomFurnitureCatalog(
      '화장대',
      'img_room_edit_vanity.webp',
      'vanity',
    ),
    'tv': RoomFurnitureCatalog('TV', 'img_room_edit_tv.webp', 'tv'),
    'box': RoomFurnitureCatalog('상자', 'img_room_edit_box.png', 'Box'),
  };

  static RoomFurnitureCatalog? forFurniture(RoomFurniture furniture) {
    final catalog = byCode[furniture.code];
    return catalog?.node == furniture.scene['objectNodeName'] ? catalog : null;
  }
}
