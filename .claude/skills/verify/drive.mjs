#!/usr/bin/env node
// Drive one DuckSuite verification step. See SKILL.md for the command interface.

import {
  closeSync, constants, fstatSync, ftruncateSync, lstatSync, openSync, readFileSync,
  realpathSync, writeFileSync,
} from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../..");
const base = path.join(repo, "build", "verify");
const usage = "usage: drive.mjs goto|route|wait|click|type|key|text|count|shot|api|size|upload …";
const timeout = 5000;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const q = JSON.stringify;
const projectId = "prj_[a-f0-9]{12}";
const editId = "ed_[a-f0-9]{12}";
const routePattern = new RegExp(`^(?:welcome|project/${projectId}/(?:check|edit|clean|preview|render))$`);
const projectApi = new RegExp(`^/api/projects/${projectId}/(check|edits(?:/${editId}(?:/grade/cube)?)?)$`);
const looks = new Set([
  "Warm film", "Golden hour", "Film print", "Teal and orange", "Pastel",
  "Bleach bypass", "Mono", "Cool night",
]);

class DriveError extends Error {}

function requireValue(condition, message) {
  if (!condition) throw new DriveError(message);
}

function directory(dir) {
  requireValue(realpathSync(dir) === dir && lstatSync(dir).isDirectory(), "Unsafe scratch directory.");
}

function withFile(file, flags, use) {
  const fd = openSync(file, flags | constants.O_NOFOLLOW | constants.O_NONBLOCK, 0o600);
  try {
    const info = fstatSync(fd);
    requireValue(info.isFile() && info.nlink === 1, "Unsafe verification file.");
    return use(fd, info);
  } finally {
    closeSync(fd);
  }
}

function readJson(file, max, privateFile = false) {
  return withFile(file, constants.O_RDONLY, (fd, info) => {
    requireValue(info.size <= max, "Verification state is too large.");
    requireValue(!privateFile || (info.mode & 0o077) === 0, "Verification state must be private.");
    return JSON.parse(readFileSync(fd, "utf8"));
  });
}

function port(value) {
  const valid = typeof value === "number" || (typeof value === "string" && /^[1-9]\d{0,4}$/.test(value));
  const number = Number(value);
  requireValue(valid && Number.isInteger(number) && number > 0 && number <= 65535, "Invalid verification port.");
  return number;
}

function loadState() {
  try {
    directory(base);
    const state = readJson(path.join(base, "current.json"), 16_384, true);
    const { RUN_ID, RUN_DIR, EVIDENCE, PORT, CDP_PORT, TOKEN } = state;
    requireValue(typeof RUN_ID === "string" && /^[a-zA-Z0-9][a-zA-Z0-9_-]{0,127}$/.test(RUN_ID), "Invalid run id.");
    requireValue(RUN_DIR === path.join(base, "runs", RUN_ID) &&
      EVIDENCE === path.join(base, "evidence", RUN_ID), "Paths do not belong to this run.");
    const root = path.join(RUN_DIR, "root");
    for (const dir of [RUN_DIR, root, EVIDENCE]) directory(dir);
    requireValue(typeof TOKEN === "string" && /^[A-Za-z0-9_-]{1,256}$/.test(TOKEN), "Invalid verification credential.");
    const corePort = port(PORT);
    const cdpPort = port(CDP_PORT);
    requireValue(corePort !== cdpPort, "Core and DevTools ports must differ.");
    return {
      root, run: RUN_DIR, evidence: EVIDENCE, token: TOKEN,
      origin: `http://127.0.0.1:${corePort}`,
      devtools: `http://127.0.0.1:${cdpPort}`,
      socket: `ws://127.0.0.1:${cdpPort}`,
    };
  } catch {
    throw new DriveError("Missing or unsafe current.json. Use the verification lifecycle to launch and check a scratch instance.");
  }
}

async function fetchJson(url, error, headers) {
  try {
    const response = await fetch(url, { headers, redirect: "error", signal: AbortSignal.timeout(timeout) });
    if (!response.ok) throw new DriveError(`${error} (HTTP ${response.status}).`);
    return await response.json();
  } catch (failure) {
    if (failure instanceof DriveError) throw failure;
    throw new DriveError(`${error}.`);
  }
}

async function coreJson(state, route, error) {
  return fetchJson(state.origin + route, error, { Authorization: `Bearer ${state.token}` });
}

