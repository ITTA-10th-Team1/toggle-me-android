import 'dart:convert';

import '../domain/room_data.dart';
import '../domain/room_furniture_catalog.dart';
import 'room_furniture_editor.dart';
import 'room_save_sparkle.dart';

String roomSceneBridgeFor(
  List<RoomFurniture> furniture, {
  int? sparklingFurnitureTypeId,
  bool editing = false,
}) {
  final bridge = roomSceneBridge.replaceFirst(
    'const placements = null;',
    'const placements = ${jsonEncode(furniture.map((item) => item.scene).toList())};',
  );
  if (editing) {
    return bridge.replaceFirst(
      'const startEditor = null;',
      roomFurnitureEditor,
    );
  }
  final target = furniture
      .where(
        (item) =>
            item.typeId == sparklingFurnitureTypeId &&
            !item.hidden &&
            RoomFurnitureCatalog.forFurniture(item) != null,
      )
      .firstOrNull;
  final nodeName = target?.scene['objectNodeName'];
  if (nodeName is! String || nodeName.isEmpty) return bridge;
  return bridge.replaceFirst('let onRoomReady = null;', '''
let onRoomReady = (viewer) => {
$roomSaveSparkle
  return playRoomSaveSparkle(viewer, ${jsonEncode(nodeName)});
};
''');
}

/// For model_viewer_plus 1.10.0's bundled model-viewer surface ID format.
/// Uses mesh IDs from the loaded GLB, not screen rectangles or material colors.
final roomSceneBridge = _roomSceneBridge
    .replaceFirst(
      'const defaultBox = null;',
      'const defaultBox = ${jsonEncode(RoomFurniture.yardBox)};',
    )
    .replaceFirst(
      'const furnitureNodes = null;',
      'const furnitureNodes = ${jsonEncode({for (final entry in RoomFurnitureCatalog.byCode.entries) entry.value.node: entry.key})};',
    );

