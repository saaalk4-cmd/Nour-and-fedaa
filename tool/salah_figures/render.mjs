// Draws the child of tool/salah_figures/postures.mjs praying, as soft 3D figures on a clear
// background: a signed distance field (figure.frag) marched in WebGL2 by headless Chromium.
//
//   node tool/salah_figures/render.mjs OUTDIR [SIZE=320] [names…]
//
// Each picture is drawn four times larger than SIZE and shrunk, so its edges are smooth.
// Needs Playwright with its Chromium. The pictures follow what is agreed on of each posture
// (content/drafts/salah_pictures/notes.json): change a posture only with the reviewer.
import { readFileSync, writeFileSync } from 'fs';
import { createRequire } from 'module';
import { postures } from './postures.mjs';

const { chromium } = createRequire(import.meta.url)('playwright');
const [out, size = '320', ...names] = process.argv.slice(2);
const frag = readFileSync(new URL('figure.frag', import.meta.url), 'utf8');

// Runs in the page: one posture to a WebP data URL.
async function draw({ frag, scene, size }) {
  const large = size * 4;
  const c = document.createElement('canvas');
  c.width = c.height = large;
  const gl = c.getContext('webgl2', { alpha: true, premultipliedAlpha: false, preserveDrawingBuffer: true, antialias: false });
  const shader = (type, source) => {
    const s = gl.createShader(type);
    gl.shaderSource(s, source);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    return s;
  };
  const program = gl.createProgram();
  // one triangle over the whole picture
  gl.attachShader(program, shader(gl.VERTEX_SHADER,
    '#version 300 es\nvoid main(){vec2 v=vec2(gl_VertexID%2*4-1,gl_VertexID/2*4-1);gl_Position=vec4(v,0,1);}'));
  gl.attachShader(program, shader(gl.FRAGMENT_SHADER, frag.replaceAll('COUNT', String(scene.prims.length))));
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
  gl.useProgram(program);
  const at = n => gl.getUniformLocation(program, n);
  gl.uniform4fv(at('A'), scene.prims.flatMap(q => [...q.a, q.ra]));
  gl.uniform4fv(at('B'), scene.prims.flatMap(q => [...q.b, q.rb]));
  gl.uniform4fv(at('M'), scene.prims.flatMap(q => [q.kind, q.mat, q.group, q.k]));
  gl.uniform3fv(at('colour'), scene.colours.flat());
  gl.uniform4f(at('view'), scene.yaw, scene.pitch, scene.zoom, 0);
  for (const [name, v] of [['centre', scene.centre], ['mat3d', scene.mat], ['head', scene.head], ['up', scene.up], ['fwd', scene.fwd]]) {
    gl.uniform3f(at(name), ...v);
  }
  gl.uniform1f(at('R'), scene.R);
  gl.uniform1f(at('size'), large);
  // in strips: one long draw would be cut short by the browser's watchdog
  gl.enable(gl.SCISSOR_TEST);
  gl.viewport(0, 0, large, large);
  const strips = 16;
  for (let i = 0; i < strips; i++) {
    gl.scissor(0, i * large / strips, large, large / strips);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    gl.finish();
  }
  const small = await createImageBitmap(c, { resizeWidth: size, resizeHeight: size, resizeQuality: 'high' });
  const flat = document.createElement('canvas');
  flat.width = flat.height = size;
  flat.getContext('2d').drawImage(small, 0, 0);
  return flat.toDataURL('image/webp', 0.92);
}

const browser = await chromium.launch({
  args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage();
await page.setContent('<html></html>');
for (const name of names.length ? names : Object.keys(postures)) {
  const url = await page.evaluate(draw, { frag, scene: postures[name], size: Number(size) });
  writeFileSync(`${out}/${name}.webp`, Buffer.from(url.split(',')[1], 'base64'));
  console.log(`${out}/${name}.webp`);
}
await browser.close();