async function proveCore(state) {
  const health = await coreJson(state, "/api/health", "Scratch health check failed");
  requireValue(health?.ok === true && health.app === "DuckSuite" && health.data_root === state.root,
    "Health did not identify this run's scratch root.");
}

function isAppUrl(url, state) {
  try {
    const parsed = new URL(url);
    return parsed.origin === state.origin && parsed.pathname === "/" && !parsed.username && !parsed.password;
  } catch {
    return false;
  }
}

async function pageSocket(state, confirm) {
  const targets = await fetchJson(state.devtools + "/json/list", "DevTools target lookup failed");
  requireValue(Array.isArray(targets), "Invalid DevTools target list.");
  const pages = targets.filter((page) => page.type === "page" && isAppUrl(page.url, state));
  requireValue(pages.length === 1, "Expected exactly one page at this run's scratch origin.");
  const { id, webSocketDebuggerUrl } = pages[0];
  requireValue(typeof id === "string" && /^[A-Za-z0-9_-]+$/.test(id) &&
    webSocketDebuggerUrl === `${state.socket}/devtools/page/${id}`, "Unexpected DevTools socket address.");

  const ws = new WebSocket(webSocketDebuggerUrl);
  const pending = new Map();
  let next = 1;
  let dialogResult;
  function send(method, params = {}) {
    return new Promise((resolve, reject) => {
      const request = next++;
      const timer = setTimeout(() => {
        pending.delete(request);
        reject(new DriveError("DevTools command timed out."));
      }, timeout);
      pending.set(request, (message) => {
        clearTimeout(timer);
        if (!message || message.error) reject(new DriveError("DevTools command failed."));
        else resolve(message.result);
      });
      try {
        ws.send(q({ id: request, method, params }));
      } catch {
        pending.get(request)?.();
        pending.delete(request);
      }
    });
  }

  ws.addEventListener("message", ({ data }) => {
    try {
      const message = JSON.parse(data);
      if (message.method === "Page.javascriptDialogOpening") {
        const matched = message.params.type === "confirm" && Boolean(confirm) && !dialogResult &&
          isAppUrl(message.params.url, state);
        dialogResult = send("Page.handleJavaScriptDialog", { accept: matched && confirm === "accept" })
          .then(() => Boolean(matched), () => false);
      }
      const settle = pending.get(message.id);
      if (settle) {
        pending.delete(message.id);
        settle(message);
      }
    } catch {
      ws.close();
    }
  });
  ws.addEventListener("close", () => {
    for (const settle of pending.values()) settle();
    pending.clear();
  });

  try {
    await new Promise((resolve, reject) => {
      const failed = () => reject(new DriveError("DevTools connection failed."));
      const timer = setTimeout(failed, timeout);
      ws.addEventListener("open", resolve, { once: true });
      ws.addEventListener("error", () => { clearTimeout(timer); failed(); }, { once: true });
      ws.addEventListener("close", failed, { once: true });
      ws.addEventListener("open", () => clearTimeout(timer), { once: true });
      ws.addEventListener("close", () => clearTimeout(timer), { once: true });
    });
    await send("Page.enable");
    return { send, close: () => ws.close(), dialog: () => dialogResult };
  } catch (error) {
    ws.close();
    throw error;
  }
}

async function checkPage(cdp, state) {
  const { frameTree } = await cdp.send("Page.getFrameTree");
  requireValue(isAppUrl(frameTree?.frame?.url, state), "The page left the scratch origin.");
}

async function evaluate(cdp, state, code) {
  const expression = `(() => {
    if (location.origin !== ${q(state.origin)} || location.pathname !== "/") return {wrongPage: true};
    return {value: (() => { ${code} })()};
  })()`;
  const result = await cdp.send("Runtime.evaluate", { expression, returnByValue: true, userGesture: true });
  requireValue(!result.exceptionDetails && result.result?.value, "Page operation failed.");
  requireValue(!result.result.value.wrongPage, "The page left the scratch origin.");
  return result.result.value.value;
}

const visible = `const el = document.querySelector(SELECTOR);
  const box = el?.getBoundingClientRect();
  const shown = Boolean(box?.width && box.height && getComputedStyle(el).visibility === "visible");`;

