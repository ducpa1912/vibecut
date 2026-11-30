"""Lifecycle for the local, isolated DuckSuite verification instance."""

import argparse
import ctypes
import fcntl
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
from contextlib import contextmanager
from functools import lru_cache
from urllib.parse import urlsplit

REPO = Path(__file__).resolve().parents[3]
BUILD = REPO / "build"
BASE = BUILD / "verify"
RUNS = BASE / "runs"
EVIDENCE = BASE / "evidence"
CURRENT = BASE / "current.json"
PENDING = BASE / ".pending.json"
LEGACY = BASE / "current.env"
ROLES = ("LAUNCH_PID", "CORE_PID", "CHROME_PID")
INTERRUPTS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
RUN_ID = re.compile(r"[0-9]{8}-[0-9]{6}-[a-f0-9]{12}")
BROWSER_PATH = re.compile(r"/devtools/browser/[a-f0-9-]+")


class VerifyError(Exception):
    pass


def directory(path, create=False):
    if create:
        path.mkdir(mode=0o700, exist_ok=True)
    try:
        info = path.lstat()
    except FileNotFoundError:
        return False
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid():
        raise VerifyError(f"Expected a local directory owned by this user: {path}")
    return True


@contextmanager
def regular_file(path, flags):
    fd = os.open(path, flags | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_nlink != 1:
            raise VerifyError(f"Expected a regular file owned by this user: {path}")
        yield fd
    finally:
        os.close(fd)


@contextmanager
def lifecycle_lock():
    with regular_file(BASE / ".lifecycle.lock", os.O_CREAT | os.O_RDWR) as fd:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise VerifyError("Another duckverify command is in progress.") from None
        yield


def read_json(path):
    try:
        with regular_file(path, os.O_RDONLY) as fd, os.fdopen(fd, encoding="utf-8", closefd=False) as stream:
            return json.load(stream)
    except FileNotFoundError:
        return None
    except ValueError:
        raise VerifyError(f"Invalid JSON in {path}") from None


def write_json(path, value):
    fd, temp = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(value, stream, indent=2)
            stream.write("\n")
        os.replace(temp, path)
    finally:
        Path(temp).unlink(missing_ok=True)


def valid_number(value, low, high):
    return type(value) is int and low <= value <= high


def load_state(path, *, ready=False):
    value = read_json(path)
    if value is None and not os.path.lexists(path):
        return None
    run_id = value.get("RUN_ID") if isinstance(value, dict) else None
    if not isinstance(run_id, str) or not RUN_ID.fullmatch(run_id):
        raise VerifyError(f"Invalid run ID in {path}")
    if value.get("RUN_DIR") != str(RUNS / run_id) or value.get("EVIDENCE") != str(EVIDENCE / run_id):
        raise VerifyError(f"Invalid run paths in {path}")
    if "PROCESS_CWD" in value and value["PROCESS_CWD"] != str(RUNS / run_id / "process-cwd"):
        raise VerifyError(f"Invalid process working directory in {path}")
    started = value.get("PROCESS_STARTS")
    if not isinstance(started, dict) or set(started) - set(ROLES):
        raise VerifyError(f"Invalid process identities in {path}")
    for role in ROLES:
        if role in started:
            if not valid_number(value.get(role), 2, 2**31 - 1):
                raise VerifyError(f"Invalid {role} in {path}")
            if not valid_number(started[role], 1, 2**63 - 1):
                raise VerifyError(f"Invalid start time for {role} in {path}")
        elif role in value or ready:
            raise VerifyError(f"Missing process identity for {role} in {path}")
    if started and "LAUNCH_PID" not in started:
        raise VerifyError(f"Missing launcher identity in {path}")
    if len({value[role] for role in started}) != len(started):
        raise VerifyError(f"Duplicate process IDs in {path}")
    for name, pattern in (("TOKEN", r"[0-9a-f]{48}"), ("SOURCE_FINGERPRINT", r"[0-9a-f]{64}")):
        if not isinstance(value.get(name), str) or not re.fullmatch(pattern, value[name]):
            raise VerifyError(f"Invalid {name} in {path}")
    if ready:
        if not all(valid_number(value.get(key), 1, 65535) for key in ("PORT", "CDP_PORT")):
            raise VerifyError(f"Invalid port in {path}")
        browser_path = value.get("CDP_BROWSER_PATH")
        if not isinstance(browser_path, str) or not BROWSER_PATH.fullmatch(browser_path):
            raise VerifyError(f"Invalid Chrome endpoint in {path}")
    return value


def source_fingerprint():
    digest = hashlib.sha256()
    paths = [REPO / "duck_app.py"]
    if not directory(REPO / "static"):
        raise VerifyError("Missing static source directory.")
    for root in ("duckcore", "static/duck", "bin", "tools"):
        folder = REPO / root
        if not directory(folder):
            if root == "bin":
                continue
            raise VerifyError(f"Missing source directory: {folder}")
        for parent, directories, files in os.walk(folder, onerror=raise_walk_error):
            directories[:] = sorted(set(directories) - {"__pycache__", ".pytest_cache"})
            for name in directories:
                if (Path(parent) / name).is_symlink():
                    raise VerifyError(f"Unexpected symlink in runtime source: {Path(parent) / name}")
            paths.extend(Path(parent) / name for name in files if name != ".DS_Store"
                         and not name.endswith((".pyc", ".pyo")))
    for path in sorted(paths):
        info = path.lstat()
        if not stat.S_ISREG(info.st_mode):
            raise VerifyError(f"Expected a regular runtime file: {path}")
        with path.open("rb") as stream:
            contents = hashlib.file_digest(stream, "sha256").digest()
        digest.update(os.fsencode(path.relative_to(REPO)) + b"\0" + contents)
    return digest.hexdigest()


def raise_walk_error(error):
    raise error


# The Darwin libproc ABI exposes process birth times to microsecond precision.
# Store those with the PIDs so a later cleanup can recognize a recycled PID.
class ProcInfo(ctypes.Structure):
    _fields_ = [
        ("flags", ctypes.c_uint32),
        ("status", ctypes.c_uint32),
        ("exit_status", ctypes.c_uint32), ("pid", ctypes.c_uint32), ("parent", ctypes.c_uint32),
        ("uid", ctypes.c_uint32),
        ("ids", ctypes.c_uint32 * 6),
        ("names", ctypes.c_char * 48),
        ("files", ctypes.c_uint32),
        ("group", ctypes.c_uint32),
        ("tail", ctypes.c_uint32 * 4),
        ("seconds", ctypes.c_uint64),
        ("microseconds", ctypes.c_uint64),
    ]


@lru_cache(maxsize=1)
def libproc():
    return ctypes.CDLL("/usr/lib/libproc.dylib", use_errno=True)


def live_processes(pid=None):
    selection = ["-p", str(pid)] if pid is not None else ["-ax"]
    result = subprocess.run(
        ["/bin/ps", *selection, "-o", "pid=", "-o", "ppid=", "-o", "pgid=", "-o", "uid=", "-o", "stat="],
        capture_output=True, text=True, timeout=2, env={"LC_ALL": "C"}, check=False,
    )
    if pid is not None and result.returncode == 1 and not result.stdout.strip() and not result.stderr:
        return {}
    if result.returncode:
        raise VerifyError("Could not read verification process status.")
    rows = {}
    for line in result.stdout.splitlines():
        if not line.strip():
            continue
        process, parent, group, uid, status = line.split()
        if int(uid) == os.getuid() and not status.startswith("Z"):
            rows[int(process)] = (int(parent), int(group))
    return rows


def process_info(pid):
    info = ProcInfo()
    size = ctypes.sizeof(info)
    query = libproc().proc_pidinfo
    for delay in (0.02, 0.05, 0):
        if query(pid, 3, ctypes.c_uint64(0), ctypes.byref(info), size) == size:
            if info.uid != os.getuid() or info.status == 5:  # SZOMB
                return None
            return info.seconds * 1_000_000 + info.microseconds, info.group, info.parent
        # kill(pid, 0) can still succeed on a zombie pending reap.
        if pid not in live_processes(pid):
            return None
        if delay:
            time.sleep(delay)
    raise VerifyError(f"Could not identify live process {pid}. Recovery state kept.")


def remember_process(state, role, process):
    info = process_info(process.pid)
    group = state.get("LAUNCH_PID", process.pid)
    if info is None or info[1] != group:
        raise VerifyError(f"{role} exited before it could be recorded")
    state[role] = process.pid
    state["PROCESS_STARTS"][role] = info[0]
    write_json(PENDING, state)


def owned(state, role):
    if role not in state:
        return False
    identity = process_info(state[role])
    return identity is not None and identity[:2] == (state["PROCESS_STARTS"][role], state["LAUNCH_PID"])


def helper_marker(state):
    return hashlib.sha256(("verify helper:" + state["TOKEN"]).encode()).hexdigest()


def is_run_helper(pid, state):
    # Called only for an orphan using the exact private cwd. Compare the
    # inherited run marker in memory; never log process arguments or environment.
    result = subprocess.run(
        ["/bin/ps", "eww", "-p", str(pid), "-o", "command="],
        capture_output=True, timeout=3, check=False,
    )
    expected = ("DUCK_VERIFY_HELPER=" + helper_marker(state)).encode()
    return result.returncode == 0 and expected in result.stdout.split()


def run_processes(state, known):
    group = state.get("LAUNCH_PID")
    cwd = state["PROCESS_CWD"]
    table = live_processes()
    matches = {}
    for pid, started in known.items():
        identity = process_info(pid)
        if identity is not None and identity[0] == started:
            matches[pid] = started

    members = {pid for pid, (_, pgid) in table.items() if pgid == group}
    anchored = bool(members.intersection(matches))
    for pid in members if anchored else ():
        identity = process_info(pid)
        if identity is not None and identity[1] == group:
            matches[pid] = identity[0]

    children = {}
    for pid, (parent, _) in table.items():
        children.setdefault(parent, []).append(pid)
    to_visit = list(matches)
    while to_visit:
        parent = to_visit.pop()
        for pid in children.get(parent, ()):
            if pid not in matches:
                identity = process_info(pid)
                parent_info = process_info(parent)
                if (identity is not None and identity[2] == parent and parent_info is not None
                        and parent_info[0] == matches[parent] and identity[0] >= matches[parent]):
                    matches[pid] = identity[0]
                    to_visit.append(pid)

    # Detached helpers may survive a crashed core. A cwd alone cannot prove
    # parentage: preserve the run for recovery rather than signaling strangers.
    if not matches and Path(cwd).is_dir():
        scan = subprocess.run(
            ["/usr/sbin/lsof", "-nP", "-a", "-d", "cwd", "-t", "--", cwd],
            capture_output=True, text=True, timeout=5, check=False,
        )
        if scan.returncode not in (0, 1) or (scan.returncode == 1 and scan.stderr.strip()):
            raise VerifyError("Could not inspect scratch directory use. Recovery state kept.")
        unknown = {int(pid) for pid in scan.stdout.split()} - matches.keys()
        for pid in tuple(unknown):
            identity = process_info(pid)
            if identity is None:
                unknown.remove(pid)
            elif is_run_helper(pid, state) and process_info(pid) == identity:
                matches[pid] = identity[0]
                unknown.remove(pid)
        if unknown and not matches:
            raise VerifyError(f"Scratch directory is still in use by unverified PIDs {sorted(unknown)}. Recovery state kept.")

    if members and not anchored and not matches:
        raise VerifyError("Cannot prove ownership of the surviving process group. Recovery state kept.")

    caller = os.getpid()
    while caller > 1 and caller in table:
        if caller in matches:
            raise VerifyError("Cannot clean up from inside the verification process tree. Recovery state kept.")
        caller = table[caller][0]
    known.update(matches)
    return matches


def stop_processes(state):
    if "PROCESS_CWD" not in state:
        raise VerifyError("This run did not record a private process working directory. Recovery state kept.")
    known = {state[role]: started for role, started in state["PROCESS_STARTS"].items()}
    for signum, timeout in ((signal.SIGTERM, 4), (signal.SIGKILL, 4)):
        deadline = time.monotonic() + timeout
        signaled = set()
        empty_scan = False
        while time.monotonic() < deadline:
            remaining = run_processes(state, known)
            if not remaining and empty_scan:
                return
            empty_scan = not remaining
            for pid, started in remaining.items():
                identity = process_info(pid)
                if (pid, started) not in signaled and identity is not None and identity[0] == started:
                    try:
                        os.kill(pid, signum)
                    except ProcessLookupError:
                        pass
                    signaled.add((pid, started))
            # The launcher ignores TERM once it has stopped starting services.
            if signum == signal.SIGTERM and set(remaining) == {state.get("LAUNCH_PID")}:
                break
            time.sleep(0.1)
    raise VerifyError("Timed out stopping verification processes. Recovery state kept.")


def listener_owned(port, pid):
    result = subprocess.run(
        ["/usr/sbin/lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN", "-Fpn"],
        capture_output=True, text=True, timeout=2, check=False,
    )
    lines = result.stdout.splitlines()
    return (result.returncode == 0 and {line for line in lines if line.startswith("p")} == {f"p{pid}"}
            and {line for line in lines if line.startswith("n")} == {f"n127.0.0.1:{port}"})


def request_json(port, path, token=None):
    connection = http.client.HTTPConnection("127.0.0.1", port, timeout=1)
    try:
        headers = {"Authorization": f"Bearer {token}"} if token else {}
        connection.request("GET", path, headers=headers)
        response = connection.getresponse()
        if response.status == 200:
            return json.loads(response.read(1024 * 1024))
    except (OSError, http.client.HTTPException, ValueError):
        pass
    finally:
        connection.close()
    return None


def core_healthy(state):
    health = request_json(state["PORT"], "/api/health", state["TOKEN"])
    return (isinstance(health, dict) and health.get("ok") is True and health.get("app") == "DuckSuite"
            and health.get("data_root") == str(Path(state["RUN_DIR"]) / "root"))


def cdp_endpoint_healthy(state):
    version = request_json(state["CDP_PORT"], "/json/version")
    if not isinstance(version, dict) or not isinstance(version.get("webSocketDebuggerUrl"), str):
        return False
    url = urlsplit(version["webSocketDebuggerUrl"])
    return (url.scheme == "ws" and url.netloc == f"127.0.0.1:{state['CDP_PORT']}"
            and url.path == state["CDP_BROWSER_PATH"] and not url.query and not url.fragment)


def cdp_healthy(state, *, welcome=False):
    if not cdp_endpoint_healthy(state):
        return False
    origin = f"http://127.0.0.1:{state['PORT']}/"
    targets = request_json(state["CDP_PORT"], "/json/list")
    return isinstance(targets, list) and any(
        isinstance(target, dict) and target.get("type") == "page"
        and isinstance(target.get("url"), str)
        and (target["url"] == origin + "#/welcome" if welcome else target["url"].startswith(origin))
        for target in targets
    )


def open_browser_page(state, env):
    # Pass the token in stdin and use Chrome's verified loopback WebSocket.
    script = """
const fs = require('node:fs');
const { endpoint, url } = JSON.parse(fs.readFileSync(0, 'utf8'));
const socket = new WebSocket(endpoint);
socket.addEventListener('open', () => {
  socket.send(JSON.stringify({ id: 1, method: 'Target.createTarget', params: { url } }));
});
socket.addEventListener('message', ({ data }) => {
  const reply = JSON.parse(data);
  if (reply.id === 1) process.exit(reply.result?.targetId ? 0 : 1);
});
socket.addEventListener('error', () => process.exit(1));
socket.addEventListener('close', () => process.exit(1));
"""
    result = subprocess.run(
        ["node", "-e", script], input=json.dumps({
            "endpoint": f"ws://127.0.0.1:{state['CDP_PORT']}{state['CDP_BROWSER_PATH']}",
            "url": f"http://127.0.0.1:{state['PORT']}/#t={state['TOKEN']}",
        }), text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        env={key: value for key, value in env.items() if key not in {"NODE_OPTIONS", "NODE_PATH"}},
        cwd=state["PROCESS_CWD"], timeout=5, check=False,
    )
    if result.returncode:
        raise VerifyError("Chrome DevTools could not open the DuckSuite page.")


def wait_for(description, probe, timeout, *processes):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        for process in processes:
            if process.poll() is not None:
                raise VerifyError(f"Process {process.pid} exited with status {process.returncode} while waiting for {description}.")
        value = probe()
        if value:
            return value
        time.sleep(0.1)
    raise VerifyError(f"Timed out waiting for {description}.")


def core_port(log, expected_pid):
    with log.open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            try:
                value = json.loads(line)
            except ValueError:
                continue
            if isinstance(value, dict) and "port" in value:
                if value.get("pid") != expected_pid or not valid_number(value["port"], 1, 65535):
                    raise VerifyError("Core readiness handshake reported an unexpected PID or port.")
                return value["port"]
    return None


def chrome_endpoint(profile):
    try:
        parts = (profile / "DevToolsActivePort").read_text(encoding="utf-8").splitlines()
    except FileNotFoundError:
        return None
    if (len(parts) == 2 and re.fullmatch(r"[0-9]{1,5}", parts[0])
            and 1 <= int(parts[0]) <= 65535 and BROWSER_PATH.fullmatch(parts[1])):
        return int(parts[0]), parts[1]
    return None


def serve(state, chrome, children):
    run = Path(state["RUN_DIR"])
    evidence = Path(state["EVIDENCE"])
    root = run / "root"
    profile = run / "chrome"
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("DUCK_", "VIBECUT_", "PYTHON", "UVICORN_"))}
    env.pop("WEB_CONCURRENCY", None)
    env["DUCK_VERIFY_HELPER"] = helper_marker(state)
    core_env = {**env, "DUCK_TOKEN": state["TOKEN"], "DUCK_DATA": str(root),
                "DUCK_DATA_ROOT": str(root), "DUCK_STATIC_DIR": str(REPO / "static" / "duck")}

    with (evidence / "core.out").open("xb") as out, (evidence / "core.err").open("xb") as err:
        core = subprocess.Popen(
            [sys.executable, "-B", "-X", f"pycache_prefix={run / 'pycache'}",
             str(REPO / "duck_app.py"), "--data-root", str(root), "--port", "0"],
            cwd=state["PROCESS_CWD"], env=core_env, stdin=subprocess.DEVNULL, stdout=out, stderr=err,
        )
    children.append(core)
    remember_process(state, "CORE_PID", core)
    state["PORT"] = wait_for("the core handshake", lambda: core_port(evidence / "core.out", core.pid), 30, core)
    wait_for(
        "authenticated core health on the scratch root",
        lambda: listener_owned(state["PORT"], core.pid) and core_healthy(state), 10, core,
    )

    with (evidence / "chrome.log").open("xb") as log:
        browser = subprocess.Popen(
            [chrome, "--headless=new", "--remote-debugging-port=0", "--remote-debugging-address=127.0.0.1",
             f"--user-data-dir={profile}", "--no-first-run", "--no-default-browser-check",
             "--disable-background-networking", "--disable-component-update", "--disable-crashpad-for-testing", "--disable-breakpad", "--disable-crash-reporter",
             "--use-mock-keychain", "--password-store=basic", "--no-proxy-server", "--disable-gpu", "--window-size=1440,900",
             "about:blank"],
            cwd=state["PROCESS_CWD"], env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
        )
    children.append(browser)
    remember_process(state, "CHROME_PID", browser)
    state["CDP_PORT"], state["CDP_BROWSER_PATH"] = wait_for(
        "Chrome's DevToolsActivePort file", lambda: chrome_endpoint(profile), 40, core, browser,
    )
    wait_for(
        "Chrome's loopback DevTools endpoint",
        lambda: listener_owned(state["CDP_PORT"], browser.pid) and cdp_endpoint_healthy(state), 10, core, browser,
    )
    open_browser_page(state, env)
    wait_for("DuckSuite Welcome in Chrome DevTools", lambda: cdp_healthy(state, welcome=True), 30, core, browser)
    errors = instance_errors(state)
    if errors:
        raise VerifyError(" ".join(errors))
    write_json(PENDING, state)
    write_json(run / "launch-result.json", {"ok": True})


