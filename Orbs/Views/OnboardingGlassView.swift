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
            // Luminous floating header icon
            ZStack {
                Circle()
                    .fill(Color.clear)
                    .frame(width: 52, height: 52)
                    .orbsLiquidGlass(in: Circle(), style: .clear, interactive: false, emphasis: 0.28)
                Image(systemName: "camera.aperture")
                    .font(.system(size: 24, weight: .ultraLight))
                    .foregroundStyle(Color.primary.opacity(0.92))
            }

            VStack(spacing: 4) {
                Text("Welcome to Orbs")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .tracking(-0.2)
                    .foregroundStyle(Color.primary)

                Text("Choose where converted files are saved.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.center)
            }

            // Allotted Save Location choices
            VStack(spacing: 8) {
                locationRow(
                    title: "Downloads / Orbs",
                    subtitle: "Dedicated clean default folder",
                    icon: "folder.badge.plus",
                    isSelected: isDefaultSelected
                ) {
                    preferences.saveLocationMode = .defaultOrbsFolder
                }

                locationRow(
                    title: "Same as Source",
                    subtitle: "Beside each dropped file",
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
                Text("Summon over any app with")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.secondary)
                Text("⌃⌘O")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .orbsLiquidGlass(in: Capsule(), style: .clear, interactive: false, emphasis: 0.25)
            }

            // Primary Continue button
            Button(action: {
                preferences.hasCompletedSetup = true
                onFinish()
            }) {
                Text("Start with Orbs")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Color.primary.opacity(0.92)))
            }
            .buttonStyle(.plain)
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
        return "Choose Folder…"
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
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium, design: .rounded))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 9.8))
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
            .orbsLiquidGlass(
                in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                style: .clear,
                interactive: true,
                emphasis: isSelected ? 0.36 : 0.04
            )
        }
        .buttonStyle(.plain)
    }
}
