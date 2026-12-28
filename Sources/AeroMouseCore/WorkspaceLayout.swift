/// Every monitor's workspaces, in AeroSpace's order.
public struct WorkspaceLayout: Equatable, Sendable {
    public static let listFormat =
        "%{monitor-appkit-nsscreen-screens-id} %{workspace-is-visible} %{workspace-is-focused} %{workspace}"

    private struct Workspace: Equatable {
        let screen: Int
        let isVisible: Bool
        let isFocused: Bool
        let name: String
    }

    private let workspaces: [Workspace]

    /// Parses `aerospace list-workspaces --monitor all --format listFormat`.
    public init(listOutput: String) {
        workspaces = listOutput.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 3)
            guard parts.count == 4, let screen = Int(parts[0]) else { return nil }
            return Workspace(screen: screen, isVisible: parts[1] == "true", isFocused: parts[2] == "true", name: String(parts[3]))
        }
    }

    /// The neighbour of the screen's visible workspace, wrapping around within that screen.
    /// `screen` is a 1-based index into `NSScreen.screens`.
    public func target(_ direction: Direction, onScreen screen: Int) -> String? {
        let ring = workspaces.filter { $0.screen == screen }
        guard let visible = ring.firstIndex(where: \.isVisible) else { return nil }
        let step = direction == .next ? 1 : ring.count - 1
        return ring[(visible + step) % ring.count].name
    }

    /// The workspaces to focus, in order, to undo a focus jump to another screen after
    /// switching from this layout to `target`. Nil when focus stayed on `screen`.
    public func correction(now: WorkspaceLayout, target: String, onScreen screen: Int) -> [String]? {
        guard let focused = now.workspaces.first(where: \.isFocused), focused.screen != screen else { return nil }
        // The jump may also have replaced what the other screen was showing.
        let replaced = workspaces.filter { old in
            old.isVisible && old.screen == focused.screen && old.name != focused.name
        }
        return replaced.map(\.name) + [target]
    }
}