def launch_worker(chrome):
    # Launch may die before recording us. EOF closes this gate without
    # starting any services. Once recorded, the group is recoverable.
    if sys.stdin.buffer.read(1) != b"1":
        return
    state = load_state(PENDING)
    if (state is None or state.get("LAUNCH_PID") != os.getpid() or not owned(state, "LAUNCH_PID")
            or state.get("PROCESS_CWD") != os.getcwd()):
        raise VerifyError("Missing launch ownership record")
    signal.signal(signal.SIGTERM, interrupted)
    children = []
    try:
        serve(state, chrome, children)
    except (VerifyError, OSError, ValueError, subprocess.SubprocessError) as error:
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        message = str(error).replace(state["TOKEN"], "[redacted]")
        write_json(Path(state["RUN_DIR"]) / "launch-result.json", {"error": message})
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    # Keep the isolated session anchored until teardown, even if a service exits.
    while True:
        for child in children:
            child.poll()
        time.sleep(0.25)


def instance_errors(state):
    errors = []
    if not owned(state, "LAUNCH_PID"):
        errors.append("Launcher identity is missing or has changed.")
    run = Path(state["RUN_DIR"])
    if not directory(run) or not directory(run / "root") or not directory(run / "chrome"):
        errors.append("Scratch data root or Chrome profile is missing.")
    if "PROCESS_CWD" not in state or not directory(Path(state["PROCESS_CWD"])):
        errors.append("Private process working directory is missing.")
    if not owned(state, "CORE_PID") or not listener_owned(state["PORT"], state["CORE_PID"]):
        errors.append("Core PID does not own the loopback listener.")
    elif not core_healthy(state):
        errors.append("Authenticated core health did not report this run's scratch root.")
    if not owned(state, "CHROME_PID") or not listener_owned(state["CDP_PORT"], state["CHROME_PID"]):
        errors.append("Chrome PID does not own the loopback DevTools listener.")
    elif not cdp_healthy(state):
        errors.append("Chrome DevTools did not report this run's browser and DuckSuite page.")
    return errors


