import json
import os
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest


BACKEND = Path(__file__).resolve().parents[1] / "package/contents/code/bowl_backend.py"


class CodexQuotaTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.quota = self.root / "cache/bowl/codex-quota.json"
        self.env = dict(os.environ, HOME=tmp.name, PATH=tmp.name,
                        CODEX_HOME=str(self.root / ".codex"), XDG_CACHE_HOME=str(self.root / "cache"),
                        XDG_DATA_HOME=str(self.root / "data"))
        cli = self.root / "codex"
        cli.write_text(f"#!{sys.executable}\n" + """
import json, os, sys
from pathlib import Path

if sys.argv[1:] == ["login", "status"]:
    print("Logged in using ChatGPT")
    sys.exit()
assert sys.argv[1:] == ["app-server"]
root = Path(os.environ["HOME"])
request = json.loads(input())
assert request["method"] == "initialize"
print(json.dumps({"id": request["id"], "result": {}}), flush=True)
assert json.loads(input())["method"] == "initialized"
request = json.loads(input())
assert request["method"] == "account/rateLimits/read"
with (root / "calls").open("a") as f:
    f.write("check\\n")
print(json.dumps({"method": "notice", "params": {}}))
print(json.dumps(dict(id=request["id"], **json.loads((root / "reply").read_text()))), flush=True)
""")
        cli.chmod(0o700)
        self.window = dict(usedPercent=43, windowDurationMins=300, resetsAt=int(time.time()) + 3600)
        self.reply(result={"rateLimitsByLimitId": {"codex": {"primary": self.window}}})

    def run_cli(self, *args):
        return subprocess.check_output([sys.executable, str(BACKEND), *args], env=self.env, timeout=20)

    def reply(self, **reply):
        (self.root / "reply").write_text(json.dumps(reply))

    def usage(self):
        return json.loads(self.run_cli("usage"))["agents"]["codex"]

    def record_session(self, seconds):
        path = self.root / ".codex/sessions/local.jsonl"
        path.parent.mkdir(parents=True, exist_ok=True)
        stamp = datetime.fromtimestamp(seconds, timezone.utc).isoformat()
        payload = {"type": "token_count", "rate_limits": {"primary": {
            "used_percent": 75, "window_minutes": 300, "resets_at": self.window["resetsAt"]}},
            "info": {"last_token_usage": {"input_tokens": 17, "cached_input_tokens": 3}}}
        with path.open("a") as stream:
            stream.write(json.dumps(dict(timestamp=stamp, payload=payload)) + "\n")

    def test_refresh_and_newer_session(self):
        self.record_session(time.time() - 60)
        self.run_cli("refresh-codex", "--force")
        data = self.usage()
        self.assertEqual(data["windows"][0]["utilization"], 0.43)
        self.assertEqual(data["days"][-1], 14)
        self.record_session(time.time() + 2)
        self.assertEqual(self.usage()["windows"][0]["utilization"], 0.75)

    def test_rpc_failure_uses_local_data(self):
        self.reply(error={"code": -1, "message": "unavailable"})
        self.run_cli("refresh-codex", "--force")
        self.record_session(time.time())
        self.assertEqual(self.usage()["windows"][0]["utilization"], 0.75)

    def test_periodic_refresh_without_a_session(self):
        self.usage()
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            if self.quota.exists() and json.loads(self.quota.read_text()).get("windows"):
                break
            time.sleep(0.02)
        self.assertEqual(self.usage()["windows"][0]["utilization"], 0.43)
        self.assertEqual((self.root / "calls").read_text().splitlines(), ["check"])

    def test_parallel_checks_share_cache_and_error_preserves_it(self):
        self.reply(result={"rateLimits": {"secondary": self.window}})
        with ThreadPoolExecutor(2) as pool:
            list(pool.map(lambda _: self.run_cli("refresh-codex", "--force"), range(2)))
        cached = json.loads(self.quota.read_text())
        self.assertEqual((self.root / "calls").read_text().splitlines(), ["check"])
        self.assertEqual(cached["windows"][0]["resetsAt"], self.window["resetsAt"])
        self.quota.write_text(json.dumps(dict(cached, lastCheck=0)))
        self.reply(error={"code": -1})
        self.run_cli("refresh-codex")
        self.assertEqual(self.usage()["windows"], cached["windows"])
