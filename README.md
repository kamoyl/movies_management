# Movie management scripts

This repository contains two Bash utilities for working with Matroska video:

- `movies_encoding` collects and updates movie metadata, and can start an AV1 encode.
- `interpolation_nncn` splits a video into chunks of about one minute, at closed-GOP keyframes (a video of up to 90 seconds is processed as one chunk), processes the chunks with an NCNN/Vulkan image-processing tool, and merges each chunk's video with its audio and subtitle streams. Audio and subtitle tracks in Polish, Dutch, or English are extracted with `mkvmerge`, keeping their original language tags; if a chunk has audio but none in these languages, all its audio tracks are taken. Audio and subtitles are optional: a chunk without them is still processed, with a warning, and merged without them. With `-N none -E` it only encodes the chunks (no NCNN), see [Encode only](docs/interpolation_nncn.md#encode-only--n-none).

The history of changes is in [CHANGELOG.md](CHANGELOG.md), generated from the commits with git-changelog. Small noticed items and their status are in [BACKLOG.md](BACKLOG.md).

Both scripts load shared functions from `.config` (which loads `.config_colours` and `.config_video`) and use `.var_management` to create working, temporary, and log directories. Run the scripts from a working directory where you have space for the input, intermediate files, and outputs.

## Documentation

This README covers what the repository is and how to start. The details are in `docs/`:

| Page | What is in it |
|---|---|
| [`interpolation_nncn`](docs/interpolation_nncn.md) | options, Blu-ray input, the run report (`-R`), the service run (`-S`), split points, the final encode (`-E`), encode only (`-N none`), the encoder (`-c`), the intermediate codec, examples |
| [Measurements](docs/measurements.md) | what decided grain, interpolation, the RIFE model, HDR kept vs tone mapped (Ballerina), and HandBrake vs ffmpeg |
| [Ballerina test runs](docs/ballerina_tests_2026-12.md) | one minute of Ballerina with every option combination (HDR kept, `-N none`, `-g`, `-c x265`), twice: run time, encode time, VMAF, size |
| [Pitfalls and improvements](docs/pitfalls_and_improvements.md) | what real movies break (open GOPs, frame counts, audio, names) and how the scripts were improved |
| [Performance optimization](docs/performance.md) | the baseline, the **Done** and **Planned** lists, how to measure; "README Done 61" or "Planned 10" in comments, commits and the backlog refer to these lists (they were in this file until 17 Dec 2026) |
| [Interpolation reference notes](docs/reference_notes.md) | further reading, AMD GPU monitoring, Blu-ray streams, HDR/SDR, tone mapping, VMAF commands |

## Requirements and configuration

These are Linux-oriented Bash scripts and rely on external command-line tools. The movie script checks for `curl`, `mkvmerge`, `ffprobe`, `jq`, ImageMagick's `convert`, and `wget`. The workflows also use tools including `ffmpeg`, `mediainfo`, `HandBrakeCLI`, `mkvpropedit`, `bc`, `tput`, and `sudo`; the interpolation workflow additionally needs the matching `*-ncnn-vulkan` executable and Vulkan-capable hardware/drivers. `interpolation_nncn` no longer runs `amdmemtweak` (changing the memory refresh made no measurable difference). Install the tools needed for the workflow and selected interpolation method; this repository does not install dependencies. The one exception is the Excel run report of `interpolation_nncn`: on first use it creates a Python virtual environment `.venv` in the scripts' directory (gitignored) and installs `xlsxwriter` into it, which needs `python3` with the `venv` module and network access once (with `-S` the launcher does this before it starts the service, which has no network).

