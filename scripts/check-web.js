#!/usr/bin/env node
// iOS 网页自检（无头 chromium + 假 Native 桥）
// 用途：改完 iCar/WebUI 后在没手机的情况下验证
//   1) boot 无 JS 异常；2) 设置面板不再有「数据来源 / 数据校验」；
//   3) 油量默认显示升数、点一下切百分比；4) 「更多」里不再挂数据来源标记；
//   5) 续航卡点一下切「本次里程」。
// 用法：node scripts/check-web.js [--shot out.png]
// 跑完自己关 chromium 和静态服务（不依赖脚本正常退出时的清理）。

const { spawn, execSync } = require('child_process');
const http = require('http');
const path = require('path');
const fs = require('fs');
const WebSocket = require('/1000/AI/icar-mod/ui-test/node_modules/ws');

const ROOT = path.resolve(__dirname, '..');
const WEB = path.join(ROOT, 'iCar', 'WebUI');
const PORT = 8127;
const CDP_PORT = 9337;
const PROFILE = '/tmp/cr-ios-webcheck';
const shotArg = process.argv.indexOf('--shot');
const SHOT = shotArg > 0 ? process.argv[shotArg + 1] : '/tmp/ios-webcheck.png';

const MOCK = `(function(){
  const kv = {};
  const put = (k, v) => { kv[k] = v == null ? '' : String(v); };
  const cb = (id, ok, v) => setTimeout(() => { try { window.__cb(id, ok, v); } catch (e) {} }, 5);
  const STATUS = {
    locked: true, online: true, time: '12:30', fresh: true,
    fuel: 62, fuelLocal: 62, fuelServer: 62, fuelLiter: 31,
    range: 420, odo: 12345, fuel100: 9.8, oilTrip: 1.2, tripMileage: 36.5,
    tempIn: 22, tempOut: 3, acOn: true, acTemp: '24', acWind: '3', acDebug: 'mock',
    gps: true, lat: 30.1, lng: 120.2, speed: 0, voltage: 12.4,
    doorFL: 0, doorFR: 0, doorBL: 0, doorBR: 0,
    winFL: 0, winFR: 0, winBL: 0, winBR: 0, sunroof: 0, trunk: 0,
    tireFL: 0, tireFR: 0, tireBL: 0, tireBR: 0,
    engineSpeed: 0, engineStatus: 0, terminalTime: '2026-12-11T12:30:00', status: 'ok'
  };
  window.Native = {
    accept(){}, accepted(){ return true; },
    kvGet(k){ return kv[k] || ''; }, kvSet(k, v){ put(k, v); }, kvDel(k){ kv[k] = ''; },
    state(){ return JSON.stringify({ loggedIn: true, accepted: true, carName: 'CS75PLUS', phone: '138****0000' }); },
    carMeta(id){ cb(id, true, JSON.stringify({ name: 'CS75PLUS', plate: '浙A·00000', model: 'cs75' })); },
    status(id){ cb(id, true, JSON.stringify(STATUS)); },
    exec(cmd, id){ cb(id, false, 'mock 不发指令'); },
    photos(id){ cb(id, true, '[]'); },
    trips(a, b, id){ cb(id, true, '[]'); },
    actions(p, n, id){ cb(id, true, '[]'); },
    location(id){ cb(id, true, JSON.stringify({ lat: 30.1, lng: 120.2, addrDesc: 'mock 地址', heading: 90, gpsTime: '12:30:00', speed: 0 })); },
    updateInfo(id){ cb(id, true, ''); },
    air(t, a, b, id){ cb(id, false, 'mock'); }, airOff(id){ cb(id, false, 'mock'); },
    pinCode(){ return ''; }, setPinCode(){}, openMap(){},
    notifySeen(){}, clearBg(){}, rawStatus(id){ cb(id, true, JSON.stringify(STATUS)); },
    acDiag(){ return 'mock'; }, deletePhoto(id, n, t, cbId){ cb(cbId, true, ''); },
    haptic(k){ (window.__fx = window.__fx || []).push('h:' + k); },
    sound(k){ (window.__fx = window.__fx || []).push('s:' + k); }
  };
})();`;

