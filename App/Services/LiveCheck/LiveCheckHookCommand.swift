#if DEBUG
    import Foundation

    /// One command of the live-check harness (`LiveCheckHook`), read from a distributed notification's `userInfo`
    /// (property-list values: strings and numbers). `nil` when a field is missing or of the wrong type.
    struct LiveCheckHookCommand: Equatable {
        enum Kind: String {
            case key
            case text
            /// UPDATEWAIT / AUTORESUME: the update relaunch as Sparkle runs it (no install; `LiveCheckUpdateRelaunch`).
            case updateRelaunch
            /// Clicks the visible sheet's button titled `characters` (AXPress cannot reach it while the app is
            /// inactive).
            case sheetButton
            /// SPARKLEINSTALL: clicks the button titled `characters` in any visible window, sheets first (Sparkle's own
            /// update windows are not sheets).
            case windowButton
            /// SPARKLEINSTALL: Check for Updates… as the menu item runs it (a user-initiated check of the real
            /// updater).
            case checkForUpdates
            /// CHATIMAGE: pastes the PNG in `characters` (base64) into the Chat composer that has the keyboard, from a
            /// private pasteboard made for it (never the general pasteboard, which is the person's).
            case pasteImage
            /// IMGLINK: a click at the global point "x,y" in `characters`, with `modifierFlags`, handed to the view
            /// under it (`LiveCheckViewClick`).
            case click
        }

        enum Key {
            static let id = "id"
            static let pid = "pid"
            static let kind = "kind"
            static let keyCode = "keyCode"
            static let modifierFlags = "modifierFlags"
            static let characters = "characters"
            static let charactersIgnoringModifiers = "charactersIgnoringModifiers"
        }

        let id: String
        let pid: Int32
        let kind: Kind
        let keyCode: UInt16
        let modifierFlags: UInt
        let characters: String
        let charactersIgnoringModifiers: String

        init?(userInfo: [AnyHashable: Any]?) {
            guard let userInfo,
                  let id = userInfo[Key.id] as? String,
                  let pid = (userInfo[Key.pid] as? NSNumber)?.int32Value,
                  let kind = (userInfo[Key.kind] as? String).flatMap(Kind.init(rawValue:)),
                  let characters = userInfo[Key.characters] as? String
            else { return nil }
            self.id = id
            self.pid = pid
            self.kind = kind
            self.characters = characters
            keyCode = (userInfo[Key.keyCode] as? NSNumber)?.uint16Value ?? 0
            modifierFlags = (userInfo[Key.modifierFlags] as? NSNumber)?.uintValue ?? 0
            charactersIgnoringModifiers = userInfo[Key.charactersIgnoringModifiers] as? String ?? characters
        }
    }
#endif