const _roomSceneBridge = r'''
(() => {
  const room = document.querySelector('model-viewer');
  if (!room || room.dataset.toggleBridge === '5') return;
  room.dataset.toggleBridge = '5';
  const post = (channel, value) => {
    if (globalThis[channel]?.postMessage) globalThis[channel].postMessage(value);
  };
  const meshCategories = new Map();
  const furnitureNodes = null;
  const previousPlacements = {
    stand: [[-1.3948961734771728, 0.38799723982810974, 1.667795181274414],
            [0.5865176320075989, 0.39496466517448425, -0.5865176320075989, 0.39496463537216187],
            [0.25, 1, 0.55]],
    body: [[1.1741273403167725, 1.186818853020668, -1.438000932456924],
           [0, -0.7071065902709961, 0, 0.7071069478988647],
           [0.3, 1, 0.55]],
    desk: [[-1.0408016920089722, 0.385222852230072, -0.021670036017894745],
           [0, 0, 0, 1], [1, 1, 1]],
  };
  const closeTo = (actual, expected) => actual.every((v, i) =>
    Math.abs(v - expected[i]) < 0.0001);
  const setVisible = (node, visible) => {
    node.visible = visible;
    // The viewer's raycaster can also intersect hidden objects on layer 0.
    node.traverse(child => visible ? child.layers.enable(0) : child.layers.disable(0));
  };
  const defaultBox = null;
  const placements = null;
  const startEditor = null;
  let editor = null;
  let onRoomReady = null;
  const mark = (json, index, category, visited = new Set()) => {
    if (visited.has(index)) return;
    visited.add(index);
    const node = json.nodes?.[index];
    if (!node) return;
    if (Number.isInteger(node.mesh)) meshCategories.set(node.mesh, category);
    for (const child of node.children || []) mark(json, child, category, visited);
  };
  const lockCamera = () => {
    room.cameraControls = false;
    room.removeAttribute('camera-controls');
    room.autoRotate = false;
    room.disablePan = true;
    room.disableZoom = true;
    room.disableTap = true;
  };
  let loadedModel = null;
  const onLoad = () => {
    lockCamera();
    const json = room.originalGltfJson;
    if (json && json === loadedModel) return;
    loadedModel = json;
    meshCategories.clear();
    const visibleFurniture = new Set(Object.keys(furnitureNodes));
    {
      // model-viewer 1.10's bundled scene graph. Fail explicitly if it changes.
      const key = Object.getOwnPropertySymbols(room).find(s => s.description === 'scene');
      const scene = key && room[key];
      if (!scene?.traverse) { post('RoomStatus', 'error'); return; }
      const nodes = new Map();
      scene.traverse(node => { if (node.name) nodes.set(node.name, node); });
      // The GLB is framed before moving the box out to the yard. Preserve
      // the designer's room camera even for guests without server placements.
      if (placements !== null) visibleFurniture.clear();
      for (const item of placements ?? [defaultBox]) {
        const name = item.objectNodeName;
        if (!Object.prototype.hasOwnProperty.call(furnitureNodes, name) ||
            furnitureNodes[name] !== item.furnitureTypeCode) {
          if (Object.values(furnitureNodes).includes(item.furnitureTypeCode)) {
            post('RoomStatus', 'error');
            return;
          }
          continue;
        }
        const node = nodes.get(name);
        if (!node) { post('RoomStatus', 'error'); return; }
        const p = item.position, q = item.rotationQuaternion, s = item.scale;
        const position = [p?.x, p?.y, p?.z];
        const rotation = [q?.x, q?.y, q?.z, q?.w];
        const scale = [s?.x, s?.y, s?.z];
        if (![...position, ...rotation, ...scale].every(Number.isFinite) ||
            Math.hypot(...rotation) < 0.000001 || Math.min(...scale) <= 0) {
          post('RoomStatus', 'error');
          return;
        }
        // Existing rooms on the old default placement use the designer's new
        // layout while the server is being migrated. Keep custom transforms.
        const previous = previousPlacements[name];
        const usesPreviousScale = previous && closeTo(scale, previous[2]);
        const isPreviousDefault = previous &&
            closeTo(position, previous[0]) &&
            (closeTo(rotation, previous[1]) ||
             closeTo(rotation, previous[1].map(v => -v))) &&
            (usesPreviousScale || closeTo(scale, [1, 1, 1]));
        if (!isPreviousDefault) {
          node.position.set(...position);
          node.quaternion.set(...rotation).normalize();
          // Older variants sent mesh-export scales already baked into the model.
          if (!usesPreviousScale) node.scale.set(...scale);
        }
        node.traverse(child => { child.renderOrder = item.renderOrder; });
        node.updateMatrixWorld(true);
        if (!item.hidden) visibleFurniture.add(name);
      }
      for (const name of Object.keys(furnitureNodes)) {
        const node = nodes.get(name);
        if (node) setVisible(node, visibleFurniture.has(name));
      }
      scene.queueShadowRender?.();
      scene.queueRender?.();
      if (startEditor) {
        try {
          editor = startEditor(scene, nodes, placements);
        } catch (_) {
          post('RoomStatus', 'error');
          return;
        }
      }
    }
    if (json?.nodes) {
      json.nodes.forEach((node, index) => {
        if (visibleFurniture.has(node.name) || (editor && furnitureNodes[node.name])) {
          mark(json, index, furnitureNodes[node.name]);
        }
      });
    }
    post('RoomStatus', 'loaded');
    const showConfirmation = onRoomReady;
    onRoomReady = null;
    if (showConfirmation) {
      // Let the placed model render before raycasting its visible surface.
      const tryConfirmation = remainingFrames => {
        if (!room.isConnected) return;
        try {
          if (!showConfirmation(room) && remainingFrames > 0) {
            requestAnimationFrame(() => tryConfirmation(remainingFrames - 1));
          }
        } catch (error) {
          console.warn('Room save confirmation could not render', error);
        }
      };
      requestAnimationFrame(() => requestAnimationFrame(() => tryConfirmation(8)));
    }
  };
  room.addEventListener('load', onLoad);
  room.addEventListener('error', () => post('RoomStatus', 'error'));
  customElements.whenDefined('model-viewer').then(() => {
    lockCamera();
    if (room.loaded) onLoad();
  });

  function categoryAt(x, y) {
    if (!room.loaded || typeof room.surfaceFromPoint !== 'function') return null;
    const surface = room.surfaceFromPoint(x, y);
    if (typeof surface !== 'string') return null;
    const parts = surface.trim().split(/\s+/).map(Number);
    if (parts.length !== 8 || !parts.every(Number.isFinite) || !Number.isInteger(parts[0])) return null;
    return meshCategories.get(parts[0]) ?? null;
  }
  const pointers = new Set();
  let tap = null;
  room.addEventListener('pointerdown', event => {
    if (event.pointerType === 'mouse' && event.button !== 0) return;
    pointers.add(event.pointerId);
    if (pointers.size === 1) {
      if (editor) {
        const code = categoryAt(event.clientX, event.clientY);
        if (code) {
          post('RoomFurniture', code);
          editor.begin(event.pointerId, event.clientX, event.clientY, code);
        }
      }
    } else if (tap) {
      editor?.end(tap.id, true);
    }
    if (event.cancelable) event.preventDefault();
    room.setPointerCapture?.(event.pointerId);
    tap = pointers.size === 1 ? {
      id: event.pointerId, x: event.clientX, y: event.clientY,
      at: performance.now(), moved: false,
    } : null;
  }, {passive: false});
  room.addEventListener('pointermove', event => {
    editor?.move(event.pointerId, event.clientX, event.clientY);
    if (event.cancelable) event.preventDefault();
    if (tap?.id === event.pointerId &&
        Math.hypot(event.clientX - tap.x, event.clientY - tap.y) > 8) {
      tap.moved = true;
    }
  }, {passive: false});
  room.addEventListener('pointerup', event => {
    const candidate = tap;
    pointers.delete(event.pointerId);
    tap = null;
    if (editor?.end(event.pointerId)) return;
    if (!candidate || candidate.id !== event.pointerId || candidate.moved ||
        pointers.size || performance.now() - candidate.at > 600 ||
        Math.hypot(event.clientX - candidate.x, event.clientY - candidate.y) > 8) return;
    const category = categoryAt(event.clientX, event.clientY);
    if (category || editor) post('RoomFurniture', category || '');
  });
  const cancel = event => {
    editor?.end(event.pointerId, true);
    pointers.delete(event.pointerId);
    tap = null;
  };
  room.addEventListener('pointercancel', cancel);
  room.addEventListener('lostpointercapture', cancel);
})();
''';
