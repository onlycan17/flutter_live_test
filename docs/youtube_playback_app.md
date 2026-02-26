# YouTube Live/Recorded Playback Sample App

## Goal
Build a simple Flutter app that can play YouTube videos from:
- Live streams (YouTube Live)
- Recorded videos (VOD)

The app should ship with a couple of sample links and also allow the user to paste any YouTube URL.

## Non-goals
- No user accounts / chat / stream metadata.
- No background audio / picture-in-picture.

## UX requirements
- Show a small list of sample links (live + recorded).
- Provide an input field for a YouTube URL.
- One-tap playback:
  - selecting a sample loads and starts playing
  - pressing Play uses the URL in the input
- Basic error handling when the URL cannot be parsed.

## Technical approach
- Use `youtube_player_flutter` (same as `onlycan17/palm-live`) for in-app playback.
- Convert URL -> videoId via `YoutubePlayer.convertUrlToId`.
- Add fallback parsing for `youtu.be/...`, `/live/...`, `/shorts/...`, and `/embed/...` URL shapes.
- Reuse the same controller for URL changes and call `controller.load(videoId)`; only recreate the controller when live/non-live mode changes.

## Verification
- `dart format .`
- `flutter analyze`
- `flutter test`
- `flutter build apk --debug`
- `flutter build web`
