"""Bowl-managed CLI homes. The default profile always uses the user's existing CLI home."""
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import uuid

ROOT = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "bowl/accounts"
PROVIDERS = ("claude", "codex")


def profile_dir(agent, profile):
    if agent not in PROVIDERS or not re.fullmatch(r"[0-9a-f]{32}", profile):
        raise ValueError("invalid")
    return ROOT / agent / profile


def label(name):
    name = name.strip()
    if not name or len(name) > 64 or not name.isprintable():
        raise ValueError("name")
    return name


def create(agent, name):
    name = label(name)
    profile = uuid.uuid4().hex
    path = profile_dir(agent, profile)
    path.mkdir(mode=0o700, parents=True)
    home = path / "home"
    home.mkdir(mode=0o700)
    if agent == "codex":
        (home / "config.toml").write_text('cli_auth_credentials_store = "file"\n')
    rename(agent, profile, name)
    return profile


def rename(agent, profile, name):
    path = profile_dir(agent, profile)
    name = label(name)
    temp = path / (uuid.uuid4().hex + ".tmp")
    temp.write_text(json.dumps(name))
    temp.replace(path / "name.json")


@contextmanager
def profile_change(path):
    # Serialize cancellation with the terminal finishing sign-in.
    directory = os.open(path.parent, os.O_DIRECTORY)
    try:
        fcntl.flock(directory, fcntl.LOCK_EX)
        yield
    finally:
        os.close(directory)


def finish_login(agent, profile):
    path = profile_dir(agent, profile)
    with profile_change(path):
        if not (path / "name.json").is_file():
            return False
        (path / "ready").touch(mode=0o600)
        return True


def cancel(agent, profile):
    path = profile_dir(agent, profile)
    with profile_change(path):
        if (path / "ready").exists():
            raise ValueError("already signed in")
        if not (path / "name.json").is_file():
            return
        discarded = path.with_name(".cancelled-" + uuid.uuid4().hex)
        path.rename(discarded)
    shutil.rmtree(discarded)


def accounts(agent):
    parent = ROOT / agent
    if not parent.is_dir():
        return []
    result = []
    for path in sorted(parent.iterdir()):
        try:
            name = label(json.loads((path / "name.json").read_text()))
            profile_dir(agent, path.name)
        except (OSError, TypeError, ValueError, AttributeError):
            continue
        result.append({"id": path.name, "label": name, "pending": not (path / "ready").exists()})
    return sorted(result, key=lambda row: row["label"].casefold())
