// The game is made for a phone held upright. On a phone it fills the screen; on anything wider it is shown as an
// iPhone 17 Pro Max (440 x 956 points), made smaller or larger as a whole, so that everybody sees the same game.
const el = document.getElementById('phone');
export const phone = { w: 0, h: 0, k: 1, x: 0, y: 0 };
export function measure() {
  const upright = innerWidth / innerHeight < .64; document.body.classList.toggle('framed', !upright);
  const w = upright ? innerWidth : 440, h = upright ? innerHeight : 956, k = upright ? 1 : Math.min(1.25, (innerHeight - 20) / h);
  Object.assign(phone, { w, h, k, x: (innerWidth - w * k) / 2, y: (innerHeight - h * k) / 2 });
  Object.assign(el.style, { width: w + 'px', height: h + 'px', transform: `translate(${phone.x}px,${phone.y}px) scale(${k})` });
}
export const inside = (x, y) => [(x - phone.x) / phone.k, (y - phone.y) / phone.k]; // from the window to the phone
export function box(node) { const r = node.getBoundingClientRect(), [left, top] = inside(r.left, r.top); return { left, top, width: r.width / phone.k, height: r.height / phone.k, bottom: top + r.height / phone.k }; }
measure(); addEventListener('resize', measure);
