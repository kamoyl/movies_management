# Ballerina test runs (12–14 Dec 2026)

The user's test runs of `interpolation_nncn` on one minute of Ballerina, every option combination of the time, run twice: on 12–13 Dec (before the colour matrix fix) and on 14 Dec (after it). What the picture looked like is in [Measurements: HDR kept or tone mapped, and grain](measurements.md#hdr-kept-or-tone-mapped-and-grain-ballerina-12-14-dec-2026); this page is the numbers: run time, VMAF and size.

## Source

| | |
|---|---|
| Film | Ballerina (2025), UHD Blu-ray remux |
| Clip | `Ballerina_orig_24min.mkv`: 59.8 s from minute 24, 1434 frames, 640.6 MB (all audio and subtitle tracks kept) |
| Video | HEVC 3840x2160 (3840x1608 after crop), 23.976 fps, 10-bit, 80.3 Mb/s |
| HDR | Dolby Vision profile 7.6 (BL+EL+RPU) + HDR10+ (SMPTE ST 2094-40); BT.2020, PQ; mastering display P3, 0.0001–1000 cd/m², MaxCLL 997 cd/m² |
| Audio | TrueHD Atmos 7.1, AC-3 5.1, copied unchanged into every output |

## Software

| | 12–13 Dec | 14 Dec |
|---|---|---|
| Scripts (commit) | `fad11dd` (12 Dec 21:09) | `ae3faee` (13 Dec 21:42), with the colour matrix fix `6050f69` |
| HandBrake | 1.11.2-3.fc45 (RPM Fusion) | same |
| SVT-AV1 | 3.1.2 (Fedora `svt-av1-libs`) | same |
| x265 | 4.2+3 (as written in the stream) | same |
| ffmpeg | 9.0.3 | same |
| RIFE | `rife-ncnn-vulkan` (binary of Apr 2023), model `rife-v4.6`, 2 GPUs | same |
| mkvmerge | 104.0 | same |
| System | rig2, Fedora 45 | same |

## Runs

