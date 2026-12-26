import SwiftUI

struct OverlayView: View {
    let player: SubtitlePlayer
    let openFile: () -> Void

    @AppStorage(StyleKey.textColor) private var textColor = StyleDefault.textColor
    @AppStorage(StyleKey.fontSize) private var fontSize = StyleDefault.fontSize
    @AppStorage(StyleKey.backgroundOpacity) private var backgroundOpacity = StyleDefault.backgroundOpacity

    @State private var isHovering = false
    @State private var isShowingOptions = false
    @State private var isDropTarget = false

    /// The controls fade out during playback, unless the pointer is over the window.
    private var showsControls: Bool { isHovering || isShowingOptions || !player.isPlaying }

    var body: some View {
        VStack(spacing: 0) {
            subtitle
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents()
            ControlBar(player: player, isShowingOptions: $isShowingOptions, openFile: openFile)
                .opacity(showsControls ? 1 : 0)
        }
        .padding(12)
        .background(.black.opacity(backgroundOpacity), in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isDropTarget ? Color.accentColor : .white.opacity(showsControls ? 0.2 : 0),
                              lineWidth: isDropTarget ? 3 : 1)
        }
        .animation(.easeInOut(duration: 0.2), value: showsControls)
        .onHover { isHovering = $0 }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            player.open(url)
            return true
        } isTargeted: { isDropTarget = $0 }
    }

    @ViewBuilder private var subtitle: some View {
        if let message = player.errorMessage {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.white)
        } else if !player.isLoaded {
            VStack(spacing: 8) {
                Text("Drop an .srt file here").font(.title2)
                Button("Open…", action: openFile)
            }
            .foregroundStyle(.white)
        } else {
            Text(text)
                .font(.system(size: fontSize, weight: .medium))
                .foregroundStyle(Color(hex: textColor))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.3)
                // Keeps the text readable over bright video when the background is faint.
                .shadow(color: .black, radius: 1)
                .shadow(color: .black.opacity(0.8), radius: 3)
        }
    }

    private var text: AttributedString {
        var result = AttributedString()
        for (index, cue) in player.activeCues.enumerated() {
            if index > 0 { result += AttributedString("\n") }
            result += cue.attributedText
        }
        return result
    }
}

private struct ControlBar: View {
    let player: SubtitlePlayer
    @Binding var isShowingOptions: Bool
    let openFile: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Group {
                button("Previous subtitle (↑)", "backward.end.fill", action: player.previousCue)
                button(player.isPlaying ? "Pause (Space)" : "Play (Space)",
                       player.isPlaying ? "pause.fill" : "play.fill", action: player.togglePlayback)
                    .font(.title2)
                button("Next subtitle (↓)", "forward.end.fill", action: player.nextCue)

                Text(timeLabel(player.time))
                Slider(value: Binding(get: { player.time }, set: { player.seek(to: $0) }),
                       in: 0...max(player.duration, 1))
                    .controlSize(.small)
                    .accessibilityLabel("Position")
                    .help("← and → move 5 seconds; with Shift, 0.1 seconds")
                Text(timeLabel(player.duration))
            }
            .disabled(!player.isLoaded)

            button("Text and background options", "textformat") { isShowingOptions.toggle() }
                .popover(isPresented: $isShowingOptions, arrowEdge: .top) {
                    StyleOptionsView().padding()
                }
            button("Open subtitles (⌘O)", "folder", action: openFile)
            button("Quit (⌘Q)", "xmark") { NSApp.terminate(nil) }
        }
        .font(.callout.monospacedDigit())
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .help(player.fileName ?? "")
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(minWidth: 20, minHeight: 24)
                .contentShape(.rect)
        }
        .help(title)
        .accessibilityLabel(title)
    }

    private func timeLabel(_ time: TimeInterval) -> String {
        let pattern: Duration.TimeFormatStyle.Pattern =
            player.duration >= 3600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(time.rounded(.down)).formatted(.time(pattern: pattern))
    }
}
