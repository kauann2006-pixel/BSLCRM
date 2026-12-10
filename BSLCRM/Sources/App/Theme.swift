import SwiftUI
import UIKit

/// Cores do Fazedor de Orçamento BSL: preto com vermelho.
enum Theme {
    static let background = Color(hex: "#111111")
    static let sidebar = Color(hex: "#0b0b0b")
    static let panel = Color(hex: "#1b1b1d")
    static let panelRaised = Color(hex: "#242427")
    static let card = Color(hex: "#2a2a2e")
    static let line = Color.white.opacity(0.08)
    static let text = Color(hex: "#f0f2f5")
    static let muted = Color(hex: "#aeb7c4")
    static let red = Color(hex: "#ff3345")
    static let redDark = Color(hex: "#d92232")

    static let redGradient = LinearGradient(colors: [Color(hex: "#ff3345"), Color(hex: "#d92232")],
                                            startPoint: .topLeading, endPoint: .bottomTrailing)

    static let palette = ["#ff3345", "#ff8a3d", "#ffd23f", "#35c759", "#3fa7ff", "#af52de",
                          "#ff2d92", "#64d2ff", "#30d158", "#ff9f0a", "#bf5af2", "#8e8e93"]
}

extension Color {
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        if value.count == 3 { value = value.map { "\($0)\($0)" }.joined() }
        let number = UInt64(value.prefix(6), radix: 16) ?? 0xff3345
        self.init(red: Double((number >> 16) & 0xff) / 255,
                  green: Double((number >> 8) & 0xff) / 255,
                  blue: Double(number & 0xff) / 255)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02x%02x%02x", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

/// Botão vermelho padrão.
struct RedButtonStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: sz(compact ? 14 : 15), weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, sz(compact ? 12 : 16))
            .padding(.vertical, sz(compact ? 7 : 10))
            .background(Theme.redGradient.opacity(configuration.isPressed ? 0.75 : 1))
            .clipShape(RoundedRectangle(cornerRadius: sz(10), style: .continuous))
    }
}

/// Botão escuro (secundário).
struct DarkButtonStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: sz(compact ? 14 : 15), weight: .medium))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, sz(compact ? 12 : 16))
            .padding(.vertical, sz(compact ? 7 : 10))
            .background(Theme.panelRaised.opacity(configuration.isPressed ? 0.7 : 1))
            .overlay(RoundedRectangle(cornerRadius: sz(10), style: .continuous).stroke(Theme.line))
            .clipShape(RoundedRectangle(cornerRadius: sz(10), style: .continuous))
    }
}

struct ColorDot: View {
    var hex: String
    var size: CGFloat = 10
    var body: some View {
        Circle().fill(Color(hex: hex)).frame(width: size, height: size)
    }
}

/// Aviso curto que aparece embaixo da tela.
struct Toast: Identifiable, Equatable {
    let id = UUID()
    var message: String
    var isError = false
}

@MainActor
final class ToastCenter: ObservableObject {
    @Published var current: Toast?
    private var hideTask: Task<Void, Never>?

    func show(_ message: String, error: Bool = false) {
        current = Toast(message: message, isError: error)
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }
}

struct ToastView: View {
    let toast: Toast
    var body: some View {
        HStack(spacing: sz(10)) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(toast.isError ? Theme.red : Color(hex: "#35c759"))
            Text(toast.message).foregroundStyle(Theme.text).font(.system(size: sz(15), weight: .medium))
        }
        .padding(.horizontal, sz(18))
        .padding(.vertical, sz(12))
        .background(Theme.panelRaised)
        .overlay(Capsule().stroke(toast.isError ? Theme.red.opacity(0.6) : Theme.line))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
    }
}

/// Tamanho da interface do app (Ajustes → Tamanho). 1 = 100%.
enum UIScale {
    static let key = "bsl.uiScale"
    static let presets: [Double] = [0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
    static private(set) var factor: CGFloat = CGFloat(UserDefaults.standard.object(forKey: key) as? Double ?? 1)

    static func apply(_ value: Double) {
        factor = CGFloat(min(max(value, 0.6), 1.6))
    }
}

/// Medida escalada pelo tamanho escolhido em Ajustes.
func sz(_ value: CGFloat) -> CGFloat { value * UIScale.factor }
