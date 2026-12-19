import 'room_visibility.dart';

class RoomFurniture {
  /// No server ID is assigned to the yard box until it is in the room API.
  /// The sentinel is only used in the local layout, never for network calls.
  static const yardBox = <String, dynamic>{
    'furnitureTypeCode': 'box',
    'furnitureTypeId': -1,
    'objectNodeName': 'Box',
    'position': {'x': 4.1, 'y': 0.0, 'z': 2.35},
    'rotationQuaternion': {'x': 0, 'y': 0, 'z': 0, 'w': 1},
    'scale': {'x': .22, 'y': .22, 'z': .22},
    'hidden': false,
    'renderOrder': 6,
  };

  bool get isLocalBox => code == 'box' && typeId == -1;

  /// 피드 API에 전달할 서버 가구 ID
  int get feedTypeId => isLocalBox ? 4 : typeId;

  static List<RoomFurniture> withYardBox(List<RoomFurniture> items) => [
    for (final item in items)
      if (item.code == 'box' && !item.isLocalBox)
        RoomFurniture.fromJson({
          ...yardBox,
          ...item.scene,
          'objectNodeName': 'Box',
          if (RoomPose.parse(item.scene) == null) ...{
            for (final key in ['position', 'rotationQuaternion', 'scale'])
              key: yardBox[key],
          },
        }, localPose: item.localPose)
      else
        item,
    if (!items.any((item) => item.code == 'box'))
      RoomFurniture.fromJson(yardBox),
  ];

  RoomFurniture.fromJson(Map<String, dynamic> json, {this.localPose})
    : typeId = (json['furnitureTypeId'] as num).toInt(),
      code = _sceneCode(json),
      hidden = json['hidden'] as bool,
      scene = {
        ...json,
        'furnitureTypeCode': _sceneCode(json),
        ...?localPose?.values,
      };
  // The server currently uses bookshelf for the desk model. Keep the alias
  // scoped to that model so a future real bookshelf stays distinct.
  static String _sceneCode(Map<String, dynamic> json) =>
      json['furnitureTypeCode'] == 'bookshelf' &&
          json['objectNodeName'] == 'desk'
      ? 'desk'
      : json['furnitureTypeCode'] as String;

  final int typeId;
  final String code;
  final bool hidden;
  final Map<String, dynamic> scene;
  final RoomPose? localPose;

  RoomFurniture copyWith({bool? hidden, RoomPose? pose}) =>
      RoomFurniture.fromJson({
        ...scene,
        'hidden': hidden ?? this.hidden,
      }, localPose: pose ?? localPose);
}

/// Effective GLB transform, including the baked scale of older designs.
class RoomPose {
  RoomPose._(this.values);
  final Map<String, dynamic> values;

  static RoomPose? parse(Object? raw) {
    if (raw is! Map) return null;
    final result = <String, dynamic>{};
    for (final key in ['position', 'rotationQuaternion', 'scale']) {
      final vector = raw[key];
      if (vector is! Map) return null;
      final axes = key == 'rotationQuaternion' ? 'xyzw' : 'xyz';
      final parsed = <String, double>{};
      for (final axis in axes.split('')) {
        final n = vector[axis];
        if (n is! num || !n.isFinite || (key == 'scale' && n <= 0)) return null;
        parsed[axis] = n.toDouble();
      }
      if (key == 'rotationQuaternion' &&
          (parsed.values.fold<double>(0, (sum, v) => sum + v * v) - 1).abs() >
              .001) {
        return null;
      }
      result[key] = parsed;
    }
    return RoomPose._(result);
  }
}

class RoomData {
  const RoomData({
    required this.id,
    required this.floorId,
    required this.visibility,
    required this.furniture,
    required this.tags,
  });
  final int id;
  final int floorId;
  final RoomVisibility visibility;
  final List<RoomFurniture> furniture;
  final List<Map<String, dynamic>> tags;
}