async function waitFor(cdp, state, css, ms = 5000) {
  const until = Date.now() + ms;
  do {
    if (await evaluate(cdp, state, visible.replace("SELECTOR", () => q(css)) + "return shown;")) return;
    await sleep(100);
  } while (Date.now() < until);
  throw new DriveError("Timed out waiting for a visible element.");
}

async function click(cdp, state, css, fraction, confirm) {
  await waitFor(cdp, state, css);
  const point = await evaluate(cdp, state, `
    const el = document.querySelector(${q(css)});
    if (!el || el.matches(":disabled, [aria-disabled=true]")) return null;
    const link = el.closest("a[href]");
    if (link && (link.origin !== location.origin || link.pathname !== "/" || link.target)) return null;
    el.scrollIntoView({block: "center", inline: "center", behavior: "instant"});
    const rect = el.getBoundingClientRect();
    const x = rect.left + rect.width * ${fraction}, y = rect.top + rect.height / 2;
    return el.contains(document.elementFromPoint(x, y)) ? {x, y} : null;`);
  requireValue(point, "Element is disabled, obscured, or outside the scratch page.");
  const mouse = { ...point, button: "left", clickCount: 1 };
  await cdp.send("Input.dispatchMouseEvent", { ...mouse, type: "mousePressed" });
  await cdp.send("Input.dispatchMouseEvent", { ...mouse, type: "mouseReleased" });
  const dialog = await cdp.dialog();
  requireValue(confirm ? dialog === true : dialog === undefined,
    "Unexpected dialog result. Supply accept or dismiss only for a confirmation step.");
  return "clicked";
}

function viewport(width, height) {
  const dimensions = [Number(width), Number(height)];
  requireValue(dimensions.every((value) => Number.isInteger(value) && value > 0 && value <= 4096),
    "Viewport dimensions must be integers from 1 to 4096.");
  return { width: dimensions[0], height: dimensions[1], deviceScaleFactor: 1, mobile: false };
}

function uploadFile(state, selector, name) {
  if (selector === "#file-input") {
    requireValue(typeof name === "string" && /\.(mp4|mov|m4v)$/i.test(name),
      "Video upload requires an explicit MP4, MOV, or M4V path.");
    const file = path.resolve(name);
    // Match the container suffix across home directories, macOS volume aliases and case variants.
    const founderContainer = /(?:^|\/)Library\/Containers\/com\.ducksuite\.app(?:\/|$)/i;
    requireValue(!founderContainer.test(file), "Video upload cannot use DuckSuite's app container.");
    let parent;
    try {
      parent = realpathSync(path.dirname(file));
    } catch {
      throw new DriveError("Video fixture directory is unavailable.");
    }
    requireValue(!founderContainer.test(parent), "Video upload cannot use DuckSuite's app container.");
    return regularUpload(path.join(parent, path.basename(file)),
      "Video fixture must be a regular, unlinked file.");
  }

  requireValue(selector === "#grade-lut" &&
    typeof name === "string" && /^[A-Za-z0-9][A-Za-z0-9._ -]{0,127}$/.test(name) &&
    /\.cube$/i.test(name), "LUT upload requires a .cube fixture basename and the #grade-lut input.");
  const fixtures = path.join(state.run, "fixtures");
  try {
    directory(fixtures);
  } catch {
    throw new DriveError("This run's fixtures directory is missing or unsafe.");
  }
  return regularUpload(path.join(fixtures, name),
    "LUT fixture must be a regular, unlinked file in this run's fixtures directory.");
}

function regularUpload(file, error) {
  try {
    const info = lstatSync(file);
    if (info.isFile() && info.nlink === 1) return file;
  } catch { /* Keep the supplied path out of terminal output. */ }
  throw new DriveError(error);
}

function gradeLook(value) {
  return typeof value === "string" && (looks.has(value) || /^lut_[a-f0-9]{64}$/.test(value)) ? value : null;
}