def remove_run(state):
    run = RUNS / state["RUN_ID"]
    if directory(run):
        shutil.rmtree(run)
    PENDING.unlink()


def retire(state, *, current=False):
    if current:
        os.replace(CURRENT, PENDING)
    stop_processes(state)
    remove_run(state)


def rollback_launch(state):
    published = load_state(CURRENT, ready=True)
    pending = load_state(PENDING)
    if published is not None and pending is not None:
        raise VerifyError("Both published and pending state exist. Recovery state kept.")
    record = published if published is not None else pending
    if record is not None:
        if record["RUN_ID"] != state["RUN_ID"]:
            raise VerifyError("Launch recovery record belongs to a different run. Recovery state kept.")
        retire(record, current=published is not None)
    elif directory(Path(state["RUN_DIR"])):
        Path(state["RUN_DIR"]).rmdir()


def browser_executable():
    override = os.environ.get("DUCK_VERIFY_CHROME")
    if override:
        return Path(override).expanduser().absolute()
    cache = Path.home() / "Library/Caches/ms-playwright"
    binary = Path("Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing")
    for revision in sorted(cache.glob("chromium-[0-9]*"),
                           key=lambda path: int(path.name[9:]) if path.name[9:].isdigit() else 0,
                           reverse=True):
        candidate = revision / "chrome-mac-arm64" / binary
        if candidate.is_file():
            return candidate
    raise VerifyError("Set DUCK_VERIFY_CHROME to an installed Chrome for Testing executable.")