GNU tools are the baseline (`sed -i`, `date -d`, `readlink -f`, `stat -c`, `grep -P`). `.config` checks these five tools first, before it uses any of them: when one of them is not GNU (BSD tools first in PATH, as under cron, systemd or on a fresh Mac), a script stops with exit code 1 and names the tool and its path; an interactive shell sourcing `.config` only gets the warning. uutils (the Rust coreutils, Ubuntu's default since 25.10) is accepted. On macOS install them with `brew install coreutils gnu-sed grep` and put their `gnubin` directories first in PATH. The check takes about 5 ms.

`.config` sets `LC_NUMERIC=C`, so numbers use a decimal point (as `ffprobe`, `jq`, and `bc` print them) even with a locale such as `nl_NL`, where `printf` would otherwise reject `60.64` as an invalid number. If `LC_ALL` is set, it overrides this setting; leave `LC_ALL` unset.

Metadata and subtitle operations need credentials configured in the shell environment or in your local configuration, as appropriate:

- `OMDB_API_KEY` for OMDb lookups
- `THEMOVIEDB_API3_KEY` for The Movie Database lookups
- `OPENSUBTITLE_TRACKS_PASSWORD` for subtitle downloads

Keep credentials private; do not commit them to this repository. The scripts also use the current directory for some intermediate and output files, and `movies_encoding` currently writes encoded files to `/media/ready` (see [Changing the encode destination](#changing-the-encode-destination)).

## `movies_encoding`

Use this script to inspect a named MKV, look up movie or episode metadata, and optionally update the file or start an encode.

```bash
./movies_encoding -i "Movie Name.mkv" [options]
```

`-i` is required. The input must be an existing, non-empty video file; the script's filename handling is designed around `.mkv` files.

| Option | Argument | Description |
| --- | --- | --- |
| `-i` | `FILE` | Input video path. The filename is also used to derive the movie title. |
| `-I` | `ID` | Supply a lookup ID. IDs beginning with `tt` are treated as IMDb IDs; other values are treated as TheMovieDB IDs by the option parser. |
| `-o` | `DIR` | Set the variable/work directory used for temporary files and logs. Defaults to `$HOME/var`. |
| `-g` | — | Use the grain optimization profile for encoding. AV1 only: the grain is removed before encoding and the player adds a synthetic one back (SVT-AV1 `film-grain=8:film-grain-denoise=1`), about 20–30 % smaller files for a slower encode (65–90 % at 1080p, about 2.8× at 4K, no extra memory); with x265 it changes nothing (a warning says so). See Done item 46. |
| `-u` | — | Update the MKV metadata and perform the update cleanup/permission steps. This can modify the input file and uses `sudo` for some operations. |
| `-e` | — | Start the configured HandBrake encode in the background (`nohup`). |
| `-q` | — | Request VMAF quality analysis. The current script calls the metric helper without its required input arguments, so this option may fail rather than produce a report. |
| `-v` | — | Enable verbose diagnostic output. |
| `-h` | — | Print usage information. |

The encoding profile is `film` by default and `grain` with `-g` (AV1 film grain synthesis, see Done item 46). `-a` (animation) and `-H` (high motion) were removed on 22 Nov: they encoded exactly as `film` (Done item 47) and are now rejected as unknown options (exit 2).

Examples:

```bash
# Inspect and look up a movie by filename
./movies_encoding -i "Arrival (2016).mkv"

# Supply a known IMDb ID and print verbose diagnostics
./movies_encoding -i "Arrival (2016).mkv" -I tt2543164 -v

# Update metadata using a separate workspace directory
./movies_encoding -i "Arrival (2016).mkv" -I tt2543164 -u -o "$HOME/movie-work"

# Start an encode using the grain-tuned profile
./movies_encoding -i "Arrival (2016).mkv" -e -g
```

An update can remove existing tags, chapters, and selected attachments; it can also update the title, poster sidecar, and file ownership/permissions. Review the input and make a backup before using `-u`. Metadata lookups use OMDb and TheMovieDB; network access and valid API keys are required.

### Changing the encode destination

The encode destination defaults to `/media/ready` (`DESTINATION_DIR` in `handbrake_encode_settings`, `.config_video`); set the `DESTINATION_DIR` environment variable to use another directory. Create it and ensure it is writable before using `-e`. `interpolation_nncn -E` uses the same function, so both scripts share the destination and encoder settings. The output is written with the source filename, and the HandBrake log is written beside it. The encoder is currently configured for SVT-AV1 10-bit at quality 22 and preset 5; audio is copied, and selected audio/subtitle tracks depend on language metadata in the input.

## Runtime directories and logs

`.var_management` resolves and creates the workspace directories used by both scripts:

- `-o DIR` sets `VAR`, the workspace root. It defaults to `$HOME/var`.
- `-O DIR` sets `VAR_OUT`, a separate data/output root. It defaults to the same path as `VAR`.
- `TMP` and `LOG` are always created as `tmp-<script>_<timestamp>` and `log-<script>_<timestamp>` beneath `VAR`; values inherited from the environment (for example `TMP=/tmp`) are ignored, so every run gets fresh, private directories.
- Unless already set in the environment, `TMP_OUT` and `LOG_OUT` are created with the same naming pattern beneath `VAR_OUT`.

Logs of `interpolation_nncn` are compressed with gzip (`name.log.gz`) when nothing writes to them anymore: a chunk's logs when the chunk is done, the rest at the end of the run or after Ctrl+C / `systemctl stop`. Read them with `zless`, `zgrep` or `zcat`. The silent log (`-S`) stays plain; after an error exit, the logs of the last chunk stay plain too (its processes may still be ending).

Next to `timeline.csv`, `TMP` of `interpolation_nncn` holds `metrics.csv` (machine and tool metrics every 5 s), `memory.csv` (memory estimate and use per final encode, Done item 22), `movie_name` (for the report of all runs) and, at the end of the run (also after Ctrl+C or an error exit), `<movie>_report.xlsx` with charts; see Done items 21 and 23. `VAR/<movie>_report.xlsx` combines all runs of a movie, see [Report of all runs of a video](docs/interpolation_nncn.md#report-of-all-runs-of-a-video--r).

For `interpolation_nncn`, `-O` is where the large extracted and processed frame files are stored, so a fast volume with ample free space is useful. `-o` holds the script's workspace and logs. With the default settings, both roots point to `$HOME/var`. The script reports the resolved paths and available space in verbose mode. The scripts may also create chunk and merged video files in the current working directory; the `-O` option does not relocate all video outputs. Choose both the current directory and configured roots with enough free space. The helper checks that requested roots can be created, but the scripts' use of `df --block-size G` is GNU/Linux-oriented.

## Process document (`documenting`)

`./documenting` builds `interpolation_process.pdf`, "interpolation_nncn – the process": an explanation of the whole process, with a TikZ diagram of the pipeline and a pgfplots chart. The explanations are written by hand in `docs/interpolation/interpolation_process.tex`. The facts are generated from the repository at build time, so they cannot drift away from the scripts:

| Fact | Source |
|---|---|
| options and methods | `interpolation_nncn -h` |
| settings, default, description | the `NAME="${NAME:-default}"` lines of `.config_video` and `.config`, with the comment above each; **a setting without a comment stops the build** |
| `-S` column (does a service run receive it) | the `--setenv=` list in `interpolation_nncn` |
| time-per-chunk chart | the "State over time" table in [Performance optimization](docs/performance.md#performance-optimization) |
| version on the title | the commit, plus "+ changes" when the working tree is not clean |

```
./documenting [ -o DIRECTORY ] [ -k ]
./documenting -g
./documenting -h
```

- `-o DIRECTORY`: where the PDF is written (default: `tmp/` of the repository).
- `-k`: keeps the work directory `tmp/tmp-documenting_<timestamp>` (generated `.tex`/`.csv` files, LaTeX logs); without it, the directory is removed at the end.
- `-g`: only generates the facts, without LaTeX, and prints the directory they are in (used by the tests).
- Exit codes: 0 built, 1 the build failed (the LaTeX error is shown), 2 usage, 127 a missing tool or LaTeX package.

Requirements: a TeX distribution (TeX Live or MacTeX: `latexmk`, `pdflatex`, `kpsewhich`) with the packages tikz, pgfplots, longtable, booktabs, array, geometry, tabularx, hyperref, xcolor, lmodern, newunicodechar. They are all checked before anything is written. The PDF is not committed (`*.pdf` is gitignored); it can always be built again from its commit.

## Notes on option/help mismatches

The help output (`-h`) and the option parsers of both scripts list the same options; unknown options exit with code 2. `interpolation_nncn -h` lists the methods it supports (`rife` and `none`).