// Expose only fields needed by the feature recipes. Raw replies can carry paths, OCR and media.
function apiEvidence(route, data, state) {
  if (route === "/api/health") return { scratch: data.data_root === state.root && data.ok === true };
  if (route === "/api/projects") return { projects: data.projects.map(({ id, source_bytes }) => ({ id, source_bytes })) };
  if (route === "/api/packs") return { packs: data.packs.map(({ id, installed }) => ({ id, installed })) };
  if (route === "/api/settings") {
    return { translation: { engine: data.translation.engine }, storage: { scratch: data.storage.data_root === state.root } };
  }
  if (route === "/api/grade/looks") {
    return { looks: data.looks.filter((look) => looks.has(look)), luts: data.luts.map(({ id }) => ({ id })) };
  }
  if (route.endsWith("/check")) return { check: { state: data.check.state, editor_ready: data.check.editor_ready } };
  if (route.endsWith("/edits")) return { edits: data.edits.map(({ id, kind }) => ({ id, kind })) };
  if (route.endsWith("/grade/cube")) return { size: data.size, hash: data.hash };
  const { edit } = data;
  const grade = edit.cut?.grade;
  return { edit: {
    id: edit.id,
    clips: edit.clips.map(({ kind, scene, start, end, offset }) => ({ kind, scene, start, end, offset })),
    clean: (edit.clean || []).map(({ id, kind, enabled }) => ({ id, kind, enabled })),
    removed_clean: edit.removed_clean || [],
    cut: { grade: grade ? {
      look: gradeLook(grade.look), look_strength: grade.look_strength,
      exposure: grade.exposure, contrast: grade.contrast, saturation: grade.saturation,
      temperature: grade.temperature, tint: grade.tint,
    } : null },
  } };
}

function stepLog(state, cmd, result) {
  directory(state.evidence);
  withFile(path.join(state.evidence, "steps.log"), constants.O_APPEND | constants.O_WRONLY | constants.O_CREAT,
    (fd) => writeFileSync(fd, `${new Date().toISOString()} ${cmd} ${result}\n`));
}

