# Backlog and "noticed" list

Small items noticed while working on these scripts: bugs, risks, ideas, checks. Each is triaged
first (do now, backlog, drop) and gets its status here. Features are planned in the README
([Planned](README.md#planned-in-agreed-order)) and recorded when done
([Done](README.md#done)); the history of changes is in [CHANGELOG.md](CHANGELOG.md).

Status: **open**, **next** (agreed for a coming session), **proposed** (waits for a decision),
**done**, **dropped**. IDs (S…) are kept from the earlier shared list, so older notes still match.

## Open

| # | Item | Noticed | Status |
|---|---|---|---|
| S26 | After the Fedora 45 upgrade: does the new ffmpeg's `libsvtav1` (and `libx265`) keep HDR10+? Test: a 3 s clip of Blade Runner 2099 S1E1 (Dolby Vision + HDR10 + HDR10+), `mediainfo --Inform='Video;%HDR_Format%'` of a HandBrake and an ffmpeg encode. If yes, see S22 again. Also check that `HandBrakeCLI` still runs | 12-04 | open (after F45) |
| S27 | Idea: the "new edges" detector of S21 as a quality score per chunk (frames with edges that neither neighbour has) | 11-29 | open |
| S28 | Idea: the share of the intermediate encode in a chunk's time (from `timeline.csv` of earlier runs) decides whether "skip the intermediate encode" is worth designing (with Planned item 6) | 12-04 | open |

## Done (recent, for reference)

| # | Item | Noticed | Status |
|---|---|---|---|
| S10 | 7 tests fail on a machine without a GPU and the full ffmpeg (GPU probe, `sampling_frames`, VMAF); the same before and after 50441af. Check where a GPU and ffmpeg exist (rig2) or in CI | 11-27 | done 12-04: reproduced on rig2 by hiding ffmpeg (the same 7 fail); all pass on rig2 and in CI; without ffmpeg the 3 blocks now print `skipped:` |
| S14 | `-g` help line: add "VMAF scores grain lower, judge by eye" (the grain profile lowers VMAF by design, Done item 46) | 11-28 | done 12-04: added to the `-g` help of `movies_encoding` and `interpolation_nncn` |
| S22 | HandBrake -> ffmpeg for the final encode (same SVT-AV1 library). Without HDR10+ the AV1 video is bit-identical, the ffmpeg crop scan matches on 42 of 47 movies, but ffmpeg drops HDR10+ (AV1 and x265) | 11-29 | done 12-04: HandBrake stays ([README](README.md#why-handbrake-and-not-ffmpeg-for-the-final-encode-measured-29-nov-and-4-dec), Done item 56) |
| S16 | Old measurement folders in `tmp/` (grain, VMAF): results already in the README | 11-28 | done 12-04 (all of `tmp/` removed, ~1.5 GB) |
| S24 | `-S` asked for the sudo password despite NOPASSWD (`sudo -v` needs every entry NOPASSWD) | 12-03 | done 31fd993 (Done item 54) |
| S20 | Newer RIFE models (v4.18-v4.26, TNTwise fork) against `rife-v4.6`, compared with the real frames | 11-29 | done 12-03: within ±0.5 dB, v4.22 hangs the RX 580, `rife-v4.6` stays (043aa3f, Done item 55) |
| S21 | "Stairs" in fast motion: 13 of the 25 worst frames were RIFE morphs across scene cuts | 11-29 | done 8689853: at a cut the original frame is copied (Done item 53); user: ~90 % better |
| S13 | `realsr` (upscaling) never used and untested | 11-28 | done 11-29: removed (8b1f7f7, Done item 52) |
| S11 | 50441af (`.var_management` `readlink -m`): CHANGELOG not regenerated, not pushed | 11-27 | done 11-28 (267174f, pushed) |
| S1 | No `changelog_updating` script | 11-25 | done 11-28: `source ./.config; changelog_updating "$PWD"` is enough |
