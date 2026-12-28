/// One monitor's workspaces, in AeroSpace's order.
public struct WorkspaceRing: Equatable, Sendable {
    public static let listFormat = "%{workspace-is-visible} %{workspace}"

    private let names: [String]
    private let visible: Int

    /// Parses `aerospace list-workspaces --format listFormat`.
    public init?(listOutput: String) {
        let rows = listOutput.split(separator: "\n").compactMap { line -> (Bool, String)? in
            let parts = line.split(separator: " ", maxSplits: 1)
            return parts.count == 2 ? (parts[0] == "true", String(parts[1])) : nil
        }
        guard let visible = rows.firstIndex(where: { $0.0 }) else { return nil }
        self.names = rows.map { $0.1 }
        self.visible = visible
    }

    /// Same result as `aerospace workspace --wrap-around next|prev` on that monitor.
    public func target(_ direction: Direction) -> String {
        let step = direction == .next ? 1 : names.count - 1
        return names[(visible + step) % names.count]
    }
}
