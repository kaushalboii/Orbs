import SwiftUI

/// Native macOS HIG Liquid Glass options popover matching Finder's "Convert Image" terminology
/// and exact SF Pro macOS font hierarchy (`13pt` labels, `11pt` captions, `276pt` width).
public struct OptionsPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var options: ConversionOptions
    @Bindable public var preferences: AppPreferences

    public init(options: Binding<ConversionOptions>, preferences: AppPreferences) {
        self._options = options
        self.preferences = preferences
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Quality
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Quality")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text("\(options.qualityPercent)%")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                }

                Slider(value: $options.quality, in: 0.1...1.0, step: 0.05)
                    .tint(Color.primary)
                    .controlSize(.small)

                Text("Used for JPG, HEIC, AVIF, WEBP, and JP2.")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.secondary)
            }

            Divider()

            // Size
            VStack(alignment: .leading, spacing: 6) {
                Text("Image Size")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.primary)

                Picker("Image Size", selection: $options.resizePreset) {
                    ForEach(ResizePreset.allCases) { preset in
                        Text(preset.label).tag(preset)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
            }

            Divider()

            // Preserve Metadata (exact macOS Finder wording)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Preserve Metadata")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Text("EXIF, location, and camera details")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Preserve Metadata", isOn: $options.preserveMetadata)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            Divider()

            // Remove Background (exact macOS Finder Quick Action wording)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Remove Background")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Text("Processed on device with Vision")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Remove Background", isOn: $options.removeBackground)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            Divider()

            // Destination
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Destination")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Button("Show in Finder") {
                        preferences.openAllottedFolderInFinder()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.secondary)
                }

                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.secondary)
                    Text(preferences.saveLocationMode.shortLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Spacer()
                    Menu("Change…") {
                        Button("Downloads/Orbs") {
                            preferences.saveLocationMode = .defaultOrbsFolder
                        }
                        Button("Same as Original") {
                            preferences.saveLocationMode = .sameAsSource
                        }
                        Divider()
                        Button("Choose…") {
                            _ = preferences.pickCustomSaveFolder()
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                )
            }

            Divider()

            // Appearance & Customization (Glass Style, Size, Idle Opacity, Low-Power)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Glass Style")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Picker("Glass Style", selection: $preferences.glassPreset) {
                        ForEach(OrbGlassPreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .frame(width: 158)
                }

                HStack {
                    Text("Orb Size")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Picker("Orb Size", selection: $preferences.orbSize) {
                        ForEach(OrbSizePreset.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .frame(width: 112)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Idle Opacity")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Text("\(Int((preferences.idleOpacity * 100).rounded()))%")
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(Color.secondary)
                    }
                    Slider(value: $preferences.idleOpacity, in: 0.45...1.0, step: 0.05)
                        .tint(Color.primary)
                        .controlSize(.small)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Low-Power Glass")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.primary)
                        Text("Lighter rendering for older or Intel Macs")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.secondary)
                    }
                    Spacer()
                    Toggle("Low-Power Glass", isOn: $preferences.lowPowerGlass)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            Divider()

            // Keyboard Shortcut
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("Keyboard Shortcut")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.primary)
                        Text("⌃⌘O")
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: false, emphasis: 0.0)
                    }
                    Text(preferences.summonAtCursor ? "Opens at pointer position" : "Opens at last position")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("Opens at pointer position", isOn: $preferences.summonAtCursor)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 276)
        // Native macOS 26 .popover already provides Liquid Glass; avoid double-stacking glass layers.
    }
}
