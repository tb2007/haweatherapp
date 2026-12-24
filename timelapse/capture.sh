#!/bin/bash
set -uo pipefail

FRAMES_DIR=/data/frames
OUT_DIR=/data/output
mkdir -p "$FRAMES_DIR" "$OUT_DIR"

SNAPSHOT_URL="http://go2rtc:1984/api/frame.jpeg?src=camera"
CAPTURE_INTERVAL_SECONDS=30
BUILD_EVERY_N_CAPTURES=30          # ~15 min between rebuilds at 30s/capture
PLAYBACK_FPS=24
FRAME_DURATION=0.041667            # 1 / PLAYBACK_FPS — keep these two in sync if tuned
RETAIN_SECONDS=$((24 * 3600 + 300))  # 24h + 5min buffer so the 24h window always has frames

# Weather overlay — read through our own API so the HA token stays in the api container
SENSOR=sensor.gw1100b_v2_0_4
WEATHER_URL="http://api:3001/api/weather/states?ids=${SENSOR}_outdoor_temperature,${SENSOR}_wind_speed,${SENSOR}_wind_gust,${SENSOR}_wind_direction"

# hours:seconds for each rolling window
WINDOWS=(3:10800 6:21600 12:43200 24:86400)

# Saves the current readings as one line of overlay text next to the frame, e.g.
# "31°F   Wind NW 12 mph   Gust 24 mph". Unavailable readings are left out; if
# there are none, no file is written and the frame simply has no overlay.
fetch_weather() {
  local ts="$1" text
  text=$(curl -sf -m 5 "$WEATHER_URL" | jq -r --arg s "$SENSOR" '
    def num($k): .[$s + "_" + $k].state | tonumber? | select(isnormal or . == 0);
    def unit($k): .[$s + "_" + $k].attributes.unit_of_measurement // "";
    def whole: round + 0;  # + 0 turns -0 into 0
    def compass: ["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"][(. / 22.5 | round) % 16];
    [
      (num("outdoor_temperature") | "\(whole)") + unit("outdoor_temperature"),
      "Wind " + ((num("wind_direction") | compass + " ") // "") + (num("wind_speed") | "\(whole)") + " " + unit("wind_speed"),
      "Gust " + (num("wind_gust") | "\(whole)") + " " + unit("wind_gust")
    ] | join("   ") | gsub("[{}\\\\\n\r]"; "")') || return 0
  [ -n "$text" ] && printf '%s\n' "$text" > "$FRAMES_DIR/$ts.txt"
  return 0
}

ass_header() {
  cat <<'ASS'
[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, OutlineColour, BackColour, Bold, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV
Style: Weather,DejaVu Sans,48,&H00FFFFFF,&H70000000,&H70000000,1,3,14,0,1,48,48,48

[Events]
Format: Layer, Start, End, Style, Text
ASS
}

# Sets $ASS_TIME to the start of frame $1, half a frame early so rounding can
# never put a reading on the neighbouring frame.
ass_time() {
  local cs=$(( ($1 * 100 - 50) / PLAYBACK_FPS ))
  [ "$cs" -lt 0 ] && cs=0
  printf -v ASS_TIME '%d:%02d:%02d.%02d' \
    $((cs / 360000)) $((cs / 6000 % 60)) $((cs / 100 % 60)) $((cs % 100))
}

# Overlay event for frames $1 up to (not including) $2
ass_event() {
  local start
  [ -n "$3" ] || return 0
  ass_time "$1"; start="$ASS_TIME"
  ass_time "$2"
  printf 'Dialogue: 0,%s,%s,Weather,%s\n' "$start" "$ASS_TIME" "$3"
}

build_video() {
  local hours="$1" window_seconds="$2" now_epoch="$3"
  local cutoff
  cutoff=$(date -u -d "@$((now_epoch - window_seconds))" +%Y%m%d_%H%M%S)

  local list_file ass_file
  list_file=$(mktemp)
  ass_file=$(mktemp)
  ass_header > "$ass_file"
  local last_file="" frame=0 text="" shown="" shown_from=0
  for f in "$FRAMES_DIR"/*.jpg; do
    [ -e "$f" ] || continue
    local base
    base=$(basename "$f" .jpg)
    if [[ "$base" > "$cutoff" ]]; then
      printf "file '%s'\nduration %s\n" "$f" "$FRAME_DURATION" >> "$list_file"
      last_file="$f"

      # One overlay event per run of frames with the same reading
      text=""
      [ -f "$FRAMES_DIR/$base.txt" ] && read -r text < "$FRAMES_DIR/$base.txt"
      if [ "$text" != "$shown" ]; then
        ass_event "$shown_from" "$frame" "$shown" >> "$ass_file"
        shown="$text"
        shown_from="$frame"
      fi
      frame=$((frame + 1))
    fi
  done
  ass_event "$shown_from" "$((frame + 2))" "$shown" >> "$ass_file"  # + repeated last frame

  if [ -n "$last_file" ]; then
    # concat demuxer ignores the final entry's duration, so repeat the last frame
    printf "file '%s'\n" "$last_file" >> "$list_file"
    # The concat demuxer's timestamps are too coarse for 24fps, so number the frames
    # exactly before drawing the overlay; otherwise readings can land a frame off
    ffmpeg -y -f concat -safe 0 -i "$list_file" -vf "settb=1/$PLAYBACK_FPS,setpts=N,ass=$ass_file" -r "$PLAYBACK_FPS" -pix_fmt yuv420p \
      -movflags +faststart -loglevel error "$OUT_DIR/snowcam-${hours}h.tmp.mp4" \
      && mv "$OUT_DIR/snowcam-${hours}h.tmp.mp4" "$OUT_DIR/snowcam-${hours}h.mp4"
  fi
  rm -f "$list_file" "$ass_file"
}

prune_old_frames() {
  local now_epoch="$1" cutoff
  cutoff=$(date -u -d "@$((now_epoch - RETAIN_SECONDS))" +%Y%m%d_%H%M%S)
  for f in "$FRAMES_DIR"/*.jpg; do
    [ -e "$f" ] || continue
    local base
    base=$(basename "$f" .jpg)
    [[ "$base" < "$cutoff" ]] && rm -f "$f" "$FRAMES_DIR/$base.txt"
  done
}

counter=0
while true; do
  if [ -n "${RTSP_URL:-}" ]; then
    ts=$(date -u +%Y%m%d_%H%M%S)
    if curl -sf -m 10 -o "$FRAMES_DIR/$ts.jpg" "$SNAPSHOT_URL"; then
      fetch_weather "$ts"
    else
      rm -f "$FRAMES_DIR/$ts.jpg"
    fi

    counter=$((counter + 1))
    if [ "$counter" -ge "$BUILD_EVERY_N_CAPTURES" ]; then
      counter=0
      now_epoch=$(date -u +%s)
      prune_old_frames "$now_epoch"
      for window in "${WINDOWS[@]}"; do
        build_video "${window%%:*}" "${window##*:}" "$now_epoch"
      done
    fi
  fi
  sleep "$CAPTURE_INTERVAL_SECONDS"
done
