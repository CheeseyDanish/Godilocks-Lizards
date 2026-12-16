"""Rebuild everything generated and run every check, in one go. Run from anywhere:

    python tools/build.py              regenerate art and levels, then run all checks
    python tools/build.py --check      only run the checks (change nothing)
    python tools/build.py --play       ...and then open the game
    python tools/build.py --endless    ...and regenerate the endless puzzles too (several minutes)

Steps: draw the wild art and icons (wild_art.py), rebuild data/levels.json from the chapter plan
(chapters.py), the Python rule tests, the one-answer check for every level, and the Godot rule test,
level test and smoke test (each level played through the real play screen), plus the play-screen test
the agreement test (the game's rules give the same answers as the Python rules on 3,000 random
boards, some with caimans), and the leak test (everything played five times over; nothing may pile up). Godot runs with --verbose,
and any "leaked at exit" report from Godot fails the step too.

Before the game tests, every script is parsed on its own (godot --check-only, under a second each):
a script that doesn't compile makes a headless test hang until its time limit, so the build stops
there instead.

Godot is found from the GODOT environment variable, then the usual install folders, then PATH.
"""
import glob
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(ROOT, "tools")


def find_godot():
    env = os.environ.get("GODOT")
    if env and os.path.exists(env):
        return env
    home = os.path.expanduser("~")
    pats = [os.path.join(home, "Desktop", "Misc", "GameStuff", "Godot", "Godot_v4.*_console.exe"),
            os.path.join(home, "Desktop", "Misc", "GameStuff", "Godot", "Godot_v4.*.exe")]
    for pat in pats:
        hits = sorted(glob.glob(pat), reverse=True)
        if hits:
            return hits[0]
    return shutil.which("godot") or shutil.which("godot4")


def run(name, cmd, timeout=600):
    print("==", name)
    try:
        p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        print("   TIMED OUT after %ds" % timeout)
        return False
    out = (p.stdout + p.stderr).strip().splitlines()
    bad = [l for l in out if "FAIL" in l or "SCRIPT ERROR" in l or "Traceback" in l or "leaked at exit" in l
           or l.startswith("Leaked instance")]
    for l in bad[:15]:
        print("  ", l)
    summary = [l for l in out if "failed" in l or "endless" in l or "levels" in l or "wrote" in l or "chapters" in l or "differ" in l]
    last = summary[-1] if summary else (out[-1] if out else "(no output)")
    print("  ", last.strip(), "" if p.returncode == 0 else "   <- exit %d" % p.returncode)
    return p.returncode == 0 and not any("SCRIPT ERROR" in l or "leaked at exit" in l for l in out)


def parse_check(godot):
    """Parse every GDScript file on its own; print the ones that don't compile. True when all do."""
    print("== godot parse check")
    bad = []
    files = sorted(glob.glob(os.path.join(ROOT, "scripts", "*.gd")) + glob.glob(os.path.join(ROOT, "tests", "*.gd")))
    for f in files:
        res = "res://" + os.path.relpath(f, ROOT).replace(os.sep, "/")
        p = subprocess.run([godot, "--headless", "--path", ROOT, "--check-only", "-s", res], cwd=ROOT,
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
        # check-only mode doesn't load the autoloads (Art, Store, Sfx), so names that refer to them come up
        # as compile errors; only parse errors (syntax, types) count here
        errs = [l for l in (p.stdout + p.stderr).splitlines() if "Parse Error" in l]
        if errs:
            bad.append(res)
            for l in errs[:3]:
                print("  ", res, l.strip())
    print("   %d scripts, %d don't compile" % (len(files), len(bad)))
    return not bad


def main():
    check_only = "--check" in sys.argv
    parsed = {}
    py = sys.executable
    steps = []
    if not check_only:
        steps += [("draw wild art and icons", [py, os.path.join(TOOLS, "wild_art.py")]),
                  ("rebuild levels from the chapter plan", [py, os.path.join(TOOLS, "chapters.py")])]
        if "--endless" in sys.argv:
            steps.append(("regenerate the endless puzzles (slow)", [py, os.path.join(TOOLS, "endless.py")]))
    steps += [("python rule tests", [py, os.path.join(TOOLS, "test_rules.py")]),
              ("every level has one answer", [py, os.path.join(TOOLS, "levelgen.py"), "check"]),
              ("every endless puzzle has one answer", [py, os.path.join(TOOLS, "endless.py"), "check"])]
    steps.append(("random boards for the agreement check", [py, os.path.join(TOOLS, "agree.py")]))
    godot = find_godot()
    if godot:
        for t in ["rules_test", "agree_test", "run_tests", "play_test", "smoke_test", "leak_test"]:
            steps.append(("godot " + t, [godot, "--headless", "--verbose", "--path", ROOT, "-s", "res://tests/%s.gd" % t]))
    else:
        print("!! Godot not found: set GODOT to the Godot 4 console exe to run the game tests")
    failed = []
    for name, cmd in steps:
        if name.startswith("godot ") and "ok" not in parsed:
            parsed["ok"] = parse_check(godot)
            if not parsed["ok"]:
                failed.append("godot parse check")
        if name.startswith("godot ") and "godot parse check" in failed:
            print("==", name, "\n   skipped: a script doesn't compile")
            failed.append(name)
            continue
        if not run(name, cmd):
            failed.append(name)
    print()
    if failed:
        print("FAILED:", ", ".join(failed))
        sys.exit(1)
    print("All %d steps passed." % len(steps))
    if "--play" in sys.argv and godot:
        subprocess.Popen([godot.replace("_console", ""), "--path", ROOT], cwd=ROOT)


if __name__ == "__main__":
    main()
