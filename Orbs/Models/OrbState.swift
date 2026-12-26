import Foundation

/// Live progress snapshot reported while a conversion batch runs.
public struct ConversionProgress: Sendable, Equatable {
    public let targetFormat: ConversionFormat
    public let completedCount: Int
    public let totalCount: Int
    /// Normalized progress value in `0.0 ... 1.0`.
    public var fraction: Double {
        guard totalCount > 0 else { return 0 }
        return min(max(Double(completedCount) / Double(totalCount), 0), 1)
    }

    public var percentage: Int {
        Int((fraction * 100.0).rounded())
    }

    public var batchLabel: String {
        "\(completedCount) / \(totalCount)"
    }

    public init(targetFormat: ConversionFormat, completedCount: Int, totalCount: Int) {
        self.targetFormat = targetFormat
        self.completedCount = completedCount
        self.totalCount = totalCount
    }
}

    /// Outcome of converting a single source file into a target format.
public struct ConversionResult: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let sourceURL: URL
    public let outputURL: URL
    public let targetFormat: ConversionFormat
    public let inputBytes: Int64
    public let outputBytes: Int64

    public init(
        id: UUID = UUID(),
        sourceURL: URL,
        outputURL: URL,
        targetFormat: ConversionFormat,
        inputBytes: Int64,
        outputBytes: Int64
    ) {
        self.id = id
        self.sourceURL = sourceURL
        self.outputURL = outputURL
        self.targetFormat = targetFormat
        self.inputBytes = inputBytes
        self.outputBytes = outputBytes
    }
}

public extension Array where Element == ConversionResult {
    /// Human-readable net space change across a completed batch (e.g. `−64%` or `+12%`).
    var spaceDeltaLabel: String? {
        let totalIn = reduce(Int64(0)) { $0 + $1.inputBytes }
        let totalOut = reduce(Int64(0)) { $0 + $1.outputBytes }
        guard totalIn > 0, totalOut > 0 else { return nil }
        let pct = Int((((Double(totalOut) - Double(totalIn)) / Double(totalIn)) * 100.0).rounded())
        if pct == 0 { return "0%" }
        return pct < 0 ? "−\(abs(pct))%" : "+\(pct)%"
    }
}

/// Explicit UI state machine driving the entire Orbs radial-wheel experience.
public enum OrbState: Sendable, Equatable {
    case idle
    case hoveringFiles
    case ready([FileItem])
    case converting(ConversionProgress)
    case completed([ConversionResult])
    case error(String)

    /// True when the radial wheel should be expanded around the center orb.
    public var isWheelExpanded: Bool {
        if case .ready = self { return true }
        return false
    }

    public var isHovering: Bool {
        if case .hoveringFiles = self { return true }
        return false
    }

    public var isConverting: Bool {
        if case .converting = self { return true }
        return false
    }

    public var isCompleted: Bool {
        if case .completed = self { return true }
        return false
    }

    public var errorMessage: String? {
        if case .error(let message) = self { return message }
        return nil
    }

    public var readyFiles: [FileItem] {
        if case .ready(let files) = self { return files }
        return []
    }

    public var completedResults: [ConversionResult] {
        if case .completed(let results) = self { return results }
        return []
    }
}
