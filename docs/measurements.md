# Measurements

Part of the [README](../README.md). What was measured to decide grain, interpolation, the RIFE model, HDR and the encoder.

## Is it worth it? Grain, interpolation and VMAF, measured

Grain (`-g`) and interpolation both cost time and resources, so each is used only when it pays off. These measurements (Nov 2026, rig2) decide it:

**Night on Earth** (1080p, whole film, 4 versions; VMAF against the source, cropped the same way; interpolated files compared on every 2nd frame):

| Version | Size | VMAF mean / min |
|---|---|---|
| AV1, no grain | 4.64 GB | 93.45 / 69.8 |
| AV1, grain (`-g`) | 3.51 GB (−24 %) | 92.01 / 67.7 |
| RIFE 48 fps, no grain | 5.20 GB (+12 %) | 91.80 / 63.3 |
| RIFE 48 fps, grain | 4.02 GB | 90.90 / 66.8 |

**Ghost Dog** (4K HDR10, 3 one-minute clips cut at closed-GOP split points, the script's encode settings, `vmaf_4k` model):

| Clip (start) | No grain: size / encode / VMAF | Grain: size / encode / VMAF |
|---|---|---|
| 1301 s | 66.3 MB / 98 s / 94.48 | 52.5 MB (−21 %) / 199 s / 93.70 |
| 2593 s | 83.3 MB / 105 s / 92.44 | 63.0 MB (−24 %) / 174 s / 91.40 |
| 5225 s | 86.6 MB / 105 s / 93.46 | 68.9 MB (−20 %) / 178 s / 92.36 |
| total | 236 MB / 308 s | 184 MB (−22 %) / 551 s (1.8×) |

What it means:
- **Grain (`-g`): worth it for grainy films.** About a fifth to a quarter smaller in both films, for 1.8× the encode time. VMAF drops by about 1 point, which is expected: synthesized grain looks right but is not the same pixels as the source's grain (see the note above), so judge it by eye, not by VMAF.
- **Interpolation: only when it is worth it.** On Night on Earth it made the file bigger (+12 %) and even its original frames scored lower. Use it for content which gains from smoother motion (e.g. Blade Runner 2099, fast camera pans), not by default.
- **VMAF (`-Q`) is cheap with interpolation.** On Blade Runner 2099 S1E1 (RIFE 48 fps, 4K) the parts with VMAF took 460 s against 418 s without, about 10 % (different parts, so ±5 %), because VMAF runs in the background alongside the next part.
- **Newer RIFE models: not worth it (yet).** Measured on 3 Dec on five fast-motion moments of Blade Runner 2099 S1E1 (4K HDR10, the worst after the scene cut fix). Every second real frame was dropped, each model recreated it, and the result was compared with the real frame (PSNR, 52 frames, cuts skipped): a harder task than the real 2x (twice the motion), with a true answer.

  | Model | PSNR mean | vs `rife-v4.6` | 10 hardest frames | Notes |
  |---|---|---|---|---|
  | `rife-v4.6` (used) | 33.24 dB | — | — | stable |
  | `rife-v4.18` | 33.12 dB | −0.12 dB | +0.65 dB | |
  | `rife-v4.25` | 33.07 dB | −0.17 dB | +0.19 dB | |
  | `rife-v4.25-heavy` | 32.83 dB | −0.41 dB | +0.13 dB | ~15 % slower |
  | `rife-v4.26` | 33.20 dB | −0.05 dB | +0.51 dB | |
  | `rife-v4.26-large` | 33.10 dB | −0.14 dB | +0.48 dB | ~15 % slower |
  | `rife-v4.22` | — | — | — | hung the GPU (RX 580) even alone |

  All within ±0.5 dB, below what the eye sees; better on some frames, worse on more. The newer models also need a third-party build (the TNTwise fork of rife-ncnn-vulkan, built from its 20250613 tag; its newest commit does not compile its shaders with the new ncnn), and run in parallel on the four RX 580 cards they made the driver reset the GPUs repeatedly (`rife-v4.6` never did). The `rife-v4.6` ensemble model gave the same frames as `rife-v4.6`, 1.5× slower. So `rife-v4.6` stays; the visible "stairs" were the scene cuts (Done item 53), not the model.

## Why HandBrake and not ffmpeg for the final encode (measured 29 Nov and 4 Dec)

ffmpeg uses the same SVT-AV1 library and would make the scripts simpler. It was measured before switching, and HandBrake stays because ffmpeg loses **HDR10+** (dynamic, scene-by-scene HDR metadata, common in 4K web releases):

| Encoder | HDR10 (static) | HDR10+ | Dolby Vision |
|---|---|---|---|
| HandBrake AV1 (`svt_av1_10bit`, default) | yes | yes | no |
| HandBrake x265 (`-c x265`) | yes | yes | no |
| ffmpeg 8.1 `libsvtav1` / `libx265` | yes | no | no |

- Without HDR10+ in the source (Ghost Dog, 4K HDR10) ffmpeg's AV1 video was bit-identical to HandBrake's (`-c:v libsvtav1 -pix_fmt yuv420p10le -crf 22 -preset 5 -svtav1-params tune=0:enable-overlays=0:aq-mode=2`). With HDR10+ (Blade Runner 2099 S1E1, a 3 s clip) only HandBrake's AV1 and x265 kept it.
- ffmpeg's source (December 2026): `libsvtav1` and `libx265` pass no HDR10+; only `libaom` does, which is many times slower. The development version adds Dolby Vision to `libsvtav1`.
- The crop scan could be done with ffmpeg `cropdetect` (30 frames, the most common value per side, rounded up to even): the same crop as HandBrake on 42 of 47 movies, the rest one 2-pixel line at an edge.
- Checked again on 12 Dec after the Fedora 45 upgrade (ffmpeg 9.0.3, SVT-AV1 3.1.2, x265 4.3): unchanged. ffmpeg still drops HDR10+ with both `libsvtav1` and `libx265`; HandBrake (the same 2024 build) still runs and keeps it.
- Check again when ffmpeg passes HDR10+ to SVT-AV1.

## HDR kept or tone mapped, and grain (Ballerina, 12-14 Dec 2026)

Ballerina (4K HDR10, 23.976 → 47.952 fps, RIFE, `-E`), short clips watched on an OLED TV with HDR on, in a dark room. Grain is the fine-detail standard deviation in a flat background (the azure sky), in 10-bit codes:

| Version | Grain | Verdict (the user) |
|---|---|---|
| original (source) | 3.0 | grain "far too much" |
| HDR kept (`-T` then, the default since 15 Dec) | 0.5 | best: "darker when it is darker", more intense colours; night scene at 2:39 "FAR better"; no banding |
| HDR kept, film grain synthesis (`-g`) | 2.7 | correct HDR10; grain restored almost fully, not wanted |
| tone mapped to SDR (`-t` now) | 3.5 | "a bit washed out" |
| old tone-mapped run (`Ballerina_old_way`) | — | "really looks washed out" next to HDR kept |

What it means:
- **The final AV1 encode removes the grain, not RIFE.** The same 0.4 without interpolation (`-N none`, HDR); in PQ the grain is only ~3 codes, too small for the encoder to keep, while tone mapping lifts it to ~8 codes, so the SDR output keeps more.
- **HDR kept is the default since 15 Dec**, after the colour fixes (BT.601 vs BT.709 matrix, HDR10 tags). Tone mapping (`-t`) is for SDR screens.
- **`-g` restores the grain** when it is wanted; for Ballerina it was not.
- Sizes, run times and VMAF of all 21 test runs (12–14 Dec): [Ballerina test runs](ballerina_tests_2026-12.md).
