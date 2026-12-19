```swift
import SwiftUI
import UIKit

/// Hold-to-press button that sends key down on touch and key up on release.
struct ActionButton: View {
    let title: String
    let systemImage: String?
    var size: CGFloat = 64
    var tint: Color = .white
    let onPress: (Bool) -> Void

    @State private var pressed = false
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        VStack(spacing: 2) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.32, weight: .bold))
            }

            Text(title)
                .font(.system(size: max(9, size * 0.16), weight: .heavy, design: .rounded))
                .tracking(1)
        }
        .foregroundStyle(tint)
        .frame(width: size, height: size)
        .background(Circle().fill(tint.opacity(pressed ? 0.45 : 0.14)))
        .overlay(Circle().stroke(tint.opacity(0.5), lineWidth: 1.5))
        .scaleEffect(pressed ? 0.92 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !pressed else { return }
                    pressed = true
                    haptic.impactOccurred()
                    onPress(true)
                }
                .onEnded { _ in
                    pressed = false
                    onPress(false)
                }
        )
        .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

/// Small capsule button for menu/system keys (tap = press + release).
struct KeyCapsule: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.12)))
                .overlay(Capsule().stroke(Color.white.opacity(0.25)))
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// Animation when a button is pressed.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
```