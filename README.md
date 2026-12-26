# Subtitle Overlay

A small macOS app that plays `.srt` files in a semi-transparent window that floats above your
other apps, so you can add subtitles to any video player or website.

## Using it

1. Drop an `.srt` file on the window (or use the folder button, or Finder's Open With).
2. Press play when the video starts. The video's app stays in front when you click the overlay,
   but the keyboard controls the overlay until you click the video again.
3. If it's out of sync, pause on the next subtitle (↓) and press play when you hear it, or nudge
   the time with Shift+← and Shift+→.

Drag the text area to move the window and its edges to resize it. The controls fade out during
playback and come back when the pointer is over the window. The **textformat** button has the
colour, text size and background opacity.

Keys, after clicking the overlay:

| Key | Action |
| --- | --- |
| Space | Play / pause |
| ← → | Back / forward 5 seconds |
| Shift + ← → | Back / forward 0.1 seconds |
| ↑ ↓ | Previous / next subtitle |

## Building

Needs macOS 15, Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

1. `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig` and fill in your bundle ID and team.
2. `xcodegen generate`
3. Open `SubtitleOverlay.xcodeproj` and run.
