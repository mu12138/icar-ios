#!/usr/bin/env node
// 用 App 里的 3D 车模（WebUI 的 viewer3d.js + GLB + 车漆）离线渲染小组件车模图，
// 让小组件和 App 内 3D 车模的车型/视角/车漆保持一致。
//
// 用法：node scripts/gen-widget-cars.js [--model c211] [--out DIR]
//   默认输出到 CarWidget/Assets.xcassets/<model>_<paint>.imageset（及 <model> 白漆兜底，appex 资源目录，13 车型 × 6 车漆）
//   --model  只渲染一个车型（调试用）
//   --out    输出到别的目录（调试用，不动仓库）
//
// 跑完自己关 chromium 和静态服务。

const { spawn, execSync } = require('child_process');
const http = require('http');
const path = require('path');
const fs = require('fs');
const os = require('os');

let WebSocket;
try { WebSocket = require('ws'); } catch (e) {
  WebSocket = require('/1000/AI/icar-mod/ui-test/node_modules/ws');
}

const ROOT = path.resolve(__dirname, '..');
const WEB = path.join(ROOT, 'iCar', 'WebUI');
const CARWEB = path.join(ROOT, 'iCar', 'CarWeb');
const argv = process.argv.slice(2);
const argOf = (name) => { const i = argv.indexOf(name); return i >= 0 ? argv[i + 1] : null; };
const ONLY_MODEL = argOf('--model');
const OUT = argOf('--out') || path.join(ROOT, 'CarWidget', 'Assets.xcassets');
const RAW = fs.mkdtempSync(path.join(os.tmpdir(), 'ios-widget-cars-'));
const PORT = 8139;
const CDP_PORT = 9339;
const PROFILE = '/tmp/cr-ios-widget-cars';
// 小组件里车模区 165x112 pt，@3x 输出 495x336
const W = 495, H = 336;

