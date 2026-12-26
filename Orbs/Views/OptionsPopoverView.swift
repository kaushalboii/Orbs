import SwiftUI

/// Minimal pure Liquid Glass options popover for quality, resize preset, EXIF metadata,
/// allotted default save location, and **⌃⌘O** global overlay hotkey behavior.
public struct OptionsPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var options: ConversionOptions
    @Bindable public var preferences: AppPreferences

    public init(options: Binding<ConversionOptions>, preferences: AppPreferences) {
        self._options = options
        self.preferences = preferences
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            // Lossy Quality Slider
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Quality")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text("\(options.qualityPercent)%")
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                }

                Slider(value: $options.quality, in: 0.1...1.0, step: 0.05)
                    .tint(Color.primary)
                    .controlSize(.small)

                Text("Applies to JPG, WEBP, and HEIC")
                    .font(.system(size: 9.5))
                    .foregroundStyle(Color.secondary.opacity(0.8))
            }

            Divider()
                .opacity(colorScheme == .dark ? 0.32 : 0.55)

            // Resize Preset Segmented Control
            VStack(alignment: .leading, spacing: 6) {
                Text("Resize")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.primary)

                Picker("Resize", selection: $options.resizePreset) {
                    ForEach(ResizePreset.allCases) { preset in
                        Text(preset.label).tag(preset)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
            }

            Divider()
                .opacity(colorScheme == .dark ? 0.32 : 0.55)

            // Metadata Toggle
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Metadata")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Text(options.preserveMetadata ? "Keep EXIF" : "Strip EXIF")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Metadata", isOn: $options.preserveMetadata)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(Color.primary)
            }

            Divider()
                .opacity(colorScheme == .dark ? 0.32 : 0.55)

            // On-Device Vision Background Remover Toggle
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Remove Background")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Text("Apple Vision · 100% offline")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Remove Background", isOn: $options.removeBackground)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(Color.primary)
            }

            Divider()
                .opacity(colorScheme == .dark ? 0.32 : 0.55)

            // Allotted Save Location
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Save To")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Button("Open") {
                        preferences.openAllottedFolderInFinder()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 9.8, weight: .medium))
                    .foregroundStyle(Color.secondary)
                }

                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 10.5, weight: .light))
                        .foregroundStyle(Color.secondary)
                    Text(preferences.saveLocationMode.shortLabel)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Spacer()
                    Menu("Change") {
                        Button("Downloads / Orbs (Default)") {
                            preferences.saveLocationMode = .defaultOrbsFolder
                        }
                        Button("Same as Source") {
                            preferences.saveLocationMode = .sameAsSource
                        }
                        Divider()
                        Button("Choose Folder…") {
                            _ = preferences.pickCustomSaveFolder()
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .font(.system(size: 10, weight: .medium))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .orbsLiquidGlass(in: RoundedRectangle(cornerRadius: 9, style: .continuous), style: .clear, interactive: true, emphasis: 0.08)
            }

            Divider()
                .opacity(colorScheme == .dark ? 0.32 : 0.55)

            // Global Hotkey Row
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("Orbit Hotkey")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.primary)
                        Text("⌃⌘O")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .orbsLiquidGlass(in: Capsule(), style: .clear, interactive: false, emphasis: 0.22)
                    }
                    Text(preferences.summonAtCursor ? "Opens at cursor over any app" : "Opens at last position")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Summon at Cursor", isOn: $preferences.summonAtCursor)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(Color.primary)
            }
        }
        .padding(14)
        .frame(width: 248)
        .orbsLiquidGlass(
            in: RoundedRectangle(cornerRadius: 18, style: .continuous),
            style: .regular,
            interactive: false,
            emphasis: 0.10
        )
    }
}
