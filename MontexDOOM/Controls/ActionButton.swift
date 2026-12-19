
import SwiftUI
import UIKit

/// Sends key-down immediately on touch and key-up on release.
struct ActionButton: View {
    let title: String
    let systemImage: String?
    var size: CGFloat = 65
    var tint: Color = .white
    let onPress: (Bool) -> Void

    @State private var pressed = false
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        VStack(spacing: 7) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .medium))
            }

            Text(title)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(tint.opacity(0.9))
        .frame(width: size, height: size)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.white.opacity(0.045))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.38),
                                    .white.opacity(0.08),
                                    .white.opacity(0.2)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
        }
        .scaleEffect(pressed ? 0.94 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !pressed else { return }

                    pressed = true
                    haptic.impactOccurred()
                    onPress(true)
                }
                .onEnded { _ in
                    guard pressed else { return }

                    pressed = false
                    onPress(false)
                }
        )
        .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

/// Small capsule button for menu/system keys.
struct KeyCapsule: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(Color.white.opacity(0.12))
                )
                .overlay(
                    Capsule().stroke(Color.white.opacity(0.25))
                )
        }
        .buttonStyle(PressScaleStyle())
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
