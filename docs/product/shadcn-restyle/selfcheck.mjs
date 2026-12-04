// 展示稿自检：无头 Chrome（CDP）截图 + 溢出 / 蓝色残留检查。
// 用法：node selfcheck.mjs
// 产物：walkthrough/design-system/*.png 与控制台 JSON 结果。
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, mkdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PAGE = "file:///Users/jiesmart/CodeProjects/today_echo/docs/product/shadcn-restyle/prototype/design-system.html";
const OUT = "/Users/jiesmart/CodeProjects/today_echo/docs/product/shadcn-restyle/walkthrough/design-system";
mkdirSync(OUT, { recursive: true });

const profile = mkdtempSync(join(tmpdir(), "ds-chrome-"));
const proc = spawn(CHROME, [
  "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
  "--no-default-browser-check", "--allow-file-access-from-files",
  `--user-data-dir=${profile}`, "--remote-debugging-port=0", "about:blank",
], { stdio: ["ignore", "ignore", "pipe"] });

const wsUrl = await new Promise((resolve, reject) => {
  let buf = "";
  const timer = setTimeout(() => reject(new Error("Chrome 启动超时")), 30000);
  proc.stderr.on("data", (d) => {
    buf += d;
    const m = buf.match(/DevTools listening on (ws:\/\/\S+)/);
    if (m) { clearTimeout(timer); resolve(m[1]); }
  });
  proc.on("exit", () => reject(new Error("Chrome 意外退出")));
});

const ws = new WebSocket(wsUrl);
await new Promise((r) => ws.addEventListener("open", r, { once: true }));
let seq = 0;
const pending = new Map();
const waiters = [];
ws.addEventListener("message", (ev) => {
  const msg = JSON.parse(ev.data);
  if (msg.id && pending.has(msg.id)) {
    const { resolve, reject } = pending.get(msg.id);
    pending.delete(msg.id);
    msg.error ? reject(new Error(msg.error.message)) : resolve(msg.result);
  } else if (msg.method) {
    for (const w of [...waiters]) {
      if (w.method === msg.method && w.sid === msg.sessionId) {
        waiters.splice(waiters.indexOf(w), 1);
        w.resolve(msg.params);
      }
    }
  }
});
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  const id = ++seq;
  pending.set(id, { resolve, reject });
  ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
});
const waitFor = (method, sid, ms = 20000) => new Promise((resolve) => {
  const t = setTimeout(() => resolve(null), ms);
  waiters.push({ method, sid, resolve: (p) => { clearTimeout(t); resolve(p); } });
});

const results = [];
let failures = 0;

try {
  const { targetId } = await send("Target.createTarget", { url: "about:blank" });
  const { sessionId: sid } = await send("Target.attachToTarget", { targetId, flatten: true });
  await send("Page.enable", {}, sid);
  await send("Runtime.enable", {}, sid);

  async function shot(name, width, height, theme, full) {
    await send("Emulation.setDeviceMetricsOverride", {
      width, height, deviceScaleFactor: 1, mobile: width < 600,
    }, sid);
    const loaded = waitFor("Page.loadEventFired", sid);
    await send("Page.navigate", { url: PAGE }, sid);
    await loaded;
    await new Promise((r) => setTimeout(r, 500));
    // 通过页面的主题开关切到目标主题，顺带验证切换按钮本身可用。
    await send("Runtime.evaluate", {
      expression: `document.querySelector('[data-set-theme="${theme}"]').click()`,
    }, sid);
    await new Promise((r) => setTimeout(r, 300));
    const { result } = await send("Runtime.evaluate", {
      expression: "window.__selfCheck ? window.__selfCheck() : null",
      returnByValue: true,
    }, sid);
    if (!full) {
      const s = await send("Page.captureScreenshot", { format: "png", captureBeyondViewport: false }, sid);
      writeFileSync(join(OUT, `${name}.png`), Buffer.from(s.data, "base64"));
    } else {
      const m = await send("Page.getLayoutMetrics", {}, sid);
      const size = m.cssContentSize;
      const s = await send("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: true,
        clip: { x: 0, y: 0, width: size.width, height: Math.min(size.height, 16000), scale: 0.5 },
      }, sid);
      writeFileSync(join(OUT, `${name}.png`), Buffer.from(s.data, "base64"));
    }
    results.push({ name, width, height, theme, ...(result.value || { ok: false }) });
  }

  await shot("light-1440", 1440, 1000, "light", true);
  await shot("dark-1440", 1440, 1000, "dark", true);
  await shot("light-900", 900, 900, "light", false);
  await shot("light-390", 390, 844, "light", true);
  await shot("dark-390", 390, 844, "dark", false);
} catch (e) {
  failures++;
  console.error("自检失败：", e.message);
} finally {
  try { ws.close(); } catch {}
  const exited = new Promise((r) => proc.once("exit", r));
  proc.kill("SIGKILL");
  await Promise.race([exited, new Promise((r) => setTimeout(r, 3000))]);
  try { rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {}
}

console.log(JSON.stringify(results, null, 2));
process.exit(failures ? 1 : 0);
