"""Makes sound for the test in the simulator: short files in AAC, FLAC and Apple Lossless, and sound.m3u8 with pieces like YouTube's (AAC in ADTS frames
behind an ID3 tag with the time). Needs macOS's afconvert."""
import math, os, struct, subprocess, sys, wave

folder = sys.argv[1]
os.makedirs(folder, exist_ok=True)
RATE = 44100


def tone(name, seconds):
    with wave.open(name, "wb") as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(RATE)
        values = (int(6000 * math.sin(2 * math.pi * 440 * i / RATE)) for i in range(RATE * seconds))
        file.writeframes(b"".join(struct.pack("<hh", value, value) for value in values))


def convert(source, target, kind, codec="aac"):
    rate = ["-b", "128000"] if codec == "aac" else []
    subprocess.run(["afconvert", "-f", kind, "-d", codec, *rate, source, target], check=True)


wav = os.path.join(folder, "tone.wav")
tone(wav, 3)
convert(wav, os.path.join(folder, "short.m4a"), "m4af")
convert(wav, os.path.join(folder, "short-flac.flac"), "flac", "flac")
convert(wav, os.path.join(folder, "short-alac.m4a"), "m4af", "alac")
tone(wav, 20)
adts = os.path.join(folder, "tone.aac")
convert(wav, adts, "adts")

data = open(adts, "rb").read()
frames, at = [], 0
while at < len(data):
    length = (data[at + 3] & 3) << 11 | data[at + 4] << 3 | data[at + 5] >> 5
    frames.append(data[at:at + length])
    at += length

IN_PIECE = 215  # About five seconds.
lines = ["#EXTM3U", "#EXT-X-VERSION:3", "#EXT-X-TARGETDURATION:5", "#EXT-X-PLAYLIST-TYPE:VOD"]
for number, start in enumerate(range(0, len(frames), IN_PIECE)):
    piece = frames[start:start + IN_PIECE]
    private = b"com.apple.streaming.transportStreamTimestamp\0" + struct.pack(">Q", int(start * 1024 / RATE * 90000))
    tag = b"PRIV" + struct.pack(">I", len(private)) + b"\0\0" + private
    header = b"ID3\x04\0\0" + bytes([0, 0, len(tag) >> 7, len(tag) & 127])
    open(os.path.join(folder, f"{number}.aac"), "wb").write(header + tag + b"".join(piece))
    lines += [f"#EXTINF:{len(piece) * 1024 / RATE:.5f},", f"{number}.aac"]
open(os.path.join(folder, "sound.m3u8"), "w").write("\n".join(lines + ["#EXT-X-ENDLIST", ""]))


# A search on YouTube Music in two parts, for a server that stands for YouTube.
import json


def song(number):
    def column(text):
        return {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": text}]}}}
    return {"musicResponsiveListItemRenderer": {"flexColumns": [column(f"Found {number}"), column("Ann")], "playlistItemData": {"videoId": f"found{number:06}"}}}


def page(name, numbers, more):
    shelf = {"contents": [song(number) for number in numbers]}
    if more:
        shelf["continuations"] = [{"nextContinuationData": {"continuation": more}}]
    json.dump({"musicShelfRenderer": shelf}, open(os.path.join(folder, name), "w"))


page("page1.json", range(1, 6), "more")
page("page2.json", range(6, 26), None)
