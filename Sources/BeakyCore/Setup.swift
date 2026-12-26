import Foundation

/// What has to happen before Beaky can do its job. Everything else is optional and lives in Settings.
public enum SetupStep: Int, Sendable {
    case history = 1, paste, tryIt

    /// Saved in place of a step once setup is over. Never change these numbers, since they are on people's Macs.
    public static let done = 4

    /// Where a person is. The first step is left out on a new Mac, where the Keychain has nothing to ask.
    public func place(historyAsked: Bool) -> String {
        historyAsked ? "Step \(rawValue) of 3" : "Step \(max(rawValue - 1, 1)) of 2"
    }

    /// Nothing to ask for when macOS already allows pasting.
    public static func arriving(at step: SetupStep?, canPaste: Bool) -> SetupStep? {
        step == .paste && canPaste ? .tryIt : step
    }
}
