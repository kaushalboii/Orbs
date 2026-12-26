import SwiftUI

/// Minimal native macOS HIG Liquid Glass options popover.
/// Zero duplicate controls — `Remove Background` lives on the bottom bar, and
/// `Open at Pointer` / `Open at Login` / `Show in Dock` live in the Menu Bar.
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
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("\(options.qualityPercent)%")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Slider(value: $options.quality, in: 0.1...1.0, step: 0.05)
                    .tint(Color.primary)
                    .controlSize(.small)

                Text("Applies to lossy formats.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Divider()

            // Image Size
            VStack(alignment: .leading, spacing: 6) {
                Text("Image Size")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)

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

            // Preserve Metadata
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Preserve Metadata")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Keep camera and location data")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Preserve Metadata", isOn: $options.preserveMetadata)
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
                        .foregroundStyle(.primary)
                    Spacer()
                    Button("Show in Finder") {
                        preferences.openAllottedFolderInFinder()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(preferences.saveLocationMode.shortLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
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

            // Appearance
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Glass Style")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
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
                        .foregroundStyle(.primary)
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

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Reduced Glass")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Lighter appearance for older Macs")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("Reduced Glass", isOn: $preferences.lowPowerGlass)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
        }
        .padding(16)
        .frame(width: 276)
    }
}
