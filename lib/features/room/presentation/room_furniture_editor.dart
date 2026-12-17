/// Injected into the fixed-camera scene only in the editor. Pointer moves stay
/// in the WebView. Flutter requests a snapshot only on save or exit.
const roomFurnitureEditor = r'''
function startEditor(scene, nodes, placements) {
  scene.updateMatrixWorld(true);
  const floor = nodes.get('floor');
  const inverse = floor.parent.matrixWorld.clone().invert();
  const point = floor.position.clone();
  // Cache a separate floor rectangle for each mesh, in model coordinates.
  // Quarter turns keep these rectangles axis-aligned, including chair parts.
  function measure(node) {
    const parts = [];
    node.traverse(mesh => {
      const vertices = mesh.geometry?.attributes.position;
      if (!vertices) return;
      const matrix = mesh.matrixWorld.clone().premultiply(inverse);
      let l = Infinity, r = -Infinity, t = Infinity, b = -Infinity;
      for (let i = 0; i < vertices.count; i++) {
        point.fromBufferAttribute(vertices, i).applyMatrix4(matrix);
        l = Math.min(l, point.x); r = Math.max(r, point.x);
        t = Math.min(t, point.z); b = Math.max(b, point.z);
      }
      parts.push({l, r, t, b});
    });
    return parts;
  }
  const bounds = parts => ({
    l: Math.min(...parts.map(p => p.l)), r: Math.max(...parts.map(p => p.r)),
    t: Math.min(...parts.map(p => p.t)), b: Math.max(...parts.map(p => p.b)),
  });
  const limits = bounds(measure(floor));
  const items = new Map();
  for (const item of placements) {
    const name = item.objectNodeName;
    if (furnitureNodes[name] !== item.furnitureTypeCode) continue;
    const node = nodes.get(name);
    const parts = measure(node);
    const box = bounds(parts);
    const cx = (box.l + box.r) / 2, cz = (box.t + box.b) / 2;
    for (const p of parts) {
      p.l -= cx; p.r -= cx; p.t -= cz; p.b -= cz;
    }
    items.set(item.furnitureTypeCode, {
      node, parts, cx, cz, turn: 0, isBox: item.furnitureTypeCode === 'box',
      start: node.position.clone(), rotation: node.quaternion.clone(),
      dx: node.position.x - cx, dz: node.position.z - cz,
      hx: (box.r - box.l) / 2, hz: (box.b - box.t) / 2,
    });
  }

  const clamp = (v, min, max) => Math.max(min, Math.min(max, v));
  let selected = null, boundsFrame = null;
  const projected = point.clone();
  function reportBounds() {
    boundsFrame = null;
    const item = items.get(selected);
    if (!item?.node.visible) return;
    const camera = scene.getCamera();
    camera.updateMatrixWorld(true);
    let l = 1, r = 0, t = 1, b = 0;
    item.node.updateMatrixWorld(true);
    item.node.traverse(mesh => {
      if (!mesh.geometry?.attributes.position) return;
      if (!mesh.geometry.boundingBox) mesh.geometry.computeBoundingBox();
      const {min, max} = mesh.geometry.boundingBox;
      for (const x of [min.x, max.x]) for (const y of [min.y, max.y])
        for (const z of [min.z, max.z]) {
          projected.set(x, y, z).applyMatrix4(mesh.matrixWorld).project(camera);
          const u = clamp((projected.x + 1) / 2, 0, 1);
          const v = clamp((1 - projected.y) / 2, 0, 1);
          l = Math.min(l, u); r = Math.max(r, u);
          t = Math.min(t, v); b = Math.max(b, v);
        }
    });
    if (l < r && t < b) post('RoomEdit', JSON.stringify({selection: selected, bounds: [l,t,r,b]}));
  }
  function select(code) {
    selected = code;
    reportBounds();
  }
  function queueBounds() {
    if (boundsFrame == null) boundsFrame = requestAnimationFrame(reportBounds);
  }
  new ResizeObserver(queueBounds).observe(room);
  const up = point.clone().set(0, 1, 0);
  function fits(hx, hz) {
    return [hx, hz, limits.l, limits.r, limits.t, limits.b].every(Number.isFinite) &&
      2 * hx <= limits.r - limits.l && 2 * hz <= limits.b - limits.t;
  }
  function place(item, x, z) {
    const {node, hx, hz, dx, dz} = item;
    if (!fits(hx, hz) || !Number.isFinite(x) || !Number.isFinite(z)) return false;
    item.cx = clamp(x, limits.l + hx, limits.r - hx);
    item.cz = clamp(z, limits.t + hz, limits.b - hz);
    node.position.x = item.cx + dx;
    node.position.z = item.cz + dz;
    node.updateMatrixWorld(true);
    scene.queueRender();
    queueBounds();
    return true;
  }
  function rotate(item) {
    if (!item.isBox && !fits(item.hz, item.hx)) return;
    item.turn = (item.turn + 1) % 4;
    item.node.quaternion.setFromAxisAngle(up, -item.turn * Math.PI / 2)
      .multiply(item.rotation);
    [item.dx, item.dz] = [-item.dz, item.dx];
    [item.hx, item.hz] = [item.hz, item.hx];
    for (const p of item.parts) [p.l, p.r, p.t, p.b] = [-p.b, -p.t, p.l, p.r];
    scene.queueShadowRender?.();
    if (item.isBox) {
      // Keep the yard anchor fixed while recalculating the footprint.
      item.cx = item.node.position.x - item.dx;
      item.cz = item.node.position.z - item.dz;
      scene.queueRender();
      queueBounds();
    } else {
      place(item, item.cx, item.cz);
    }
  }
  function collision() {
    const visible = [...items].filter(([, item]) => item.node.visible);
    for (let i = 0; i < visible.length; i++) {
      const [a, one] = visible[i];
      for (const [b, two] of visible.slice(i + 1)) {
        const dx = two.cx - one.cx, dz = two.cz - one.cz;
        if (Math.abs(dx) >= one.hx + two.hx || Math.abs(dz) >= one.hz + two.hz) continue;
        // Just touching is fine. Allow for floating point roundoff.
        const eps = 0.00001;
        if (one.parts.some(p => two.parts.some(q =>
          p.r > q.l + dx + eps && p.l < q.r + dx - eps &&
          p.b > q.t + dz + eps && p.t < q.b + dz - eps))) return [a, b];
      }
    }
    return null;
  }

  // Map screen deltas to the plane through the object's centre. The inverse
  // projection and starting offset stay fixed for the entire drag.
  let drag = null;
  function begin(id, x, y, code) {
    const item = items.get(code);
    if (drag || !item?.node.visible || item.isBox) return;
    const camera = scene.getCamera();
    camera.updateMatrixWorld(true);
    const rect = room.getBoundingClientRect();
    if (!(rect.width > 0 && rect.height > 0) || !fits(item.hx, item.hz)) return;
    const local = item.node.parent.matrixWorld.clone().invert();
    const eye = camera.position.clone().setFromMatrixPosition(camera.matrixWorld)
      .applyMatrix4(local);
    const ray = eye.clone();
    const planeY = item.node.position.y;
    const project = (u, v, height = planeY) => {
      ray.set(2 * (u - rect.left) / rect.width - 1,
        1 - 2 * (v - rect.top) / rect.height, 0).unproject(camera)
        .applyMatrix4(local).sub(eye);
      if (!Number.isFinite(ray.y) || Math.abs(ray.y) < 1e-8) return null;
      const distance = (height - eye.y) / ray.y;
      if (!Number.isFinite(distance) || distance < 0) return null;
      ray.multiplyScalar(distance).add(eye);
      return [ray.x, ray.y, ray.z].every(Number.isFinite) ? ray : null;
    };
    const start = project(x, y);
    if (!start) return;
    drag = {id, item, project, x, y, ox: item.cx - start.x, oz: item.cz - start.z,
      cx: item.cx, cz: item.cz, moved: false};
  }
  function move(id, x, y) {
    if (!drag || drag.id !== id) return;
    if (!drag.moved && Math.hypot(x - drag.x, y - drag.y) < 2) return;
    const {item, project, ox, oz} = drag;
    const hit = project(x, y);
    if (hit && place(item, hit.x + ox, hit.z + oz)) drag.moved = true;
  }
  function end(id, cancelled = false) {
    if (!drag || drag.id !== id) return false;
    const last = drag;
    drag = null;
    if (last.moved) {
      scene.queueShadowRender?.();
      scene.queueRender();
    }
    if (cancelled && last.moved) place(last.item, last.cx, last.cz);
    return last.moved;
  }
  function snapshot(request, check) {
    const poses = {};
    for (const [code, item] of items) {
      const {position: p, quaternion: q, scale: s} = item.node;
      if (!item.turn && p.distanceToSquared(item.start) < 1e-12) continue;
      poses[code] = {
        position: {x:p.x,y:p.y,z:p.z},
        rotationQuaternion: {x:q.x,y:q.y,z:q.z,w:q.w},
        scale: {x:s.x,y:s.y,z:s.z},
      };
    }
    post('RoomEdit', JSON.stringify({request, poses, overlap: check ? collision() : null}));
  }
  globalThis.roomEdit = ({action, code, visible, request, x, y}) => {
    const item = items.get(code);
    switch (action) {
      case 'select': select(code); break;
      case 'rotate': if (!drag && item?.node.visible) rotate(item); break;
      case 'visibility':
        if (!item) break;
        setVisible(item.node, visible);
        scene.queueShadowRender?.();
        scene.queueRender();
        break;
      case 'handleStart': {
        // Project the handle's actual screen position so its drag delta
        // corresponds to the point the user grabbed.
        const rect = room.getBoundingClientRect();
        begin('handle', rect.left + x * rect.width, rect.top + y * rect.height, code);
        break;
      }
      case 'handleMove':
        if (drag?.id === 'handle') move('handle', drag.x + x, drag.y + y);
        break;
      case 'handleEnd': end('handle'); break;
      case 'handleCancel': end('handle', true); break;
      case 'save': case 'close':
        if (drag) end(drag.id);
        snapshot(request, action === 'save');
        break;
    }
  };
  return {begin, move, end};
}
''';
