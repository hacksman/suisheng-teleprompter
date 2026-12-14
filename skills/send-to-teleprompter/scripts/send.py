#!/usr/bin/env python3
"""Send one file or stdin to the installed local app, and verify its receipt.

SUISHENG_APP overrides the app path. SUISHENG_HOME overrides the folder that
--latest-srt searches; --latest-script searches its 选题 subfolder.
"""
import argparse
import os
import plistlib
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

APP = Path(os.environ.get("SUISHENG_APP", "/Applications/随声提词.app")).expanduser()
HOME = Path(os.environ.get("SUISHENG_HOME", "~/Documents/口播")).expanduser()
BUNDLE = "local.koubo.SuiShengCue"
EXTENSIONS = {".txt", ".md", ".markdown", ".srt", ".vtt"}


def latest(folder, formats, keyword=""):
    if not folder.is_dir():
        raise SystemExit(f"找不到文件夹 {folder}，可以用 SUISHENG_HOME 指定口播文件夹。")
    candidates = [x for x in folder.iterdir() if x.is_file() and not x.name.startswith(".")
                  and keyword in x.stem and x.suffix.lower() in formats]
    if not candidates:
        raise SystemExit(f"找不到符合条件的文件，请检查 {folder}")
    return max(candidates, key=lambda x: (x.stat().st_mtime_ns, x.name))


def deliver(data, title, suffix):
    if not APP.is_dir():
        raise SystemExit(f"未找到 {APP}")
    if len(data) > 1_000_000 or not data.decode("utf-8-sig").strip():
        raise SystemExit("内容为空或大于 1 MB，未发送。")
    name = re.sub(r'[/\\:\x00-\x1f]', " ", title).strip(". ")[:56] or "对话口播稿"
    with tempfile.TemporaryDirectory(prefix="suisheng-") as tmp:
        target = Path(tmp) / (name + suffix)
        target.write_bytes(data)
        subprocess.run(["/usr/bin/open", "-a", str(APP), str(target)], check=True, timeout=15)
        until = time.monotonic() + 15
        while time.monotonic() < until:
            reply = subprocess.run(["/usr/bin/defaults", "export", BUNDLE, "-"],
                                   stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=3)
            if reply.returncode == 0:
                receipt = plistlib.loads(reply.stdout).get("cueReceipt", {})
                if receipt.get("id") == Path(tmp).name:
                    if receipt.get("error"):
                        raise SystemExit(receipt["error"])
                    print(f"随声提词已接收《{receipt['title']}》，共 {receipt['lines']} 行，约 {receipt['units']} 字。")
                    return
            time.sleep(0.2)
        raise SystemExit("没有收到本次换稿的回执，无法确认是否已导入。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sources = parser.add_mutually_exclusive_group(required=True)
    sources.add_argument("--file", type=Path)
    sources.add_argument("--stdin", action="store_true")
    sources.add_argument("--latest-srt", action="store_true")
    sources.add_argument("--latest-script", action="store_true")
    parser.add_argument("--title")
    args = parser.parse_args()
    if args.stdin:
        deliver(sys.stdin.buffer.read(1_000_001), args.title or "对话口播稿", ".txt")
        return
    source = args.file
    if args.latest_srt:
        source = latest(HOME, {".srt", ".vtt"})
    elif args.latest_script:
        source = latest(HOME / "选题", {".md", ".txt"}, "口播稿")
    source = source.expanduser()
    if not source.is_file() or source.suffix.lower() not in EXTENSIONS:
        raise SystemExit("请选择一个 Markdown、TXT、SRT 或 VTT 文件。")
    with source.open("rb") as stream:
        data = stream.read(1_000_001)
    deliver(data, args.title or source.stem, source.suffix.lower())


if __name__ == "__main__":
    try:
        main()
    except (OSError, UnicodeError, subprocess.SubprocessError, plistlib.InvalidFileException) as exc:
        raise SystemExit(f"未能确认送稿成功。{exc}")
