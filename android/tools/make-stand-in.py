"""Makes what a server needs to stand for YouTube in the emulator: page.json, a reply with two songs, and sound.m3u8 with pieces like YouTube's
(AAC in ADTS frames behind an ID3 tag with the time). Needs ffmpeg."""
import json, os, struct, subprocess, sys

folder = sys.argv[1]
os.makedirs(folder, exist_ok=True)
RATE = 44100


def song(video, title, artist):
    def column(*texts):
        return {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": text} for text in texts]}}}
    return {"musicResponsiveListItemRenderer": {"flexColumns": [column(title), column(artist, " \u2022 ", "0:20")], "playlistItemData": {"videoId": video}}}


songs = [song("standinone1", "Stream One", "Ann"), song("standintwo2", "Stream Two", "Bob")]
json.dump({"contents": {"musicShelfRenderer": {"contents": songs}}}, open(os.path.join(folder, "page.json"), "w"))

adts = os.path.join(folder, "tone.aac")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"sine=440:sample_rate={RATE}:duration=20", "-ac", "2", "-c:a", "aac", "-b:a", "128k", "-f", "adts", adts], check=True)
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
