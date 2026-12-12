import SwiftUI
import UIKit
import WidgetKit

// Each face has a `glass` variant for widgets on a clear or tinted (Liquid Glass) Home
// Screen. There iOS draws widgets in one color and keeps only each part's transparency,
// so solid fills would turn into solid white shapes. Glass faces use see-through fills
// and thin outlines instead.

/// Dark, minimal look: near-black background, charcoal panels, softly lit round buttons.
enum Theme {
    static let background = Color(red: 0.043, green: 0.043, blue: 0.047)
    static let panel = Color(red: 0.110, green: 0.110, blue: 0.122)
    static let knobTop = Color(red: 0.235, green: 0.235, blue: 0.255)
    static let knobBottom = Color(red: 0.150, green: 0.150, blue: 0.165)
    static let icon = Color(white: 0.92)
    static let label = Color(white: 0.55)
    static let hairline = Color.white.opacity(0.07)
    static let pink = Color(red: 0.93, green: 0.22, blue: 0.48)
    static let blue = Color(red: 0.32, green: 0.38, blue: 0.96)

    static let widgetBackground = LinearGradient(
        colors: [Color(white: 0.115), Color(white: 0.055)],
        startPoint: .top, endPoint: .bottom
    )
}

/// Face of a round button. `light` is the white style used for Power.
struct KnobFace: View {
    var light = false
    var glass = false

    var body: some View {
        if glass {
            Circle()
                .fill(Color.white.opacity(light ? 0.30 : 0.10))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
        } else {
            solid
        }
    }

    private var solid: some View {
        Circle()
            .fill(LinearGradient(
                colors: light ? [.white, Color(white: 0.80)] : [Theme.knobTop, Theme.knobBottom],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .overlay(Circle().strokeBorder(Color.white.opacity(light ? 0 : 0.06), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }
}

/// The big round arrow-pad disc.
struct DPadFace: View {
    var glass = false

    var body: some View {
        if glass {
            Circle()
                .fill(Color.white.opacity(0.08))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
        } else {
            solid
        }
    }

    private var solid: some View {
        Circle()
            .fill(LinearGradient(
                colors: [Color(white: 0.33), Color(white: 0.17)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 8, y: 4)
    }
}

/// The dark OK button sunk into the middle of the arrow pad.
struct OKFace: View {
    var fontSize: CGFloat
    var glass = false

    var body: some View {
        if glass {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                    .padding(fontSize * 0.28)
                Text("OK")
                    .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        } else {
            solid
        }
    }

    private var solid: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.55))
            Circle()
                .fill(LinearGradient(
                    colors: [Color(white: 0.22), Color(white: 0.10)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .padding(fontSize * 0.28)
            Text("OK")
                .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.icon)
        }
    }
}

/// A small white dot that marks an arrow direction on the pad.
struct ArrowDot: View {
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(Color.white.opacity(0.9))
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

/// Ribbed ring around the play button.
struct KnurlRing: View {
    var ticks = 72

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(0..<ticks, id: \.self) { index in
                    VStack {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(width: 1.2, height: side * 0.08)
                        Spacer()
                    }
                    .frame(width: side, height: side)
                    .rotationEffect(.degrees(Double(index) / Double(ticks) * 360))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// An app's icon from the cache, or its name on a plain tile.
struct ChannelIconView: View {
    let channel: RokuChannel
    let icon: Data?
    var glass = false

    var body: some View {
        ZStack {
            glass ? Color.white.opacity(0.10) : Theme.knobBottom
            if let icon, let image = UIImage(data: icon) {
                Color.clear.overlay {
                    Image(uiImage: image)
                        .resizable()
                        // Keep real logo colors on a tinted or clear Home Screen.
                        .widgetAccentedRenderingMode(.fullColor)
                        .scaledToFill()
                }
            } else {
                Text(channel.name)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.icon)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
                    .padding(4)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(glass ? Color.white.opacity(0.28) : Theme.hairline, lineWidth: 1)
        )
    }
}

// MARK: - Volume wheel

/// A ribbed scroll wheel sitting in a recessed slot, with a glowing line across its middle.
/// `phase` slides the ribs, so the wheel appears to turn while it is dragged.
struct VolumeWheelFace: View {
    var vertical: Bool
    var glass = false
    var phase: CGFloat = 0
    var ribSpacing: CGFloat = 5

    var body: some View {
        GeometryReader { geo in
            let length = vertical ? geo.size.height : geo.size.width
            let thickness = vertical ? geo.size.width : geo.size.height
            let inset = max(3, thickness * 0.09)
            ZStack {
                slot
                wheel(length: length - inset * 2)
                    .padding(inset)
                indicator(thickness: thickness - inset * 2)
            }
        }
    }

    /// The recessed bezel around the wheel.
    @ViewBuilder
    private var slot: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        if glass {
            shape
                .fill(Color.white.opacity(0.06))
                .overlay(shape.strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
        } else {
            shape
                .fill(LinearGradient(
                    colors: [Color(white: 0.04), Color(white: 0.12)],
                    startPoint: .top, endPoint: .bottom
                ))
                .overlay(shape.strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
        }
    }

    /// The cylinder: lit in the middle, falling into shadow toward both ends, with ribs.
    private func wheel(length: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let start: UnitPoint = vertical ? .top : .leading
        let end: UnitPoint = vertical ? .bottom : .trailing
        let shading: [Color] = glass
            ? [.white.opacity(0.02), .white.opacity(0.20), .white.opacity(0.02)]
            : [Color(white: 0.02), Color(white: 0.30), Color(white: 0.02)]
        return ZStack {
            shape.fill(LinearGradient(colors: shading, startPoint: start, endPoint: end))
            ribs(length: length)
                .mask(LinearGradient(colors: [.clear, .white, .clear], startPoint: start, endPoint: end))
        }
        .clipShape(shape)
    }

    private func ribs(length: CGFloat) -> some View {
        let count = Int(length / ribSpacing) + 3
        let shift = phase.truncatingRemainder(dividingBy: ribSpacing) - ribSpacing
        let color = Color.white.opacity(glass ? 0.35 : 0.16)
        return Group {
            if vertical {
                VStack(spacing: ribSpacing - 1) {
                    ForEach(0..<count, id: \.self) { _ in Rectangle().fill(color).frame(height: 1) }
                }
                .offset(y: shift)
            } else {
                HStack(spacing: ribSpacing - 1) {
                    ForEach(0..<count, id: \.self) { _ in Rectangle().fill(color).frame(width: 1) }
                }
                .offset(x: shift)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Glowing line across the middle of the wheel.
    private func indicator(thickness: CGFloat) -> some View {
        Capsule()
            .fill(LinearGradient(
                colors: glass ? [.white, .white] : [Theme.pink, Theme.blue],
                startPoint: .leading, endPoint: .trailing
            ))
            .frame(width: vertical ? thickness * 0.62 : 2, height: vertical ? 2 : thickness * 0.62)
            .shadow(color: glass ? .clear : Theme.pink.opacity(0.9), radius: 4)
            .shadow(color: glass ? .clear : Theme.blue.opacity(0.6), radius: 8)
    }
}

/// Small square marker for the + and − ends of the volume scale.
struct VolumeMark: View {
    var symbol: String
    var glass = false
    var size: CGFloat = 18

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(glass ? Color.white : Theme.icon)
            .frame(width: size, height: size)
            .background(shape.fill(glass ? Color.white.opacity(0.14) : Theme.knobTop))
            .overlay(shape.strokeBorder(Color.white.opacity(glass ? 0.3 : 0.08), lineWidth: 1))
    }
}
