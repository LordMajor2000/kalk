"""Hangkeverés: narráció a timeline.json szerint, alatta a zene (narráció alatt lehalkítva), -14 LUFS.
Futtatás a marketing mappából:  .venv/bin/python video/mix.py
"""
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent
plan = json.loads((ROOT / "timeline.json").read_text())
total = plan["total"]
voice = plan["voice"]

inputs = ["-i", str(ROOT / "build" / "video_nohang.mp4"), "-i", str(ROOT / "hang" / "zene.mp3")]
for v in voice:
    inputs += ["-i", str(ROOT / "hang" / v["file"])]

parts = []
labels = []
for i, v in enumerate(voice):
    ms = int(v["at"] * 1000)
    parts.append(f"[{i + 2}:a]aresample=48000,volume=1.6,adelay={ms}|{ms}[v{i}]")
    labels.append(f"[v{i}]")
parts.append(f"{''.join(labels)}amix=inputs={len(voice)}:normalize=0,apad,atrim=0:{total}[vo]")
parts.append("[vo]asplit=2[vo1][vo2]")
parts.append(f"[1:a]aresample=48000,atrim=0:{total},afade=t=in:st=0:d=1.2,afade=t=out:st={total - 2.5}:d=2.5,volume=0.55[mus]")
parts.append("[mus][vo1]sidechaincompress=threshold=0.04:ratio=6:attack=40:release=500[duck]")
parts.append("[duck][vo2]amix=inputs=2:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=9[aout]")

out = ROOT / "build" / "KALK-reklam-9x16.mp4"
cmd = ["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", ";".join(parts),
       "-map", "0:v", "-map", "[aout]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest",
       "-movflags", "+faststart", str(out)]
subprocess.run(cmd, check=True)
print("kész:", out)
