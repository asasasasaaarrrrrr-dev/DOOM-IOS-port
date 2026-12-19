
import SwiftUI
import UIKit

/// Touch handling is performed by UIKit so DOWN/UP are delivered reliably.
struct ActionButton: View {
    let title: String
    let systemImage: String?
    var size: CGFloat = 65
    var tint: Color = .white
    let onPress: (Bool) -> Void

    @State private var pressed = false
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        ZStack {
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

            ActionTouchCapture { isPressed in
                guard pressed != isPressed else { return }
                pressed = isPressed

                if isPressed {
                    haptic.impactOccurred()
                }

                onPress(isPressed)
            }
            .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .animation(.easeOut(duration: 0.08), value: pressed)
        .onDisappear {
            if pressed {
                pressed = false
                onPress(false)
            }
        }
    }
}

private struct ActionTouchCapture: UIViewRepresentable {
    let onPress: (Bool) -> Void

    func makeUIView(context: Context) -> ActionTouchView {
        let view = ActionTouchView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = false
        view.onPress = onPress
        return view
    }

    func updateUIView(_ uiView: ActionTouchView, context: Context) {
        uiView.onPress = onPress
    }
}

private final class ActionTouchView: UIView {
    var onPress: ((Bool) -> Void)?
    private var isDown = false

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isDown else { return }
        isDown = true
        onPress?(true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        let inside = bounds.insetBy(dx: -8, dy: -8)
            .contains(touch.location(in: self))

        if isDown && !inside {
            isDown = false
            onPress?(false)
        } else if !isDown && inside {
            isDown = true
            onPress?(true)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        releaseTouch()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        releaseTouch()
    }

    private func releaseTouch() {
        guard isDown else { return }
        isDown = false
        onPress?(false)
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
