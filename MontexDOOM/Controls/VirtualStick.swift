import SwiftUI

/// Analog stick. Reports a normalized vector in -1...1 (y < 0 = up/forward) while touched,
/// and .zero on release. The stick base re-centres where the finger first lands inside its zone.
struct VirtualStick: View {
    let label: String
    let onChange: (CGPoint) -> Void
    var radius: CGFloat = 62

    @State private var center: CGPoint?
    @State private var knob: CGPoint = .zero

    var body: some View {
        GeometryReader { geo in
            let home = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.62)
            let base = center ?? home
            ZStack {
                Color.white.opacity(0.001) // touch zone
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1.5))
                    .frame(width: radius * 2, height: radius * 2)
                    .position(base)
                Circle()
                    .fill(RadialGradient(colors: [.white.opacity(0.55), .white.opacity(0.18)], center: .center, startRadius: 2, endRadius: 30))
                    .frame(width: 54, height: 54)
                    .position(x: base.x + knob.x, y: base.y + knob.y)
                Text(label)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.35))
                    .position(x: base.x, y: base.y + radius + 14)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let origin = center ?? value.startLocation
                        if center == nil { center = origin }
                        var dx = value.location.x - origin.x
                        var dy = value.location.y - origin.y
                        let len = sqrt(dx * dx + dy * dy)
                        if len > radius { dx *= radius / len; dy *= radius / len }
                        knob = CGPoint(x: dx, y: dy)
                        onChange(CGPoint(x: dx / radius, y: dy / radius))
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                            knob = .zero
                            center = nil
                        }
                        onChange(.zero)
                    }
            )
        }
    }
}
