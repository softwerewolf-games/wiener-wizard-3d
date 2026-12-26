#!/usr/bin/env python3
"""Generate candidate sound effects and music with ElevenLabs.

Needs the SDK (pip install elevenlabs, in a virtualenv such as .venv) and ELEVENLABS_API_KEY, taken from the
environment or the ignored .env at the repo root. Takes and a page to audition them go in
artifacts/sounds, which stays out of Git and out of the game. Existing takes are kept, so
a rerun only pays for missing ones. Pass --force to replace them. Music costs more, so it
is only generated when named, one take at a time by default.

    python3 tools/build_sounds.py [cue ...] [--takes N] [--force]
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
from html import escape
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "artifacts" / "sounds"
WORKERS = 3  # Stay under the API's concurrent request limit.
MODEL = "eleven_text_to_sound_v3"
STYLE = ("Chunky, cartoonish arcade video game sound effect. Single isolated one-shot, "
         "starts immediately, dry, no music, no voice, no background ambience.")
# Cue: seconds, prompt influence, description. Cue names match NOTES in ui/arcade.gd.
CUES = {
    "jump": (0.6, 0.6, "Springy rubbery boing with a squishy sausage squeak, rising in pitch"),
    "dash": (0.7, 0.6, "Fast greasy whoosh with a short hot-pan sizzle trailing off"),
    # Directions for the "cast" cue. The game uses a mix of sizzle and splat takes.
    "cast_pop": (0.5, 0.6, "Punchy cork-like pop launching a sausage from a toy cannon, round "
                           "and hollow with a quick puff of air"),
    "cast_sizzle": (0.5, 0.6, "Small fireball igniting and launching, a warm fwoosh with a brief "
                              "hot-grill sizzle"),
    "cast_zap": (0.5, 0.6, "Classic wizard spell zap, a fast playful downward pitch swoop, warm "
                           "retro synth tone with a soft punch at the start"),
    "cast_splat": (0.5, 0.6, "Quick gooey ketchup splat flung from a wand, a short elastic flick "
                             "then a juicy slap"),
    "pickup": (0.5, 0.6, "Light juicy pop with a tiny bright magical chime, pleasant when repeated"),
    "boss": (2.5, 0.5, "Huge ominous meaty slam, deep rumble and a roaring grill flare, "
                       "a giant monster arriving"),
}
MUSIC_MODEL = "music_v2_5"
MUSIC_STYLE = ("Instrumental background music for a fast arcade survival game. Starts at full "
               "energy with no intro, steady tempo throughout, no ending or fade-out, punchy "
               "but leaves room for sound effects.")
# Track: seconds, description.
MUSIC = {
    "music_calliope": (30, "Carnival heavy metal at 170 BPM in a minor key. Steam calliope and "
                           "fairground organ play a mischievous circus melody over chugging "
                           "palm-muted guitars, galloping bass and double-kick drums"),
    "music_oompah": (30, "Oompah festival metal at 140 BPM. Tuba, accordion and brass band trade "
                         "riffs with crunchy distorted guitars and big stomping drums, rowdy "
                         "beer-tent party energy"),
    "music_midnight": (30, "Sinister midnight carnival metal at 120 BPM. Heavy down-tuned groove "
                           "riffs in a lurching waltz time, creepy music box, detuned carousel "
                           "organ and tolling bells"),
}


def load_key():
    env = ROOT / ".env"
    if not os.environ.get("ELEVENLABS_API_KEY") and env.exists():
        for line in env.read_text().splitlines():
            name, _, value = line.strip().partition("=")
            if name.replace("export ", "").strip() == "ELEVENLABS_API_KEY":
                os.environ["ELEVENLABS_API_KEY"] = value.strip().strip("\"'")
    if not os.environ.get("ELEVENLABS_API_KEY"):
        raise SystemExit("ELEVENLABS_API_KEY is not set and .env does not provide it")


def write_page():
    rows = []
    for cue, (*_, text) in {**MUSIC, **CUES}.items():
        takes = sorted(OUT.glob(f"{cue}-*.mp3"))
        if takes:
            players = "".join(f'<p>{t.stem} <audio controls preload="auto" src="{t.name}"></audio></p>'
                              for t in takes)
            rows.append(f"<h2>{cue}</h2><p>{escape(text)}</p>{players}")
    page = OUT / "index.html"
    page.write_text('<!doctype html><meta charset="utf-8">'
                    '<meta name="viewport" content="width=device-width">'
                    '<title>Sound takes</title>'
                    '<body style="font:16px system-ui;max-width:42rem;margin:2rem auto;padding:0 1rem">'
                    + "".join(rows))
    return page


def main():
    parser = argparse.ArgumentParser(description="Generate candidate sound effects")
    parser.add_argument("cues", nargs="*", metavar="cue", help=", ".join([*CUES, *MUSIC]))
    parser.add_argument("--takes", type=int, help="default 3, or 1 for music")
    parser.add_argument("--force", action="store_true", help="replace existing takes")
    args = parser.parse_args()
    unknown = set(args.cues) - set(CUES) - set(MUSIC)
    if unknown:
        parser.error("unknown cue: " + ", ".join(sorted(unknown)))
    load_key()
    from elevenlabs import ElevenLabs
    client = ElevenLabs()
    OUT.mkdir(parents=True, exist_ok=True)
    def generate(job):
        cue, path = job
        if cue in MUSIC:
            seconds, text = MUSIC[cue]
            audio = b"".join(client.music.compose(
                prompt=f"{text}. {MUSIC_STYLE}", model_id=MUSIC_MODEL,
                music_length_ms=seconds * 1000, force_instrumental=True))
        else:
            seconds, influence, text = CUES[cue]
            audio = b"".join(client.text_to_sound_effects.convert(
                text=f"{text}. {STYLE}", model_id=MODEL, duration_seconds=seconds,
                prompt_influence=influence, output_format="mp3_44100_128"))
        path.write_bytes(audio)
        print(path.relative_to(ROOT), len(audio), "bytes", flush=True)

    jobs = [(cue, OUT / f"{cue}-{take}.mp3") for cue in dict.fromkeys(args.cues or CUES)
            for take in range(1, (args.takes or (1 if cue in MUSIC else 3)) + 1)]
    with ThreadPoolExecutor(WORKERS) as pool:
        list(pool.map(generate, [j for j in jobs if args.force or not j[1].exists()]))
    print("Listen:", write_page())


if __name__ == "__main__":
    main()
