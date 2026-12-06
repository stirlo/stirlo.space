/** Draw a lightweight flyby above the original nebula on WebGL and canvas. */
export function createVoyageFallback(canvas) {
  const ctx = canvas.getContext('2d');
  let showing = false;
  return (view, mouseX, mouseY, motion) => {
    if (!ctx) return;
    if (!view) {
      if (showing) canvas.hidden = true;
      showing = false;
      return;
    }
    showing = true;
    canvas.hidden = false;
    const width = Math.max(1, Math.round(innerWidth * 0.75));
    const height = Math.max(1, Math.round(innerHeight * 0.75));
    if (canvas.width !== width) canvas.width = width;
    if (canvas.height !== height) canvas.height = height;
    ctx.clearRect(0, 0, width, height);
    const { sector, progress, passage } = view;
    const x = width / 2 + (sector.x + (progress - 0.45) * 0.18 - mouseX * 0.045) * height;
    const y = height / 2 - (sector.y - mouseY * 0.045) * height;
    const size = height * sector.size * passage;
    const alpha = Math.min(1, progress * 28, (1 - progress) * 12) * (motion ? 1 : 0.72);
    const kind = sector.type;
    const hue = 165 + sector.shade * 175;
    ctx.save();
    ctx.translate(x, y);
    ctx.globalAlpha = alpha;
    const glow = ctx.createRadialGradient(-size * 0.25, -size * 0.22, 0, 0, 0, size * 1.9);
    glow.addColorStop(0, `hsla(${hue}, 82%, 75%, .68)`);
    glow.addColorStop(1, `hsla(${hue}, 82%, 28%, 0)`);
    if (kind === 7 || kind === 8 || kind === 11) {
      ctx.rotate(sector.tilt);
      ctx.lineWidth = Math.max(1, size * 0.05);
      ctx.strokeStyle = kind === 8 ? '#f08f56' : '#e4be91';
      for (let ring = 0; ring < 3; ring++) {
        ctx.beginPath();
        ctx.ellipse(0, 0, size * (1.24 + ring * 0.2), size * (0.32 + ring * 0.057), 0, 0, 2 * Math.PI);
        ctx.stroke();
      }
      ctx.rotate(-sector.tilt);
    }
    if (kind >= 5 && kind <= 8) {
      const surface = ctx.createRadialGradient(-size * 0.48, -size * 0.27, 0, 0, 0, size);
      surface.addColorStop(0, kind === 8 ? '#050309' : `hsl(${kind === 6 ? 202 : hue}, 44%, 47%)`);
      surface.addColorStop(1, '#090712');
      ctx.fillStyle = surface;
      ctx.beginPath();
      ctx.arc(0, 0, size * (kind === 8 ? 0.63 : 1), 0, 2 * Math.PI);
      ctx.fill();
    } else {
      ctx.fillStyle = glow;
      const radius = kind === 1 || kind === 3 ? size * 0.9 : size * 1.9;
      ctx.fillRect(-radius, -radius, radius * 2, radius * 2);
      if (kind === 4) {
        ctx.fillStyle = '#fbe5ba';
        ctx.beginPath();
        ctx.arc(size * 0.62, -size * 0.28, size * 0.12, 0, 2 * Math.PI);
        ctx.fill();
      }
    }
    ctx.restore();
  };
}
