#!/usr/bin/env python3
"""rclone giả cho kiểm thử (tests/uptest.lpr, qua biến TVA_RCLONE) – KHÔNG phải rclone thật, chỉ đủ các lệnh app dùng:
config create · obscure - · mkdir · copyto (in dòng tiến độ, giả làm mới token) · link.
"Ổ mạng" là thư mục FAKE_RCLONE_ROOT/<type>/…; ghi các lệnh vào FAKE_RCLONE_LOG (jsonl)."""
import json, os, shutil, sys

ROOT = os.environ.get("FAKE_RCLONE_ROOT", "/tmp/fake-rclone")
LOG = os.environ.get("FAKE_RCLONE_LOG")
args = sys.argv[1:]


def log(**kw):
    if LOG:
        with open(LOG, "a") as f:
            f.write(json.dumps(kw) + "\n")


def opt(name):
    return args[args.index(name) + 1] if name in args else None


def read_conf(fn):
    sec, cur = {}, None
    for ln in open(fn, encoding="utf-8").read().splitlines():
        ln = ln.strip()
        if ln.startswith("["):
            cur = ln.strip("[]")
            sec[cur] = {}
        elif "=" in ln and cur:
            k, v = ln.split("=", 1)
            sec[cur][k.strip()] = v.strip()
    return sec


def write_conf(fn, sec):
    with open(fn, "w", encoding="utf-8") as f:
        for name, kv in sec.items():
            f.write("[%s]\n" % name + "".join("%s = %s\n" % (k, v) for k, v in kv.items()) + "\n")


def remote_path(spec, conf):
    name, path = spec.split(":", 1)
    kv = read_conf(conf)[name]
    if kv["type"] in ("ftp", "sftp") and not kv.get("pass", "").startswith("obsc-"):
        sys.stderr.write("ERROR : login failed: bad password\n")
        sys.exit(1)
    if kv["type"] in ("drive", "onedrive", "dropbox") and "token" not in kv:
        sys.stderr.write("ERROR : no token\n")
        sys.exit(1)
    return kv, os.path.join(ROOT, kv["type"], path)


cmd = args[0] if args else ""
conf = opt("--config")
if cmd == "version":
    print("rclone v0.0-fake")
elif cmd == "obscure":
    print("obsc-" + sys.stdin.readline().strip().encode().hex())
elif cmd == "config" and args[1] == "create":
    name, typ = args[2], args[3]
    sys.stdin.read()
    kv = {"type": typ}
    for a in args[4:]:
        if "=" in a and not a.startswith("--"):
            k, v = a.split("=", 1)
            kv[k] = v
    kv["token"] = json.dumps({"access_token": "a1", "refresh_token": "r1"})
    write_conf(conf, {name: kv})
    log(cmd="config", type=typ, extra=sorted(kv))
    print("Remote config")
elif cmd == "mkdir":
    kv, p = remote_path(args[1], conf)
    os.makedirs(p, exist_ok=True)
    log(cmd="mkdir", type=kv["type"], path=args[1])
elif cmd == "copyto":
    kv, p = remote_path(args[2], conf)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    shutil.copyfile(args[1], p)
    sz = os.path.getsize(p) / 1048576
    sys.stderr.write("%.3f MiB / %.3f MiB, 50%%, 1 MiB/s, ETA 1s\n" % (sz / 2, sz))
    sys.stderr.write("%.3f MiB / %.3f MiB, 100%%, 1 MiB/s, ETA 0s\n" % (sz, sz))
    if "token" in kv:   # rclone làm mới token → app phải lưu lại
        sec = read_conf(conf)
        sec[args[2].split(":")[0]]["token"] = json.dumps({"access_token": "a2", "refresh_token": "r2"})
        write_conf(conf, sec)
    log(cmd="copyto", type=kv["type"], path=args[2], bytes=os.path.getsize(p))
elif cmd == "link":
    kv, p = remote_path(args[1], conf)
    if not os.path.exists(p):
        sys.exit(3)
    print("https://drive.example/share/" + os.path.basename(p))
else:
    sys.stderr.write("ERROR : unknown command %s\n" % cmd)
    sys.exit(1)
