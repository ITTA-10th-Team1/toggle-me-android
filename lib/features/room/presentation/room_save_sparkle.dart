/// Plays a short confirmation over the visible bounds of the saved furniture.
const roomSaveSparkle = r"""
function playRoomSaveSparkle(viewer, nodeName, {
  reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches,
} = {}) {
  if (typeof viewer.surfaceFromPoint !== 'function') return false;
  const sceneKey = Object.getOwnPropertySymbols(viewer)
    .find(key => key.description === 'scene');
  const scene = viewer[sceneKey];
  const furniture = scene?.getObjectByName(nodeName);
  const camera = scene?.getCamera();
  if (!furniture?.visible || !camera) return false;

  scene.updateMatrixWorld(true);
  camera.updateMatrixWorld(true);
  let left = 1, right = -1, bottom = 1, top = -1;
  furniture.traverseVisible(node => {
    if (!node.isMesh) return;
    if (!node.geometry.boundingBox) node.geometry.computeBoundingBox();
    const bounds = node.geometry.boundingBox;
    if (!bounds || bounds.isEmpty()) return;
    const point = bounds.min.clone();
    for (const x of [bounds.min.x, bounds.max.x]) {
      for (const y of [bounds.min.y, bounds.max.y]) {
        for (const z of [bounds.min.z, bounds.max.z]) {
          point.set(x, y, z).applyMatrix4(node.matrixWorld).project(camera);
          if (point.z < -1 || point.z > 1) continue;
          left = Math.min(left, point.x);
          right = Math.max(right, point.x);
          bottom = Math.min(bottom, point.y);
          top = Math.max(top, point.y);
        }
      }
    }
  });
  if (left >= right || bottom >= top) return false;

  // Ray hits use the same mesh IDs as furniture taps. Mask only the frontmost
  // surface, so gaps in a model and overlapping objects stay untouched.
  const nodes = viewer.originalGltfJson?.nodes ?? [];
  const meshIds = new Set();
  function collectMeshes(node) {
    if (!node) return;
    if (Number.isInteger(node.mesh)) meshIds.add(node.mesh);
    for (const child of node.children ?? []) collectMeshes(nodes[child]);
  }
  collectMeshes(nodes.find(node => node.name === nodeName));
  if (meshIds.size === 0) return false;

  const viewerRect = viewer.getBoundingClientRect();
  const x0 = Math.max(0, (left + 1) * viewerRect.width / 2);
  const y0 = Math.max(0, (1 - top) * viewerRect.height / 2);
  const width = Math.min(viewerRect.width, (right + 1) * viewerRect.width / 2) - x0;
  const height = Math.min(viewerRect.height, (1 - bottom) * viewerRect.height / 2) - y0;
  if (width <= 0 || height <= 0) return false;

  if (typeof post === 'function') {
    post('RoomStatus', 'bounds:' + JSON.stringify([
      x0 / viewerRect.width, y0 / viewerRect.height,
      (x0 + width) / viewerRect.width, (y0 + height) / viewerRect.height,
    ]));
  }
  const columns = Math.min(30, Math.max(3, Math.ceil(width / 4)));
  const rows = Math.min(40, Math.max(3, Math.ceil(height / 4)));
  const cellWidth = width / columns;
  const cellHeight = height / rows;
  const hits = [];
  for (let y = 0; y < rows; y++) {
    for (let x = 0; x < columns; x++) {
      const hit = viewer.surfaceFromPoint(
        viewerRect.left + x0 + (x + .5) * cellWidth,
        viewerRect.top + y0 + (y + .5) * cellHeight,
      );
      hits.push(typeof hit === 'string' && meshIds.has(Number.parseInt(hit, 10)));
    }
  }

  const points = [];
  const outline = [];
  for (let y = 1; y < rows - 1; y++) {
    let start = null;
    for (let x = 1; x < columns; x++) {
      const i = y * columns + x;
      const inside = x < columns - 1 &&
        [i, i - 1, i + 1, i - columns, i + columns].every(j => hits[j]);
      if (inside) {
        start ??= x;
        points.push([(x + .5) * cellWidth, (y + .5) * cellHeight]);
      } else if (start !== null) {
        const runWidth = (x - start) * cellWidth;
        outline.push(`M${start * cellWidth} ${y * cellHeight}h${runWidth}v${cellHeight}h-${runWidth}Z`);
        start = null;
      }
    }
  }
  if (points.length === 0) return true; // Occluded: do not repeat the scan.

  document.querySelector('.room-save-sparkle')?.remove();
  const effect = document.createElement('div');
  effect.className = 'room-save-sparkle';
  effect.setAttribute('aria-hidden', 'true');
  Object.assign(effect.style, {
    position: 'fixed',
    left: (viewerRect.left + x0) + 'px',
    top: (viewerRect.top + y0) + 'px',
    width: width + 'px',
    height: height + 'px',
    clipPath: 'path("' + outline.join(' ') + '")',
    pointerEvents: 'none',
    zIndex: '3',
  });
  document.body.append(effect);

  const glow = document.createElement('div');
  glow.className = 'room-save-glow';
  Object.assign(glow.style, {
    position: 'absolute',
    inset: '0',
    backgroundColor: '#ffbf47',
    opacity: '.24',
  });
  effect.append(glow);
  if (!reduceMotion) {
    glow.animate([{opacity: .18}, {opacity: .55}, {opacity: .18}, {opacity: .4}, {opacity: 0}], {
      duration: 1500, easing: 'ease-out', fill: 'both',
    });
  }

  const starPositions = [[.25,.2], [.68,.16], [.46,.4], [.2,.59], [.75,.66], [.5,.82]];
  starPositions.forEach(([x, y], index) => {
    const [px, py] = points.reduce((nearest, candidate) => {
      const distance = ([u, v]) => (u - x * width) ** 2 + (v - y * height) ** 2;
      return distance(candidate) < distance(nearest) ? candidate : nearest;
    });
    const size = index % 2 === 0 ? 12 : 15;
    const star = document.createElement('span');
    star.textContent = '✦';
    Object.assign(star.style, {
      position: 'absolute',
      left: px + 'px',
      top: py + 'px',
      color: '#fffef4',
      font: size + 'px sans-serif',
      textShadow: '0 0 2px #6e3800, 0 0 6px #b76308',
      transform: 'translate(-50%, -50%)',
    });
    effect.append(star);
    if (reduceMotion) return;
    star.animate([
      {opacity: .4, transform: 'translate(-50%, -50%) scale(.65)'},
      {opacity: 1, transform: 'translate(-50%, -50%) scale(1.15)', offset: .32},
      {opacity: 0, transform: 'translate(-50%, -50%) scale(.6)'},
    ], {duration: 980, delay: index * 75, easing: 'ease-out', fill: 'both'});
  });
  setTimeout(() => effect.remove(), 1500);
  return true;
}
""";