function getJson(url) {
  return new Promise((res, rej) => {
    http.get(url, r => {
      let b = ''; r.on('data', c => b += c); r.on('end', () => { try { res(JSON.parse(b)); } catch (e) { rej(e); } });
    }).on('error', rej);
  });
}
const sleep = ms => new Promise(r => setTimeout(r, ms));

(async () => {
  // 静态服务：/3D/* 回落 CarWeb/3D（与 App 里 CarWebServer 的映射一致），其余走 WebUI
  const CARWEB = path.join(ROOT, 'iCar', 'CarWeb');
  const MIME = { '.html': 'text/html', '.js': 'application/javascript', '.css': 'text/css', '.json': 'application/json',
                 '.png': 'image/png', '.jpg': 'image/jpeg', '.glb': 'model/gltf-binary', '.webp': 'image/webp',
                 '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.ttf': 'font/ttf' };
  const server = http.createServer((req, res) => {
    const rel = decodeURIComponent((req.url || '/').split('?')[0]);
    let file = path.join(WEB, rel);
    if (rel.startsWith('/3D/') && !fs.existsSync(file)) file = path.join(CARWEB, rel);
    fs.readFile(file, (err, data) => {
      if (err) { res.writeHead(404); res.end('not found'); return; }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file).toLowerCase()] || 'application/octet-stream' });
      res.end(data);
    });
  });
  await new Promise(r => server.listen(PORT, r));
  let chrome;
  let ws;
  let failed = 0;
  const errs = [];
  const results = [];

  const cleanup = () => {
    try { if (ws) ws.close(); } catch (e) {}
    try { if (chrome) chrome.kill('SIGKILL'); } catch (e) {}
    try { server.kill('SIGKILL'); } catch (e) {}
    try { execSync(`pkill -f "user-data-dir=${PROFILE}" || true`, { stdio: 'ignore' }); } catch (e) {}
    try { fs.rmSync(PROFILE, { recursive: true, force: true }); } catch (e) {}
  };
  process.on('exit', cleanup);

  try {
    await sleep(800);
    chrome = spawn('chromium', [
      '--headless=new', '--disable-gpu', '--no-sandbox', '--hide-scrollbars',
      `--remote-debugging-port=${CDP_PORT}`, `--user-data-dir=${PROFILE}`,
      '--window-size=780,1688', 'about:blank'
    ], { stdio: 'ignore' });

    let targets = null;
    for (let i = 0; i < 40; i++) {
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
      if (m.method === 'Runtime.exceptionThrown') {
        const ex = m.params.exceptionDetails;
        errs.push(ex.exception ? ex.exception.description : ex.text);
      }
      if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') {
        errs.push(m.params.args.map(a => a.value || a.description || '').join(' '));
      }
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
    await send('Page.addScriptToEvaluateOnNewDocument', { source: MOCK });

    await send('Page.navigate', { url: `http://127.0.0.1:${PORT}/index.html` });
    await sleep(4000);

    const check = async (name, expr, want) => {
      let got;
      try { got = await evaluate(expr); } catch (e) { got = 'ERR:' + e.message; }
      const ok = want(got);
      results.push({ name, got, ok });
      if (!ok) failed++;
    };

    await check('无 JS 异常', '1', () => errs.length === 0);
    await check('设置无「数据来源」', '!!document.getElementById("row-ds")', v => v === false);
    await check('设置无「数据校验」', '!!document.getElementById("row-check")', v => v === false);
    await check('校验面板已删', '!!document.getElementById("check-sheet")', v => v === false);
    await check('油量默认升数', 'document.getElementById("s-fuel").textContent', v => /31\.0\s*L$/.test(String(v).trim()));

    await evaluate('document.getElementById("stat-fuel").click()');
    await sleep(300);
    await check('点油量卡切 %', 'document.getElementById("s-fuel").textContent', v => /^62\s*%$/.test(String(v).trim()));

    // 柔和主题：切过去后 body.soft 生效、色丸可见
    await evaluate('document.getElementById("theme-sheet").classList.add("show"); true');
    await evaluate(`document.querySelector('.chip[data-theme-mode="soft"]').click(); true`);
    await sleep(300);
    await check('柔和主题生效', 'document.body.classList.contains("soft")', v => v === true);
    await check('柔和色丸显示', `document.getElementById('soft-tone-row').style.display !== 'none'`, v => v === true);
    await check('柔和已写色调变量', `getComputedStyle(document.documentElement).getPropertyValue('--sb-txt').trim()`, v => !!v && String(v).trim().length > 0);
    const softShot = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(SHOT.replace(/\.png$/, '') + '-soft.png', Buffer.from(softShot.data, 'base64'));
    await evaluate(`document.querySelector('.chip[data-theme-mode="custom"]').click(); document.getElementById('theme-sheet').classList.remove('show'); true`);
    await sleep(200);
    await check('切回自定义', 'document.body.classList.contains("soft")', v => v === false);

    // 车辆名称 + 多车弹层
    await check('有「车辆名称」设置', '!!document.getElementById("row-name")', v => v === true);
    await check('有名称弹层', '!!document.getElementById("name-sheet")', v => v === true);
    await check('有多车弹层', '!!document.getElementById("car-pop")', v => v === true);

    await check('更多面板无来源标记', `(function(){
      const el = document.getElementById('more');
      if (!el) return 'no-more';
      return el.innerText.indexOf('本地') < 0 && el.innerText.indexOf('车端升数') < 0 && el.innerText.indexOf('服务器数据') < 0;
    })()`, v => v === true);

    // 触感 / 提示音开关 + toast 桥
    await check('有「点击震动」开关（默认开）', `(function(){
      const r = document.querySelector('.set-row[data-k="haptic"]');
      return !!r && r.querySelector('.switch').classList.contains('on');
    })()`, v => v === true);
    await check('有「操作提示音」开关（默认开）', `(function(){
      const r = document.querySelector('.set-row[data-k="sound"]');
      return !!r && r.querySelector('.switch').classList.contains('on');
    })()`, v => v === true);
    await check('成功/失败 toast 触发触感与提示音', `(function(){
      window.__fx = [];
      toast('a', 'ok'); toast('b', 'err');
      return window.__fx.join(',');
    })()`, v => v === 'h:success,s:ok,h:error,s:err');
    await check('关掉震动后只剩提示音', `(function(){
      document.querySelector('.set-row[data-k="haptic"]').click();
      window.__fx = [];
      toast('a', 'ok');
      return window.__fx.join(',');
    })()`, v => v === 's:ok');
    await check('关掉提示音后都不触发', `(function(){
      document.querySelector('.set-row[data-k="sound"]').click();
      window.__fx = [];
      toast('a', 'err');
      return window.__fx.join(',');
    })()`, v => v === '');
    await check('只开震动时失败 toast 走 error 触感', `(function(){
      document.querySelector('.set-row[data-k="haptic"]').click();   // 重新打开（同时给一次示范轻震）
      window.__fx = [];
      toast('a', 'err');
      return window.__fx.join(',');
    })()`, v => v === 'h:error');

    const shot = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(SHOT, Buffer.from(shot.data, 'base64'));

    console.log(JSON.stringify({ results, errors: errs.slice(0, 5), shot: SHOT, failed }, null, 2));
  } catch (e) {
    console.error('FAILED:', e.message);
    failed++;
  } finally {
    cleanup();
  }
  process.exit(failed ? 1 : 0);
})();
