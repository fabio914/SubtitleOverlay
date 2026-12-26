import SwiftUI

enum StyleKey {
    static let textColor = "textColor"
    static let fontSize = "fontSize"
    static let backgroundOpacity = "backgroundOpacity"
}

enum StyleDefault {
    static let textColor = "FFFFFF"
    static let fontSize = 32.0
    static let backgroundOpacity = 0.5
}

struct StyleOptionsView: View {
    @AppStorage(StyleKey.textColor) private var textColor = StyleDefault.textColor
    @AppStorage(StyleKey.fontSize) private var fontSize = StyleDefault.fontSize
    @AppStorage(StyleKey.backgroundOpacity) private var backgroundOpacity = StyleDefault.backgroundOpacity

    private let presets = [
        ("White", "FFFFFF"), ("Yellow", "FFE94A"), ("Cyan", "5CE1FF"),
        ("Green", "7CF27C"), ("Pink", "FF9AD5"),
    ]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
            GridRow {
                Text("Colour")
                HStack(spacing: 8) {
                    ForEach(presets, id: \.1) { name, hex in
                        Button { textColor = hex } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 20, height: 20)
                                .overlay { Circle().strokeBorder(.gray.opacity(0.5)) }
                                .padding(3)
                                .overlay {
                                    if textColor == hex { Circle().strokeBorder(Color.accentColor, lineWidth: 2) }
                                }
                        }
                        .buttonStyle(.plain)
                        .help(name)
                        .accessibilityLabel(name)
                    }
                    ColorPicker("Custom colour", selection: Binding(
                        get: { Color(hex: textColor) },
                        set: { textColor = $0.hex }
                    ), supportsOpacity: false)
                    .labelsHidden()
                    .help("Custom colour")
                }
            }
            GridRow {
                Text("Text size")
                Slider(value: $fontSize, in: 14...96)
            }
            GridRow {
                Text("Background")
                // Never fully clear: macOS sends clicks on clear pixels to the window behind.
                Slider(value: $backgroundOpacity, in: 0.1...1)
            }
        }
        .frame(width: 320)
    }
}

extension Color {
    init(hex: String) {
        let value = UInt32(hex, radix: 16) ?? 0xFFFFFF
        self.init(.sRGB,
                  red: Double(value >> 16 & 0xFF) / 255,
                  green: Double(value >> 8 & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    var hex: String {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else { return StyleDefault.textColor }
        let channels = [color.redComponent, color.greenComponent, color.blueComponent]
        return channels.map { String(format: "%02X", Int((min(max($0, 0), 1) * 255).rounded())) }.joined()
    }
}