const argumentCounts = {
  goto: [1, 1], route: [0, 0], wait: [1, 2], click: [1, 3], type: [2, 2],
  key: [1, 2], text: [1, 1], count: [1, 1], shot: [1, 1], api: [2, 2], size: [2, 2], upload: [2, 2],
};
const [cmd, ...args] = process.argv.slice(2);
let state;
try {
  requireValue(Object.hasOwn(argumentCounts, cmd), usage);
  const [min, max] = argumentCounts[cmd];
  requireValue(args.length >= min && args.length <= max, usage);
  requireValue(typeof WebSocket === "function", "Use Node.js with built-in WebSocket support.");
  state = loadState();
  let result;
  const [first, second, third] = args;
  if (cmd === "api") {
    requireValue(first === "GET" && (projectApi.test(second) ||
      ["/api/health", "/api/projects", "/api/settings", "/api/packs", "/api/grade/looks"].includes(second)),
    "API reads are limited to the documented scratch recipe endpoints.");
    await proveCore(state);
    const data = second === "/api/health" ? { ok: true, data_root: state.root } :
      await coreJson(state, second, "Scratch API read failed");
    result = q(apiEvidence(second, data, state), null, 2);
  } else {
    const confirm = cmd === "click" ? [second, third].find((arg) => arg === "accept" || arg === "dismiss") : undefined;
    const position = cmd === "click" && second !== confirm ? Number(second) : 0.5;
    if (cmd === "click") {
      requireValue(position > 0 && position < 1 && (!third || (third === confirm && second !== confirm)),
        "Click accepts a horizontal fraction between 0 and 1, followed by optional accept or dismiss.");
    }
    const file = cmd === "upload" ? uploadFile(state, first, second) : undefined;
    if (cmd === "shot") {
      requireValue(/^[a-zA-Z0-9][a-zA-Z0-9_-]{0,79}$/.test(first), "Screenshot name must be a simple label.");
    }
    // Check the run identity before contacting its browser.
    await proveCore(state);
    const cdp = await pageSocket(state, confirm);
    const run = (code) => evaluate(cdp, state, code);
    try {
      await checkPage(cdp, state);
      const viewportFile = path.join(state.run, "viewport.json");
      if (cmd !== "size" && lstatExists(viewportFile)) {
        const { width, height } = readJson(viewportFile, 512);
        await cdp.send("Emulation.setDeviceMetricsOverride", viewport(width, height));
      }
      switch (cmd) {
        case "goto":
          requireValue(routePattern.test(first), "Invalid DuckSuite route.");
          await run(`location.hash = ${q("#/" + first)};`);
          result = first;
          break;
        case "route": {
          const route = await run("return location.hash.slice(2);");
          requireValue(routePattern.test(route), "No recognized DuckSuite route yet.");
          result = route;
          break;
        }
        case "wait": {
          const ms = Number(second ?? 10_000);
          requireValue(Number.isInteger(ms) && ms > 0 && ms <= 300_000, "Wait must be between 1 and 300000 ms.");
          await waitFor(cdp, state, first, ms);
          result = "visible";
          break;
        }
        case "click":
          result = await click(cdp, state, first, position, confirm);
          break;
        case "type": {
          await waitFor(cdp, state, first);
          const changed = await run(`const el = document.querySelector(${q(first)});
            if (!el || el.disabled) return false;
            const value = ${q(second)};
            if (el instanceof HTMLSelectElement) {
              if (![...el.options].some(option => option.value === value && !option.disabled)) return false;
            } else if (!el.matches('input[type=number], input[type=range]') || !/^-?\\d+(\\.\\d+)?$/.test(value)) {
              return false;
            }
            el.value = value;
            el.dispatchEvent(new Event("input", {bubbles: true}));
            el.dispatchEvent(new Event("change", {bubbles: true}));
            return true;`);
          requireValue(changed, "Provide an available select option or a numeric control value.");
          result = "changed";
          break;
        }
        case "key": {
          const key = first.replace(/^Alt\+/, "");
          const modifiers = key === first ? 0 : 1;
          requireValue(/^(?:[bv]|Escape|ArrowLeft|ArrowRight)$/.test(key), "Unsupported recipe key.");
          if (second) {
            await waitFor(cdp, state, second);
            const focused = await run(`const el = document.querySelector(${q(second)});
              el?.focus();
              return Boolean(el && el === document.activeElement);`);
            requireValue(focused, "Could not focus the selected element.");
          }
          const code = key.length === 1 ? `Key${key.toUpperCase()}` : key;
          for (const type of ["rawKeyDown", "keyUp"]) {
            await cdp.send("Input.dispatchKeyEvent", { type, key, code, modifiers });
          }
          result = "pressed";
          break;
        }
        case "text":
          await waitFor(cdp, state, first);
          result = await run(`return document.querySelector(${q(first)})?.innerText;`);
          break;
        case "count":
          result = await run(`return document.querySelectorAll(${q(first)}).length;`);
          break;
        case "upload": {
          const { root } = await cdp.send("DOM.getDocument", { depth: 0 });
          const { nodeId } = await cdp.send("DOM.querySelector", {
            nodeId: root.nodeId, selector: `input[type=file]${first}`,
          });
          requireValue(nodeId, "Fixture input was not found.");
          await checkPage(cdp, state);
          // CDP dispatches the input and change events; a second dispatch would re-run the handler.
          await cdp.send("DOM.setFileInputFiles", { nodeId, files: [file] });
          result = "uploaded";
          break;
        }
        case "size": {
          const metrics = viewport(first, second);
          await cdp.send("Emulation.setDeviceMetricsOverride", metrics);
          withFile(viewportFile, constants.O_WRONLY | constants.O_CREAT, (fd) => {
            ftruncateSync(fd, 0);
            writeFileSync(fd, q({ width: metrics.width, height: metrics.height }));
          });
          result = `viewport ${metrics.width}x${metrics.height}`;
          break;
        }
        case "shot": {
          const { data } = await cdp.send("Page.captureScreenshot", { format: "png" });
          await checkPage(cdp, state);
          directory(state.evidence);
          const destination = path.join(state.evidence, first + ".png");
          withFile(destination, constants.O_WRONLY | constants.O_CREAT | constants.O_EXCL,
            (fd) => writeFileSync(fd, Buffer.from(data, "base64")));
          result = path.relative(repo, destination);
          break;
        }
      }
    } finally {
      cdp.close();
    }
  }
  stepLog(state, cmd, "OK");
  const output = String(result ?? "").replaceAll(state.root, "<scratch root>").replaceAll(state.token, "<redacted>");
  console.log(output);
} catch (error) {
  try {
    if (state) stepLog(state, cmd, "FAIL");
  } catch { /* The original failure is more useful than a second log failure. */ }
  console.error(error instanceof DriveError ? error.message : "Verification step failed.");
  process.exitCode = 1;
}

function lstatExists(file) {
  try {
    lstatSync(file);
    return true;
  } catch (error) {
    if (error.code === "ENOENT") return false;
    throw error;
  }
}
