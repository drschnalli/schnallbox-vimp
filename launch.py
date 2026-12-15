"""Start a user-supplied VODKA checkout. Never interpret server strings as shell code."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

import catalog

EDITION = "VIMP"
REQUIRED = {"ViceHook.dll", "vimp.asi"}


def choose(args):
    require(len(args) == 3 and args[0] == "--join", "Ungültige Serverwahl.")
    row = catalog.select(catalog.catalog(), args[1], args[2])
    return row["version"], dict(VIMP_SERVER=row["id"], VIMP_VOICE="0",
                                VIMP_LOG_UPLOAD="0", VIMP_LOG_UPLOAD_PREVIOUS="0")


ROOT = Path.home() / "Library/Application Support/Schnallbox"
HOME = ROOT / EDITION
CONFIG = HOME / "config.json"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def win(path):
    return "Z:" + str(path.resolve()).replace("/", chr(92))


def path_for(cfg, key):
    path = Path(cfg[key]).expanduser()
    require(path.is_absolute() and path.exists(), "Pfad prüfen: " + key)
    return path


def verify_mods(folder, expected):
    require(set(expected) == REQUIRED, "Mod-Konfiguration prüfen.")
    actual = {p.relative_to(folder).as_posix() for p in folder.rglob("*")
              if p.suffix.lower() in (".dll", ".asi")}
    require(actual == REQUIRED, "Bitte ein separates Verzeichnis nur für die benötigten Mods wählen.")
    for name in REQUIRED:
        file = folder / name
        require(not file.is_symlink() and file.is_file(), "Mod-Datei prüfen: " + name)
        require(hashlib.sha256(file.read_bytes()).hexdigest() == expected[name],
                "Prüfsumme stimmt nicht: " + name)


def graphics():
    """Only accept the preset values exposed by the macOS UI."""
    def value(key, choices):
        item = os.environ.get("SCHNALLBOX_" + key, choices[0])
        if item not in choices:
            raise SystemExit("Grafikeinstellungen zurücksetzen: " + key)
        return item

    return value("CONSOLE", ("series-s", "series-x")), {
        "LARP_RESOLUTION": value("OUTPUT", ("1920x1080", "1280x720", "2560x1440")),
        "LARP_FRAME_GENERATION": value("FG", ("2x", "off")),
        "LARP_FRAME_RATE": value("RATE", ("30", "20", "40", "60")),
        "LARP_DISPLAY_MODE": value("DISPLAY", ("windowed", "borderless")),
        "LARP_UPSCALER_SCALE": "0.66666667",
    }


def prepare(cfg, args):
    version, extra = choose(args)
    require(version in cfg["profiles"], "Kein lokales Profil für " + version)
    profile = cfg["profiles"][version]
    mods = path_for(profile, "mods")
    verify_mods(mods, profile["sha256"])
    vodka = path_for(cfg, "vodka")
    wine = path_for(cfg, "wine")
    game = path_for(cfg, "game")
    starter = vodka / "tools/macos/vodka.sh"
    require(starter.is_file() and game.is_file() and os.access(wine, os.X_OK),
            "VODKA, Wine oder Spieldatei fehlt.")
    require((vodka / "target/x86_64-pc-windows-gnullvm/release/vodka.exe").is_file(),
            "VODKA-Release fehlt.")
    if "runner_sha256" in cfg or "script_sha256" in cfg:
        for key, path in (("runner_sha256", vodka / "target/x86_64-pc-windows-gnullvm/release/vodka.exe"),
                          ("script_sha256", starter)):
            require(hashlib.sha256(path.read_bytes()).hexdigest() == cfg.get(key),
                    "VODKA geändert. Quelle prüfen und unter Pfade erneut auswählen.")
    env = {k: os.environ[k] for k in ("PATH", "HOME", "USER", "TMPDIR", "LANG") if k in os.environ}
    for key in ("VODKA_GPTK_LIB", "VODKA_FXC"):
        if cfg.get(key):
            env[key] = str(path_for(cfg, key))
    env.update(WINE=str(wine), WINEPREFIX=str(HOME / "prefix"),
               LARP_MACOS_HOME=str(HOME / "runtime"), VODKA_SKIP_BUILD="1",
               LARP_DATA_DIR=win(HOME / "profile"), LARP_CACHE_DIR=win(HOME / "cache"),
               LARP_NO_MODS="0", LARP_MODS_DIR=win(mods), LARP_RESOLUTION="1920x1080",
               LARP_FRAME_RATE="30", LARP_FRAME_GENERATION="2x")
    env.update(extra)
    console, overrides = graphics()
    env.update(overrides)

    command = ["/bin/sh", str(starter), "run", "--console", console,
               str(game), "--execute", "--", "-skipToIIS"]
    return command, env, vodka


def main(args):
    os.umask(0o077)
    require(CONFIG.is_file(), "config.json fehlt. Einrichtung siehe README.")
    with CONFIG.open() as file:
        cfg = json.load(file)
    preview = args[:1] == ["--check"]
    command, env, cwd = prepare(cfg, args[1:] if preview else args)
    if preview:
        print("Konfiguration geprüft · kein Spielstart")
        return
    with (ROOT / "starting.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        busy = subprocess.run(["/usr/bin/pgrep", "-ix", "vodka.exe|gdk-run.exe|winmac.exe"],
                              stdout=subprocess.DEVNULL)
        require(busy.returncode == 1, "Spiel läuft bereits oder Status unbekannt.")
        for sub in ("profile", "cache", "runtime"):
            (HOME / sub).mkdir(exist_ok=True)
        with (HOME / "last-launch.log").open("wb") as log:
            proc = subprocess.Popen(["/usr/bin/lockf", "-t", "0", "-k",
                                     str(ROOT / "game.lock")] + command,
                                    cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                                    stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
            time.sleep(2)
            require(proc.poll() is None, "Start beendet. Lokale last-launch.log prüfen.")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except BlockingIOError:
        sys.exit("Ein Start läuft bereits.")
    except (OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError):
        sys.exit("Konfiguration, Dateien und Internetverbindung prüfen.")
