import SwiftUI

/// Minimal monochrome options popover for lossy quality, resize preset, and EXIF metadata.
public struct OptionsPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var options: ConversionOptions

    public init(options: Binding<ConversionOptions>) {
        self._options = options
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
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
                .opacity(colorScheme == .dark ? 0.35 : 0.6)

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
                .opacity(colorScheme == .dark ? 0.35 : 0.6)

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
        }
        .padding(14)
        .frame(width: 236)
    }
}
