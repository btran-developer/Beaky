/// The manual as one text, for an agent that a person asks about Beaky. `beaky-tray manual` prints it, so it is always the manual of the Beaky that is installed.
/// It holds the same words as the pages on screen and nothing of the person's.
public enum ManualText {
    public static let all = ([about] + ManualPage.allCases.map(page)).joined(separator: "\n\n") + "\n"

    /// The command can't see the person's settings, so it says which shortcut the pages mean.
    static let keys = "Control Command V"

    private static let about = """
        # The manual of Beaky

        Beaky is a clipboard manager for the Mac. This is the whole manual of the version that is installed here, page by page.
        Names between **two stars** are on screen, spelled like that. The person can open the same pages in Beaky: the menu with three dots, then **Manual**.
        The shortcut that opens Beaky is \(keys), unless the person chose another in **Settings**.
        """

    static func page(_ p: ManualPage) -> String {
        let steps = p.steps(keys).enumerated().map { i, step in
            // A fact starts with a short lead on a line of its own.
            let parts = step.split(separator: "\n", maxSplits: 1)
            return (p.inOrder ? "\(i + 1). " : "- ") + (parts.count == 2 ? "\(parts[0]): \(parts[1])" : step)
        }
        let example = p.example.map { "\n\nTo try it: \($0.then)\n\n    \($0.text)" } ?? ""
        return "## \(p.rawValue)\n\n\(p.what)\n\n\(steps.joined(separator: "\n"))\(example)"
    }
}
