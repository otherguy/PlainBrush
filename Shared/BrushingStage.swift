import BrushKit
import SwiftUI

/// The timer during a brushing, a star for some seconds after a complete one, and the content at other times.
struct BrushingStage<Content: View>: View {
    private let reading: HandleReading
    private let lineWidth: CGFloat
    private let content: Content

    @State private var isStarOver: Bool
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    init(reading: HandleReading, lineWidth: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.reading = reading
        self.lineWidth = lineWidth
        self.content = content()
        // The reading stays complete until the next brushing, so a new view must not show the star again.
        _isStarOver = State(initialValue: reading.hasCompletedRoutine)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if reading.isBrushing || showsStar {
                Group {
                    if showsStar {
                        CompletionStar(lineWidth: lineWidth)
                    } else {
                        RoutineRing(reading: reading, lineWidth: lineWidth)
                    }
                }
                #if os(watchOS)
                // A second line of large text would leave no room for the time in the ring.
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                #endif
            } else {
                content
            }
        }
        .animation(isLuminanceReduced ? nil : .easeInOut(duration: 0.45), value: showsStar)
        .task(id: reading.hasCompletedRoutine) {
            guard reading.hasCompletedRoutine else {
                isStarOver = false
                return
            }
            guard await (try? Task.sleep(for: .completionStar)) != nil else { return }
            isStarOver = true
        }
    }

    private var showsStar: Bool { reading.hasCompletedRoutine && !isStarOver }
}

extension Duration {
    /// How long the star stands after a complete brushing.
    static let completionStar = Duration.seconds(3.5)
}

/// The sign of a complete brushing. The ring of the timer closes and becomes a star, and then a check mark appears and loose
/// bristles fly away.
private struct CompletionStar: View {
    let lineWidth: CGFloat

    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.locale) private var locale

    var body: some View {
        let isDrawn = hasAppeared || reducesMotion || isLuminanceReduced
        let line = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        VStack(spacing: 14) {
            ZStack {
                Star(depth: isDrawn ? 0.15 : 0)
                    .stroke(style: line)
                    .padding(lineWidth / 2)
                    .animation(.spring(duration: 0.6, bounce: 0.4).delay(0.3), value: isDrawn)
                CheckMark()
                    .trim(to: isDrawn ? 1 : 0)
                    .stroke(style: line)
                    .animation(.easeOut(duration: 0.3).delay(0.6), value: isDrawn)
                LooseBristles(time: isDrawn ? 1 : 0)
                    .animation(.linear(duration: 1.3).delay(0.7), value: isDrawn)
            }
            .aspectRatio(1, contentMode: .fit)
            Text("Brushing complete")
                .font(.headline)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.fresh)
        .accessibilityElement(children: .combine)
        .onAppear {
            hasAppeared = true
            LocalizedStringResource("Brushing complete").announce(in: locale)
        }
    }
}

/// A star with ten round tips, the first one at the top.
@Animatable
private struct Star: Shape {
    /// How far the line goes in between two tips. With 0, the star is a circle.
    var depth: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines((0 ..< 360).map { degree in
                let angle = Double(degree) * .pi / 180
                return rect.point(at: angle, distance: 1 - depth * (1 - cos(10 * angle)) / 2)
            })
            path.closeSubpath()
        }
    }
}

private struct CheckMark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines([CGPoint(x: 0.31, y: 0.53), CGPoint(x: 0.45, y: 0.66), CGPoint(x: 0.69, y: 0.38)])
        }
        .applying(CGAffineTransform(scaleX: rect.width, y: rect.height))
    }
}

/// Loose bristles that fly away from the star, turn, fall a little and disappear.
@Animatable
private struct LooseBristles: Shape {
    /// 0 is the start of the flight, and 1 is its end.
    var time: Double

    /// The direction from the top in degrees, the length, the way, the turn, and how far the tip bends to the side.
    private static let bristles: [(direction: Double, length: Double, way: Double, turn: Double, bend: Double)] = [
        (24, 0.32, 0.34, 0.9, 0.05), (49, 0.25, 0.44, -1.4, -0.06), (113, 0.30, 0.42, 1.1, 0.08), (239, 0.32, 0.46, 1.5, -0.04),
        (263, 0.24, 0.30, -1.0, 0.06), (313, 0.28, 0.52, 0.7, -0.08), (338, 0.32, 0.26, -1.2, 0.02)
    ]

    func path(in rect: CGRect) -> Path {
        guard time > 0, time < 1 else { return Path() }
        let radius = rect.width / 2
        // Fast at first, and then slower.
        let flown = 1 - pow(1 - time, 3)
        // A bristle grows at the start and shrinks at the end.
        let scale = radius * min(1, time * 8, (1 - time) * 2.5)
        return Path { path in
            for bristle in Self.bristles {
                let angle = bristle.direction * .pi / 180
                let center = rect.point(at: angle, distance: 0.95 + bristle.way * flown)
                let length = bristle.length * scale
                let line = Path { line in
                    line.move(to: CGPoint(x: 0, y: length / 2))
                    line.addQuadCurve(to: CGPoint(x: bristle.bend * scale, y: -length / 2), control: CGPoint(x: 0, y: -length / 10))
                }
                path.addPath(
                    line.strokedPath(StrokeStyle(lineWidth: 0.045 * scale, lineCap: .round)),
                    transform: CGAffineTransform(translationX: center.x, y: center.y + 0.25 * radius * time * time)
                        .rotated(by: angle + bristle.turn * time)
                )
            }
        }
    }
}

private extension CGRect {
    /// A point of the circle in this square. The angle starts at the top and goes clockwise.
    func point(at angle: Double, distance: Double) -> CGPoint {
        CGPoint(x: midX + sin(angle) * distance * width / 2, y: midY - cos(angle) * distance * height / 2)
    }
}

#Preview {
    CompletionStar(lineWidth: 14)
        .padding(60)
        .background(.page)
}
