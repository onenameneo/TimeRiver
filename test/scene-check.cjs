// Dependency-free checks of the embedded animation contract and sea geometry.
// Run: node test/scene-check.cjs
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const noop = () => {};
const gradient = { addColorStop: noop };
const context = new Proxy({}, { get: (_, key) => key.startsWith('create') ? () => gradient : noop, set: () => true });
let uploaded;
const gl = new Proxy({
  getShaderParameter: () => true, getProgramParameter: () => true,
  createShader: () => ({}), createProgram: () => ({}), createBuffer: () => ({}),
  bufferData: (_, data) => { uploaded = data; }, getAttribLocation: () => 0,
}, { get: (target, key) => target[key] ?? noop });
const elements = {};
function element(id) {
  return elements[id] ??= {
    value: 0, style: { setProperty: noop }, classList: { toggle: noop },
    setAttribute: noop, removeAttribute: noop, addEventListener: noop,
    parentElement: { getBoundingClientRect: () => ({ width: 390, height: 310 }) },
    getContext: () => context,
  };
}
const sandbox = {
  console, Math, Number, String, Float32Array, devicePixelRatio: 1,
  document: {
    documentElement: { classList: { contains: () => true } }, hidden: false,
    createElement: () => ({ getContext: () => gl }), getElementById: element,
    querySelectorAll: () => [],
  },
  matchMedia: () => ({ matches: false }), requestAnimationFrame: noop,
  ResizeObserver: class { observe() {} }, window: {},
};
vm.createContext(sandbox);
vm.runInContext(fs.readFileSync(`${__dirname}/index.html`, 'utf8').match(/<script>([\s\S]*?)<\/script>/)[1], sandbox);
const run = source => vm.runInContext(source, sandbox);
assert.equal(run('playing'), false);
run('last=1000;frame(1050)');
assert(run('clock') > 0, 'Embedded ambient clock must run without autoplay');
assert.equal(run('progress'), 0, 'Ambient motion must not manufacture recorded time');
const geometry = run('cachedFaces');
run('frame(1085)');
assert.equal(run('cachedFaces'), geometry, 'Ambient frames reuse terrain and vegetation');
sandbox.window.setRiverProgress(3);
run('frame(1130)');
assert(run('progress') > 0 && run('progress') < 3, 'New water animates smoothly');
sandbox.window.setRiverPresentation(1, true, false);
run('frame(1180)');
assert(run('camera') > 0, 'Native scrolling rotates the actual model');
assert([...uploaded].every(Number.isFinite), 'Rotated clip coordinates must stay finite');
sandbox.window.setRiverPresentation(1, false, false);
const paused = run('clock');
run('frame(1230)');
assert.equal(run('clock'), paused, 'Hidden scene pauses');
sandbox.window.setRiverPresentation(0, true, true);
sandbox.window.setRiverProgress(5);
run('frame(1280)');
assert.equal(run('clock'), 0, 'Reduced motion disables ambient movement');
assert.equal(run('progress'), 5, 'Reduced motion applies water without a transition');
assert(run('triangles.flatMap(t=>waterClip(t,5)).every(v=>Math.abs(v.y-1.578)<1e-10)'), 'Sea stays flat');
assert(run('[0,1,2,3,4,4.5,5].every(p=>buildFaces(p).every(f=>f.points.every(v=>Number.isFinite(v.x+v.y+v.z))))'));
const counts = run('[0,1,2,3,4,5].map(p=>triangles.filter(t=>waterClip(t,p).length>=3).length)');
assert(counts.every((n,i) => !i || n > counts[i-1]), 'Water coverage grows across all six stages');
console.log('PASS: ambient animation, independent water growth, scroll rotation, pause, reduced motion, sea geometry, six stages');