def launch():
    prior = load_state(CURRENT, ready=True)
    pending = load_state(PENDING)
    if prior is not None and pending is not None:
        raise VerifyError("Both published and pending state exist. Resolve the conflicting records first.")
    if prior is not None:
        if any(owned(prior, role) for role in ROLES):
            raise VerifyError(f"Run {prior['RUN_ID']} is already active. Use it or run cleanup.")
        retire(prior, current=True)
    if pending is not None:
        retire(pending)

    chrome = browser_executable()
    if not chrome.is_file() or not os.access(chrome, os.X_OK):
        raise VerifyError(f"Chrome executable is unavailable: {chrome}")
    if shutil.which("node") is None:
        raise VerifyError("Node.js 22 or later is required to open the DuckSuite page in Chrome.")
    source = source_fingerprint()
    run_id = time.strftime("%Y%m%d-%H%M%S") + "-" + secrets.token_hex(6)
    run, evidence = RUNS / run_id, EVIDENCE / run_id
    cwd = run / "process-cwd"
    state = {"RUN_ID": run_id, "RUN_DIR": str(run), "EVIDENCE": str(evidence),
             "TOKEN": secrets.token_hex(24), "SOURCE_FINGERPRINT": source, "PROCESS_STARTS": {},
             "PROCESS_CWD": str(cwd)}
    run.mkdir(mode=0o700)
    try:
        write_json(PENDING, state)
        (run / "root").mkdir(mode=0o700)
        (run / "chrome").mkdir(mode=0o700)
        (run / "fixtures").mkdir(mode=0o700)
        cwd.mkdir(mode=0o700)
        evidence.mkdir(mode=0o700)
        reader, writer = os.pipe()
        with os.fdopen(reader, "rb") as gate_read, os.fdopen(writer, "wb") as gate_write:
            with (evidence / "launcher.log").open("xb") as log:
                worker = subprocess.Popen(
                    [sys.executable, "-I", "-B", __file__, "_worker", str(chrome)], cwd=cwd,
                    stdin=gate_read, stdout=log, stderr=subprocess.STDOUT, start_new_session=True,
                )
            remember_process(state, "LAUNCH_PID", worker)
            gate_write.write(b"1")
        result = wait_for("the verification instance", lambda: read_json(run / "launch-result.json"), 115, worker)
        if result.get("ok") is not True:
            raise VerifyError(result["error"])
        state = load_state(PENDING, ready=True)
        if source_fingerprint() != source:
            raise VerifyError("Runtime source changed during launch. Launch again against the current files.")
        errors = instance_errors(state)
        if errors:
            raise VerifyError(" ".join(errors))
        os.replace(PENDING, CURRENT)
        print(f"ready: core http://127.0.0.1:{state['PORT']} (pid {state['CORE_PID']}), "
              f"chrome cdp {state['CDP_PORT']} (pid {state['CHROME_PID']})")
        print(f"evidence: {evidence}", flush=True)
    except BaseException as error:
        previous_mask = signal.pthread_sigmask(signal.SIG_BLOCK, INTERRUPTS)
        try:
            try:
                rollback_launch(state)
            except (VerifyError, OSError, subprocess.SubprocessError) as rollback_error:
                raise VerifyError(f"{error}\nRollback incomplete: {rollback_error}") from None
        finally:
            signal.pthread_sigmask(signal.SIG_SETMASK, previous_mask)
            print(f"Launch failed. Logs: {evidence}", file=sys.stderr)
        raise


