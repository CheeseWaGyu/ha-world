"""HA World app: exposes only the configured entities, to a client that knows the app's own token."""
import hashlib, hmac, json, os, secrets, ssl, threading, time, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DATA = os.environ.get("DATA_DIR", "/data")
HA = os.environ.get("HA_URL", "http://supervisor/core/api")
PORT = int(os.environ.get("PORT", "8765"))
KINDS = {"light": 0, "switch": 0, "fan": 0, "input_boolean": 0, "cover": 1,
         "scene": 2, "script": 2, "binary_sensor": 3, "sensor": 3}
DOORS = {"door", "garage", "gate", "window"}

with open(os.path.join(DATA, "options.json"), encoding="utf-8") as f:
    OPT = json.load(f)


def load_token():
    if OPT.get("token"):
        if len(OPT["token"]) < 16:
            raise SystemExit("token must be at least 16 characters (or leave it empty)")
        return OPT["token"]
    path = os.path.join(DATA, "token")
    if not os.path.exists(path):
        with open(path, "w") as f:
            f.write(secrets.token_urlsafe(32))
    with open(path) as f:
        token = f.read().strip()
    print("Token for the bridge:", token)
    return token


def load_entities():
    out = []
    for item in OPT.get("entities", []):
        eid = item["entity_id"].strip()
        domain = eid.split(".")[0]
        if domain not in KINDS:
            print("ignored (this kind of entity is not supported):", eid)
        elif len(out) == 8:
            print("ignored (only 8 entities fit):", eid)
        else:
            out.append({"id": eid, "domain": domain, "name": item["name"], "read_only": bool(item.get("read_only")),
                        "key": hashlib.sha256(eid.encode()).hexdigest()[:8]})
    return out


TOKEN = load_token()
ENTITIES = load_entities()
last_use = {}
lock = threading.Lock()


def ha(path, body=None):
    req = urllib.request.Request(HA + path, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + os.environ["SUPERVISOR_TOKEN"],
                                          "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=5) as r:
        return json.load(r)


def describe(slot, e):
    out = {"slot": slot, "key": e["key"], "name": e["name"], "kind": KINDS[e["domain"]],
           "on": False, "available": False, "value": ""}
    try:
        s = ha("/states/" + e["id"])
    except Exception as err:
        print("cannot read", e["id"], err)
        return out
    state = s["state"]
    out["available"] = state not in ("unavailable",) and (e["domain"] in ("scene", "script") or state != "unknown")
    out["on"] = state in ("on", "open", "opening")
    if e["domain"] == "sensor" and out["available"]:
        unit = s.get("attributes", {}).get("unit_of_measurement", "")
        out["value"] = "".join(c for c in state + unit if " " <= c <= "~" and c != "|")[:8]
    return out


def use(slot, key):
    """Returns (ok, message)."""
    if not (isinstance(slot, int) and 0 <= slot < len(ENTITIES)) or ENTITIES[slot]["key"] != key:
        return False, "list changed"
    e = ENTITIES[slot]
    domain = e["domain"]
    if e["read_only"] or KINDS[domain] == 3:
        return False, "read only"
    with lock:
        if time.monotonic() - last_use.get(e["id"], -9) < 0.5:
            return False, "too fast"
        last_use[e["id"]] = time.monotonic()
    try:
        if domain == "cover" and not OPT.get("allow_doors"):
            if ha("/states/" + e["id"]).get("attributes", {}).get("device_class") in DOORS:
                return False, "doors are locked out"
        service = "toggle" if KINDS[domain] in (0, 1) else "turn_on"
        ha("/services/%s/%s" % (domain, service), {"entity_id": e["id"]})
    except Exception as err:
        print("cannot use", e["id"], err)
        return False, "HA error"
    print("used", e["id"])
    return True, "ok"


class Handler(BaseHTTPRequestHandler):
    timeout = 10

    def reply(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def allowed(self):
        given = self.headers.get("Authorization", "").encode("latin-1", "replace")
        if hmac.compare_digest(given, ("Bearer " + TOKEN).encode()):
            return True
        time.sleep(1)
        self.reply(401, {"error": "bad token"})
        return False

    def do_GET(self):
        if not self.allowed():
            return
        if self.path != "/v1/state":
            return self.reply(404, {})
        self.reply(200, {"entities": [describe(i, e) for i, e in enumerate(ENTITIES)]})

    def do_POST(self):
        if not self.allowed():
            return
        if self.path != "/v1/use":
            return self.reply(404, {})
        try:
            length = int(self.headers.get("Content-Length", 0))
            if not 0 < length <= 1000:
                raise ValueError
            body = json.loads(self.rfile.read(length))
            slot, key = body["slot"], body["key"]
        except (ValueError, KeyError, TypeError):
            return self.reply(400, {"error": "bad request"})
        ok, message = use(slot, key)
        self.reply(200, {"ok": ok, "message": message})

    def log_message(self, *args):
        pass


print("HA World: %d entities, listening on port %d" % (len(ENTITIES), PORT))
context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(os.path.join("/ssl", OPT["certfile"]), os.path.join("/ssl", OPT["keyfile"]))
server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
server.socket = context.wrap_socket(server.socket, server_side=True)
server.serve_forever()
