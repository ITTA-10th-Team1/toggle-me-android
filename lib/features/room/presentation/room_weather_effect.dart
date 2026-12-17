// Production version of the room weather preview. The app supplies the mode.
const roomWeatherEffect = r'''
(() => {
  let layer;
  globalThis.setRoomWeather = mode => {
    if (mode !== 'rain' && mode !== 'snow') {
      layer?.remove();
      layer = null;
      return;
    }
    if (layer?.dataset.mode === mode) return;

    if (!layer) {
      if (!document.getElementById('room-weather-style')) {
        const style = document.createElement('style');
        style.id = 'room-weather-style';
        style.textContent = `
          #weather-layer {position:absolute;inset:0;overflow:hidden;pointer-events:none;z-index:2;border-radius:16px}
          #weather-layer i {position:absolute;top:-25px;will-change:transform;animation:weather-fall linear infinite}
          #weather-layer[data-mode=rain] {background:linear-gradient(#849fb512,transparent)}
          #weather-layer[data-mode=rain] i {width:1.5px;height:19px;border-radius:2px;background:linear-gradient(transparent,#6596bcaa)}
          #weather-layer[data-mode=snow] i {width:6px;height:6px;border-radius:50%;background:#fff;box-shadow:0 0 3px #b1c8dc;animation-name:weather-snow}
          @keyframes weather-fall {to {transform:translate(-65px,calc(100vh + 50px))}}
          @keyframes weather-snow {
            50% {transform:translate(20px,calc(50vh + 25px))}
            to {transform:translate(-15px,calc(100vh + 50px))}
          }
          @media (prefers-reduced-motion: reduce) { #weather-layer {display:none} }
        `;
        document.head.append(style);
      }
      layer = document.createElement('div');
      layer.id = 'weather-layer';
      layer.setAttribute('aria-hidden', 'true');
      document.body.append(layer);
    }

    layer.dataset.mode = mode;
    layer.replaceChildren();
    const count = mode === 'rain' ? 65 : 40;
    for (let i = 0; i < count; i++) {
      const particle = document.createElement('i');
      particle.style.left = (Math.random() * 115) + '%';
      const seconds = mode === 'rain' ? .85 + Math.random() * .5 : 5 + Math.random() * 5;
      particle.style.animationDuration = seconds + 's';
      particle.style.animationDelay = (-Math.random() * seconds) + 's';
      particle.style.opacity = String(.35 + Math.random() * .6);
      if (mode === 'snow') {
        const size = 3 + Math.random() * 5;
        particle.style.width = size + 'px';
        particle.style.height = size + 'px';
      }
      layer.append(particle);
    }
  };
})();
''';
