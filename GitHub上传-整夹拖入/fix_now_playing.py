#!/usr/bin/env python3
"""Restore the previous-track button on the lock screen and in Control Center.

Run after patch_ios15.py, on the same tree:

    python3 fix_now_playing.py upstream

Why: Coda enables `MPRemoteCommandCenter.likeCommand` ("喜欢"). On iOS 15 the
system shows that command in the slot where "上一首" belongs, so the lock
screen and the pull-down Now Playing widget show a heart instead of the
previous-track button (pause and next are still there).

The like command is disabled and its target removed, and previous/next are
enabled explicitly. Liking stays available inside the app; nothing else about
the system transport (play, pause, next, seek) changes.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "upstream")
FILE = ROOT / "Sources" / "Coda" / "Core" / "Player" / "NowPlayingManager.swift"

NEW = '''        // The like command takes the previous-track slot on iOS 15's lock screen and
        // in the pull-down Now Playing widget, so "上一首" disappears behind a heart.
        // Keep the system transport buttons and leave liking to the app's own UI.
        center.likeCommand.isEnabled = false
        center.likeCommand.removeTarget(nil)
        center.previousTrackCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
'''

PATTERN = re.compile(
    r"        // Like feedback[^\n]*\n"
    r"        center\.likeCommand\.isEnabled = true\n"
    r"        center\.likeCommand\.localizedTitle = [^\n]*\n"
    r"        center\.likeCommand\.localizedShortTitle = [^\n]*\n"
    r"        center\.likeCommand\.addTarget \{ \[weak player\] _ in\n"
    r"(?:.*\n)*?"
    r"        \}\n"
)

text = FILE.read_text(encoding="utf-8")
if "center.likeCommand.isEnabled = false" in text:
    print(f"already patched {FILE.relative_to(ROOT)}")
    sys.exit(0)

match = PATTERN.search(text)
if not match:
    raise SystemExit(f"like command block not found in {FILE.relative_to(ROOT)}")

FILE.write_text(text[:match.start()] + NEW + text[match.end():], encoding="utf-8")
print(f"patched {FILE.relative_to(ROOT)}")
print("fix_now_playing: done")
