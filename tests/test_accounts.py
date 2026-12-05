import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest

from test_codex_quota import BACKEND


class AccountFlows(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.env = dict(os.environ, HOME=temp.name, PATH=temp.name, CODEX_HOME=str(self.root / ".codex"),
                        CLAUDE_CONFIG_DIR=str(self.root / ".claude"), XDG_DATA_HOME=str(self.root / "data"),
                        XDG_CACHE_HOME=str(self.root / "cache"), OPENAI_API_KEY="outside-test-profile")
        self.script("konsole", """
import json, os, sys
from pathlib import Path
Path(os.environ["HOME"], "terminal").write_text(json.dumps(sys.argv[2:]))
""")
        for agent in ("codex", "claude"):
            self.script(agent, """
import json, os, sys
from pathlib import Path
agent = Path(sys.argv[0]).name
home = Path(os.environ["CODEX_HOME" if agent == "codex" else "CLAUDE_CONFIG_DIR"])
home.mkdir(parents=True, exist_ok=True)
args = sys.argv[1:]
if args in (["login"], ["auth","login"]) and (Path(os.environ["HOME"]) / "fail").exists():
    sys.exit(1)
if args == ["app-server"]:
    sys.exit()
if args == ["auth","status","--json"]:
    print('{"subscriptionType":"pro"}')
elif args == ["login","status"]:
    print("Logged in using ChatGPT")
else:
    (home / "call.json").write_text(json.dumps([args, os.environ.get("OPENAI_API_KEY")]))
""")

    def script(self, name, code):
        path = self.root / name
        path.write_text(f"#!{sys.executable}\n" + code)
        path.chmod(0o700)

    def cli(self, *args):
        return subprocess.check_output([sys.executable, str(BACKEND), *args], env=self.env)

    def run_terminal(self):
        launcher = self.root / "terminal"
        for _ in range(200):
            if launcher.exists() and launcher.stat().st_size:
                break
            time.sleep(0.01)
        args = json.loads(launcher.read_text())
        launcher.unlink()
        subprocess.run(args, env=self.env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, check=True)

    def test_login_rename_selection_and_resume_are_isolated(self):
        for agent in ("claude", "codex"):
            with self.subTest(agent=agent):
                self.cli("account-add", agent, "Travail d’Elom", "Sign-in failed")
                path, = (self.root / "data/bowl/accounts" / agent).iterdir()
                self.assertFalse((path / "ready").exists())
                self.run_terminal()
                self.assertTrue((path / "ready").exists())
                self.cli("account-rename", agent, path.name, "Travail")
                data = json.loads(self.cli("usage"))["agents"][agent]["accounts"]
                self.assertEqual([(a["id"], a["label"]) for a in data], [("default",""), (path.name,"Travail")])
                session = "12345678-1234-1234-1234-123456789012"
                self.cli("--profile", agent, path.name, "terminal", agent, str(self.root), session, "failed")
                self.run_terminal()
                args, key = json.loads((path / "home/call.json").read_text())
                self.assertEqual(args, ["resume" if agent == "codex" else "--resume", session])
                if agent == "codex":
                    self.assertIsNone(key)
                self.cli("terminal", agent, str(self.root), "", "failed")
                self.run_terminal()
                self.assertEqual(json.loads((self.root / ("." + agent) / "call.json").read_text())[0], [])

    def test_cancel_only_removes_unfinished_profiles(self):
        for agent in ("claude", "codex"):
            with self.subTest(agent=agent):
                parent = self.root / "data/bowl/accounts" / agent
                self.cli("account-add", agent, "Active", "failed")
                self.run_terminal()
                active, = parent.iterdir()
                self.cli("account-add", agent, "Unfinished", "failed")
                pending, = (p for p in parent.iterdir() if p != active)
                self.cli("account-cancel", agent, pending.name)
                self.cli("account-cancel", agent, pending.name)
                self.run_terminal()  # The queued sign-in must also stay cancelled.
                self.assertFalse(pending.exists())
                for profile in (active.name, "default"):
                    with self.assertRaises(subprocess.CalledProcessError):
                        self.cli("account-cancel", agent, profile)
                self.assertTrue((active / "ready").exists())
                self.assertEqual({a["id"] for a in json.loads(self.cli("usage"))["agents"][agent]["accounts"]},
                                 {"default", active.name})

    def test_cancelled_login_can_retry(self):
        (self.root / "fail").touch()
        self.cli("account-add", "codex", "Work", "failed")
        self.run_terminal()
        path, = (self.root / "data/bowl/accounts/codex").iterdir()
        self.assertFalse((path / "ready").exists())
        (self.root / "fail").unlink()
        self.cli("--profile", "codex", path.name, "account-login", "codex", "failed")
        self.run_terminal()
        self.assertTrue((path / "ready").exists())

    def test_opencode_reports_provider_cost_without_assigning_an_account(self):
        self.script("opencode", "")
        db_path = self.root / "data/opencode/opencode.db"
        db_path.parent.mkdir(parents=True)
        with sqlite3.connect(db_path) as db:
            db.execute("create table session_message(time_created integer, type text, data text)")
            db.execute("create table session_v2(id, directory, time_updated, parent_id, time_archived)")
            for provider in ("openai", "anthropic", "openai"):
                db.execute("insert into session_message values (?, 'assistant', ?)", (int(time.time()*1000),
                           json.dumps({"model":{"providerID":provider},"tokens":{"input":4},"cost":0.2})))
        data = json.loads(self.cli("usage"))["agents"]["opencode"]
        self.assertEqual(data["providers"]["openai"], {"tokens":8, "cost":0.4})
        self.assertEqual(data["providers"]["anthropic"]["tokens"], 4)
        self.assertEqual(data["days"][-1], 12)
