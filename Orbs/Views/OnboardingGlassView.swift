import SwiftUI

/// Minimal, weightless first-run Liquid Glass onboarding card.
/// Asks the user to allot their default save location and highlights the global **⌃⌘O** Orbit hotkey.
public struct OnboardingGlassView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var preferences: AppPreferences
    public let onFinish: () -> Void

    public init(preferences: AppPreferences, onFinish: @escaping () -> Void) {
        self.preferences = preferences
        self.onFinish = onFinish
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Luminous floating header icon (single outer glass card — avoid nested glass clipping)
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06))
                    .frame(width: 52, height: 52)
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.16), lineWidth: 0.6))
                Image(systemName: "camera.aperture")
                    .font(.system(size: 24, weight: .ultraLight))
                    .foregroundStyle(Color.primary.opacity(0.92))
            }

            VStack(spacing: 4) {
                Text("Welcome to Orbs")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.primary)

                Text("Choose a default destination for converted files.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.center)
            }

            // Allotted Save Location choices
            VStack(spacing: 8) {
                locationRow(
                    title: "Downloads/Orbs",
                    subtitle: "Default destination folder",
                    icon: "folder.badge.plus",
                    isSelected: isDefaultSelected
                ) {
                    preferences.saveLocationMode = .defaultOrbsFolder
                }

                locationRow(
                    title: "Same as Original",
                    subtitle: "Next to each source file",
                    icon: "doc.on.doc",
                    isSelected: isSameAsSourceSelected
                ) {
                    preferences.saveLocationMode = .sameAsSource
                }

                locationRow(
                    title: customTitle,
                    subtitle: customSubtitle,
                    icon: "folder",
                    isSelected: isCustomSelected
                ) {
                    _ = preferences.pickCustomSaveFolder()
                }
            }

            // Global Hotkey callout
            HStack(spacing: 7) {
                Image(systemName: "command")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.secondary)
                Text("Show or hide Orbs anytime with")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.secondary)
                Text("⌃⌘O")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08)))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.16), lineWidth: 0.5))
            }

            // Primary Continue button (native macOS 26 .buttonStyle(.glassProminent))
            Button(action: {
                preferences.hasCompletedSetup = true
                onFinish()
            }) {
                Text("Continue")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
            }
            .orbsGlassButton(prominent: true, lowPower: preferences.effectiveLowPower)
            .controlSize(.large)
            .tint(Color.primary)
        }
        .padding(20)
        .frame(width: 316)
        .orbsLiquidGlass(
            in: RoundedRectangle(cornerRadius: 28, style: .continuous),
            style: .regular,
            interactive: false,
            emphasis: 0.14
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14),
            radius: 34,
            x: 0,
            y: 14
        )
    }

    private var isDefaultSelected: Bool {
        if case .defaultOrbsFolder = preferences.saveLocationMode { return true }
        return false
    }

    private var isSameAsSourceSelected: Bool {
        if case .sameAsSource = preferences.saveLocationMode { return true }
        return false
    }

    private var isCustomSelected: Bool {
        if case .customFolder = preferences.saveLocationMode { return true }
        return false
    }

    private var customTitle: String {
        if case .customFolder(let url) = preferences.saveLocationMode {
            return url.lastPathComponent.isEmpty ? "Custom Folder" : url.lastPathComponent
        }
        return "Choose…"
    }

    private var customSubtitle: String {
        if case .customFolder(let url) = preferences.saveLocationMode {
            return url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        }
        return "Pick any location on your Mac"
    }

    @ViewBuilder
    private func locationRow(
        title: String,
        subtitle: String,
        icon: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .light))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary.opacity(0.45))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(isSelected ? (colorScheme == .dark ? 0.16 : 0.09) : (colorScheme == .dark ? 0.06 : 0.03)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isSelected ? 0.34 : 0.10), lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
    }
}
