import AppKit

/// Answers "which displays are showing a native fullscreen Space right now?"
///
/// Asks the window server for the Space in front and then for that Space's
/// type. Nothing is remembered between calls, so the answer cannot go stale.
struct FullscreenSpaceQuery {

    /// The window server uses 0 for "no such Space".
    static let noSpace: UInt64 = 0
    /// Type the window server gives a native fullscreen Space.
    static let fullscreenType: Int32 = 4

    /// The Space in front when one Space spans every display.
    let activeSpace: () -> UInt64
    /// The Space in front on one display.
    let currentSpace: (CGDirectDisplayID) -> UInt64
    let spaceType: (UInt64) -> Int32

    /// Nil means the window server gave no usable answer, which callers must
    /// not treat as "no fullscreen".
    func fullscreenDisplays(among ids: [CGDirectDisplayID], separateSpaces: Bool) -> Set<CGDirectDisplayID>? {
        guard separateSpaces else {
            let space = activeSpace()
            guard space != Self.noSpace else { return nil }
            return isFullscreen(space) ? Set(ids) : []
        }

        let known = ids
            .map { (id: $0, space: currentSpace($0)) }
            .filter { $0.space != Self.noSpace }
        guard !known.isEmpty else { return nil }
        return Set(known.filter { isFullscreen($0.space) }.map(\.id))
    }

    private func isFullscreen(_ space: UInt64) -> Bool {
        spaceType(space) == Self.fullscreenType
    }
}

// MARK: - Window server

extension FullscreenSpaceQuery {

    /// Backed by private window-server functions. They are looked up at runtime,
    /// so this is nil, not a launch failure, on a macOS that removes them.
    static let live: FullscreenSpaceQuery? = {
        typealias MainConnection = @convention(c) () -> Int32
        typealias ActiveSpace = @convention(c) (Int32) -> UInt64
        typealias DisplaySpace = @convention(c) (Int32, CFString) -> UInt64
        typealias SpaceType = @convention(c) (Int32, UInt64) -> Int32

        guard let process = dlopen(nil, RTLD_LAZY),
              let mainConnection = dlsym(process, "CGSMainConnectionID"),
              let activeSpace = dlsym(process, "CGSGetActiveSpace"),
              let displaySpace = dlsym(process, "CGSManagedDisplayGetCurrentSpace"),
              let spaceType = dlsym(process, "CGSSpaceGetType")
        else { return nil }

        let connection = unsafeBitCast(mainConnection, to: MainConnection.self)()
        let getActiveSpace = unsafeBitCast(activeSpace, to: ActiveSpace.self)
        let getDisplaySpace = unsafeBitCast(displaySpace, to: DisplaySpace.self)
        let getSpaceType = unsafeBitCast(spaceType, to: SpaceType.self)

        return FullscreenSpaceQuery(
            activeSpace: { getActiveSpace(connection) },
            currentSpace: { displayID in
                guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
                      let name = CFUUIDCreateString(nil, uuid) else { return noSpace }
                return getDisplaySpace(connection, name)
            },
            spaceType: { getSpaceType(connection, $0) }
        )
    }()
}