Legend:
- **HDR**: X = HDR kept (then `-T`, the default since 15 Dec); empty = tone mapped to SDR BT.709 (then the default, `-t` since 15 Dec).
- **-N none**: X = no interpolation, the source goes straight to the final encode (23.976 fps); empty = RIFE to 47.952 fps.
- **-g**: X = grain profile (AV1 film grain synthesis).
- **x265**: X = `-c x265` (x265 10-bit, quality 18); empty = SVT-AV1 10-bit, quality 22, preset 5.
- Every run used `-E -Q`. **Run** = the whole run, **Encode** = the final encode only (from the run's `statistics.txt`).
- **VMAF**: mean, `vmaf_4k_v0.6.1`, the encoded part against the source chunk, only the original frames (see `-Q` in [interpolation_nncn](interpolation_nncn.md)). Tone-mapped runs are compared with a tone-mapped reference and HDR runs as HDR ("a guide only"), so compare scores **within** a group, not across.
- **Video** = video bitrate; **Size** = the whole file, including the ~40 MB of audio and subtitles.
- Output files: `/media/ready/old_tests` (12–13 Dec) and `/media/ready/new_test` (14 Dec), named `Ballerina_<hdr2sdr|no-hdr2sdr|no-interpolation>_interpolation[_grain|_x265]_24min.mkv`.

| # | Started | HDR | -N none | -g | x265 | Run | Encode | VMAF | Video [kb/s] | Size [MB] |
|---|---|:-:|:-:|:-:|:-:|--:|--:|--:|--:|--:|
| 1 | 13 Dec 00:09 | X | | | | 13:08 | 2:33 | 94.04 | 4168 | 70.95 |
| 2 | 13 Dec 00:30 | | | | | 10:53 | 2:32 | 95.43 | 7403 | 95.14 |
| 3 | 13 Dec 00:43 | X | X | | | 2:03 | 1:06 | 94.12 | 2853 | 61.12 |
| 4 | 13 Dec 00:53 | | | X | | 13:26 | 5:02 | 94.95 | 6113 | 85.49 |
| 5 | 13 Dec 09:20 | X | X | X | | 2:49 | 1:51 | 93.73 | 2377 | 57.55 |
| 6 | 13 Dec 09:40 | X | | X | | 14:53 | 5:02 | 93.34 | 3265 | 64.21 |
| 7 | 13 Dec 10:01 | X | | | X | 14:36 | 4:42 | 93.66 | 7377 | 94.95 |
| 8 | 13 Dec 10:16 | | | | X | 13:05 | 4:52 | 94.63 | 10625 | 119.24 |
| 9 | 13 Dec 10:29 | X | X | | X | 3:54 | 2:56 | 94.17 | 5977 | 84.48 |
| 10 | 13 Dec 10:33 | | | X | X | 13:12 | 4:57 | 94.63 | — | — |
| 11 | 13 Dec 10:46 | X | X | X | X | 3:53 | 2:56 | 94.17 | — | — |
| 12 | 13 Dec 10:50 | X | | X | X | 14:52 | 4:47 | 93.66 | — | — |
| 13 | 14 Dec 11:24 | X | X | | | 2:05 | 1:06 | 94.12 | 2853 | 61.12 |
| 14 | 14 Dec 11:26 | | | X | | 14:25 | 5:04 | 95.95 | 5875 | 83.72 |
| 15 | 14 Dec 11:41 | X | | X | | 15:19 | 5:07 | 93.64 | 3243 | 64.04 |
| 16 | 14 Dec 11:56 | X | X | X | | 2:49 | 1:51 | 93.73 | 2377 | 57.55 |
| 17 | 14 Dec 11:59 | | | | X | 13:18 | 4:52 | 95.61 | 10368 | 117.31 |
| 18 | 14 Dec 12:12 | X | | | X | 14:57 | 4:47 | 93.97 | 7307 | 94.43 |
| 19 | 14 Dec 12:30 | | | | | 10:58 | 2:32 | 96.46 | 7175 | 93.44 |
| 20 | 14 Dec 12:41 | X | | | | 12:23 | 2:22 | 94.37 | 4135 | 70.71 |
| 21 | 14 Dec 12:53 | X | X | | X | 3:56 | 2:56 | 94.17 | 5977 | 84.48 |

Runs 10–12 (`-g` with x265) gave the same scores and times as runs 8, 9 and 7: `-g` is an AV1 option and x265 ignores it, with a warning. Their outputs were not kept. Two more runs were started together on 14 Dec at 11:07; their VMAF failed and their outputs were not kept, so they are left out.

## What the numbers say

- **Interpolation is the time**: 2–4 min without RIFE, 11–15 min with it. Of a 13-min HDR run, RIFE itself takes ~7.5 min.
- **HDR kept takes 1.5–2 min longer than tone mapping** on this one-minute clip (runs 20 vs 19, 1 vs 2): RIFE takes ~470 s instead of ~350 s and the frames need 56 GB instead of 33 GB. The encode itself is not slower.
- **HDR kept is smaller**: 4.1 against 7.2 Mb/s of video (−42 %), as the encoder keeps less of the grain (see Measurements).
- **`-g` doubles the AV1 encode** (~2:30 → ~5:00) and lowers the video bitrate by ~20 % (the grain is described, not encoded); the whole file is ~10 % smaller.
- **x265** at quality 18 needs 1.4–2.1× the AV1 bitrate and a 2–2.7× longer encode, for the same or a lower VMAF.
- **The colour matrix fix** (14 Dec): tone-mapped runs gained ~1 VMAF point and became ~2 % smaller (95.43 → 96.46); HDR runs gained 0.3. Runs without interpolation are bit-identical in both sets: the fix touched only the merge of the interpolated frames.
- **Repeatable**: the same options give the same file and the same score (runs 3/13, 5/16, 9/21).
- Under `-T` at the time, the interpolated HDR outputs were labelled wrongly (BT.709 on 12–13 Dec, BT.709/BT.709/BT.2020 on 14 Dec); fixed on 14 Dec (`d96ffe3`). The pixels, and so the numbers above, are not affected.