// 车型和车漆以 App 网页为准（app.js 的 CAR_MODELS / PAINTS）
const appjs = fs.readFileSync(path.join(WEB, 'js', 'app.js'), 'utf8');
const MODELS = [...appjs.matchAll(/\{ key: '([a-z0-9_]+)',\s*file: '([^']+\.glb)'/g)]
  .map(m => ({ key: m[1], file: m[2] }));
const PAINTS = [...appjs.matchAll(/\{ k: '([a-z]+)',\s*name: '[^']+',\s*hex: '([^']+)'/g)]
  .map(m => ({ k: m[1], hex: m[2] }));
if (!MODELS.length || !PAINTS.length) {
  console.error('没从 app.js 解析到 CAR_MODELS / PAINTS');
  process.exit(1);
}

const renderPage = (file) => `<!doctype html>
<html><head><meta charset="utf-8">
<style>
  html, body { margin: 0; padding: 0; background: transparent; overflow: hidden; }
  #wrap { width: ${W}px; height: ${H}px; position: relative; }
  #car { width: ${W}px; height: ${H}px; display: block; }
</style></head>
<body><div id="wrap"><canvas id="car"></canvas></div>
<script>
  window.CAR_MODEL_FILE = '3D/${file}';
  window.CAR_PAINT = '${PAINTS[0].hex}';
</script>
<script src="js/three/three.min.js"></script>
<script src="js/three/meshopt_decoder.js"></script>
<script src="js/three/GLTFLoader.js"></script>
<script src="js/three/OrbitControls.js"></script>
<script src="js/three/RGBELoader.js"></script>
<script src="js/viewer3d.js"></script>
<script>
  window.vehicle3D = new Vehicle3DViewer(document.getElementById('car'));
</script>
</body></html>`;

const MIME = {
  '.html': 'text/html', '.js': 'application/javascript', '.css': 'text/css', '.json': 'application/json',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.glb': 'model/gltf-binary', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.hdr': 'application/octet-stream', '.woff2': 'font/woff2', '.ttf': 'font/ttf'
};

function getJson(url) {
  return new Promise((res, rej) => {
    http.get(url, r => {
      let b = '';
      r.on('data', c => b += c);
      r.on('end', () => { try { res(JSON.parse(b)); } catch (e) { rej(e); } });
    }).on('error', rej);
  });
}
const sleep = ms => new Promise(r => setTimeout(r, ms));


// 统一裁剪掉透明留白（所有车型用同一个裁切框，保持相对大小），每个车型只存一张 <model>.png
function cropAndWrite() {
  const py = String.raw`
from PIL import Image
import glob, json, os, sys
src, out = sys.argv[1], sys.argv[2]
files = sorted(glob.glob(os.path.join(src, '*.png')))
if not files: raise SystemExit('no raw renders')
box = [10**9, 10**9, 0, 0]
for f in files:
    b = Image.open(f).split()[-1].getbbox()
    if not b: raise SystemExit('empty: ' + f)
    box = [min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3])]
pad = 8
box = (max(0, box[0]-pad), max(0, box[1]-pad), box[2]+pad, box[3]+pad)
os.makedirs(out, exist_ok=True)
root_json = os.path.join(out, 'Contents.json')
if not os.path.exists(root_json):
    with open(root_json, 'w') as fh:
        json.dump({'info': {'author': 'xcode', 'version': 1}}, fh)
def put(name, im):
    iset = os.path.join(out, name + '.imageset')
    os.makedirs(iset, exist_ok=True)
    im.save(os.path.join(iset, name + '.png'), 'PNG')
    with open(os.path.join(iset, 'Contents.json'), 'w') as fh:
        json.dump({'images': [{'idiom': 'universal', 'filename': name + '.png', 'scale': '1x'}],
                   'info': {'author': 'xcode', 'version': 1}}, fh)
for f in files:
    name = os.path.basename(f)[:-4]
    im = Image.open(f).crop(box)
    put(name, im)
    if name.endswith('_white'):
        put(name[:-6], im)   # 旧命名兜底：<model>.png = 白漆
print('cropped: %d files, box=%s' % (len(files), box))
`;
  const r = require('child_process').spawnSync('python3', ['-c', py, RAW, OUT], { stdio: 'inherit' });
  if (r.status !== 0) throw new Error('裁剪失败');
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });

  const server = http.createServer((req, res) => {
    const u = new URL(req.url, `http://127.0.0.1:${PORT}`);
    const rel = decodeURIComponent(u.pathname);
    if (rel === '/render.html') {
      const modelKey = u.searchParams.get('model');
      const m = MODELS.find(x => x.key === modelKey) || MODELS[0];
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(renderPage(m.file));
      return;
    }
    let file = path.join(WEB, rel);
    if (!fs.existsSync(file) && rel.startsWith('/3D/')) file = path.join(CARWEB, rel);
    fs.readFile(file, (err, data) => {
      if (err) { res.writeHead(404); res.end('not found'); return; }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file).toLowerCase()] || 'application/octet-stream' });
      res.end(data);
    });
  });
  await new Promise(r => server.listen(PORT, r));

  let chrome, ws, failed = 0;
  const cleanup = () => {
    try { if (ws) ws.close(); } catch (e) {}
    try { if (chrome) chrome.kill('SIGKILL'); } catch (e) {}
    try { server.close(); } catch (e) {}
    try { execSync(`pkill -f "user-data-dir=${PROFILE}" || true`, { stdio: 'ignore' }); } catch (e) {}
    try { fs.rmSync(PROFILE, { recursive: true, force: true }); } catch (e) {}
    try { fs.rmSync(RAW, { recursive: true, force: true }); } catch (e) {}
  };
  process.on('exit', cleanup);

  try {
    chrome = spawn('chromium', [
      '--headless=new', '--disable-gpu', '--no-sandbox', '--hide-scrollbars',
      '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader',
      `--remote-debugging-port=${CDP_PORT}`, `--user-data-dir=${PROFILE}`,
      '--window-size=760,560', 'about:blank'
    ], { stdio: 'ignore' });

    let targets = null;
    for (let i = 0; i < 60; i++) {
      try { targets = await getJson(`http://127.0.0.1:${CDP_PORT}/json/list`); break; } catch (e) { await sleep(250); }
    }
    if (!targets) throw new Error('CDP 没起来');
    const page = targets.find(t => t.type === 'page');
    if (!page) throw new Error('没有 page target');

    ws = new WebSocket(page.webSocketDebuggerUrl, { perMessageDeflate: false });
    let seq = 0;
    const waiting = {};
    ws.on('message', raw => {
      const m = JSON.parse(raw);
      if (m.id && waiting[m.id]) { waiting[m.id](m); delete waiting[m.id]; }
    });
    const send = (method, params = {}) => new Promise((res, rej) => {
      const id = ++seq;
      waiting[id] = m => m.error ? rej(new Error(m.error.message)) : res(m.result);
      ws.send(JSON.stringify({ id, method, params }));
    });
    const evaluate = async expr => {
      const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
      if (r.exceptionDetails) throw new Error(r.exceptionDetails.text + ' ' + (r.exceptionDetails.exception || {}).description);
      return r.result && r.result.value;
    };

    await new Promise(r => ws.on('open', r));
    await send('Page.enable');
    await send('Runtime.enable');

    const list = ONLY_MODEL ? MODELS.filter(m => m.key === ONLY_MODEL) : MODELS;
    if (!list.length) throw new Error('没有这个车型: ' + ONLY_MODEL);

    for (const m of list) {
      await send('Page.navigate', { url: `http://127.0.0.1:${PORT}/render.html?model=${m.key}` });
      let ready = false;
      for (let i = 0; i < 200; i++) {
        try { ready = await evaluate('!!(window.vehicle3D && window.vehicle3D.model)'); } catch (e) {}
        if (ready) break;
        await sleep(300);
      }
      if (!ready) throw new Error(`${m.key} 模型加载超时`);
      await sleep(900);   // 等环境和贴图首帧稳定

      for (const p of PAINTS) {
        // 必须在同一次 evaluate 里 render 完立刻取图：WebGL 画布默认不保留上一帧
        const dataUrl = await evaluate(`(function(){
          const v = window.vehicle3D;
          v.applyPaint('${p.hex}');
          v.renderer.render(v.scene, v.camera);
          return v.canvas.toDataURL('image/png');
        })()`);
        const b64 = String(dataUrl).split(',')[1];
        if (!b64) throw new Error(`${m.key}_${p.k} 渲染结果为空`);
        fs.writeFileSync(path.join(RAW, `${m.key}_${p.k}.png`), Buffer.from(b64, 'base64'));
        console.log(`${m.key}_${p.k}`);
      }
    }
    cropAndWrite();
  } catch (e) {
    console.error('FAILED:', e.message);
    failed = 1;
  } finally {
    cleanup();
  }
  process.exit(failed ? 1 : 0);
})();
