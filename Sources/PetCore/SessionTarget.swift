import Foundation

/// A host identifies an application only. No hook currently identifies a window or a terminal tab.
public struct SessionTarget: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case activate(String)
        case copyPath(String)
        case copyID(String)
    }

    public let sessionID: String
    public let path: String?
    public let host: AgentHost?

    public init(sessionID: String, cwd: String?, host: AgentHost?) {
        self.sessionID = sessionID
        // Resolving a relative path here would silently use Pixel Pet's own working directory.
        path = cwd.flatMap { $0.hasPrefix("/") && !$0.contains("\0") ? $0 : nil }
        self.host = host
    }

    public func action(runningBundleID: String?, windowCount: Int?) -> Action {
        // Hooks identify the app, never which of its windows contains the session.
        if windowCount == 1, let bundle = host?.bundleID, runningBundleID == bundle { return .activate(bundle) }
        return path.map(Action.copyPath) ?? .copyID(sessionID)
    }

    /// Keep a parent and the project, adding ancestors only where the suffix is ambiguous.
    func labels(among peers: [SessionTarget], mode: SessionPaths = .always) -> (path: String?, id: String?) {
        let parts = path?.split(separator: "/") ?? []
        var depth = 2
        let paths = peers.map { $0.path?.split(separator: "/") ?? [] }
        while depth < parts.count && paths.contains(where: {
            $0 != parts && $0.suffix(depth).elementsEqual(parts.suffix(depth))
        }) {
            depth += 1
        }
        let showPath = mode == .always || (mode == .duplicates && peers.count > 1)
        let label = showPath && !parts.isEmpty ? parts.suffix(depth).joined(separator: "/") : nil
        let similar = zip(peers, paths).filter { !showPath || $0.1 == parts }.map { $0.0.sessionID }
        guard similar.count > 1 || path == nil else { return (label, nil) }
        // Time-based UUIDs often share the first several characters.
        var length = 6
        while length < sessionID.count && similar.contains(where: {
            $0 != sessionID && $0.suffix(length) == sessionID.suffix(length)
        }) {
            length += 1
        }
        return (label, String(sessionID.suffix(length)))
    }
}