def command(action):
    create = action == "launch"
    if not directory(BUILD, create=create) or not directory(BASE, create=create):
        if action == "cleanup":
            print("nothing to clean")
            return 0
        raise VerifyError("No instance. Run duckverify.sh launch.")
    with lifecycle_lock():
        if os.path.lexists(LEGACY):
            raise VerifyError("Legacy current.env exists. Retire that instance using its original harness first.")
        directory(RUNS, create=create)
        directory(EVIDENCE, create=create)
        if action == "launch":
            launch()
            return 0
        state = load_state(CURRENT, ready=True)
        pending = load_state(PENDING)
        if state is not None and pending is not None:
            raise VerifyError("Both published and pending state exist. Resolve the conflicting records first.")
        if action == "cleanup":
            record = state if state is not None else pending
            if record is None:
                print("nothing to clean")
            else:
                retire(record, current=state is not None)
                print(f"cleaned run {record['RUN_ID']}; evidence kept at {record['EVIDENCE']}")
            return 0
        if state is None:
            if pending is not None:
                raise VerifyError("Launch was interrupted. Run duckverify.sh cleanup or launch.")
            raise VerifyError("No instance. Run duckverify.sh launch.")
        if action == "status":
            print(json.dumps({key: value for key, value in state.items() if key != "TOKEN"}, indent=2))
            return 0

        errors = instance_errors(state)
        if source_fingerprint() != state["SOURCE_FINGERPRINT"]:
            errors.append("Runtime source changed since launch. Run cleanup, then launch.")
        for error in errors:
            print(error, file=sys.stderr)
        print("DOCTOR FAILED" if errors else "DOCTOR OK")
        return int(bool(errors))


def interrupted(signum, _frame):
    raise VerifyError(f"Interrupted by {signal.Signals(signum).name}.")


def main():
    os.umask(0o077)
    if len(sys.argv) == 3 and sys.argv[1] == "_worker":
        launch_worker(sys.argv[2])
        return 0
    parser = argparse.ArgumentParser(
        prog="duckverify.sh",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="Repeatable Welcome and Settings proof\n"
               "  python3 .claude/skills/verify/smoke-settings.py",
    )
    parser.add_argument("action", choices=("launch", "doctor", "cleanup", "status"))
    args = parser.parse_args()
    for signum in INTERRUPTS:
        signal.signal(signum, interrupted)
    try:
        return command(args.action)
    except (VerifyError, OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"duckverify: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
