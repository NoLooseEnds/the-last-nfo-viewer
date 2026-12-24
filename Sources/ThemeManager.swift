import Cocoa

class ThemeManager {
    static let shared = ThemeManager()
    private static let distributedPreferencesChanged = Notification.Name(
        "com.nle.TheLastNFOViewer.preferencesChanged"
    )
    
    private init() {}
    
    var defaults: UserDefaults {
        return UserDefaults.standard
    }
    
    // MARK: - Appearance Logic
    
    enum ThemeMode {
        case light
        case dark
        case system
    }
    
    var currentMode: ThemeMode {
        let modeString = defaults.string(forKey: Constants.Defaults.appearanceMode) ?? "System"
        switch modeString {
        case "Light": return .light
        case "Dark": return .dark
        default: return .system
        }
    }
    
    var isEffectiveDark: Bool {
        switch currentMode {
        case .dark: return true
        case .light: return false
        case .system:
            return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }
    
    func applyAppearance(to window: NSWindow?) {
        guard let window = window else { return }
        
        switch currentMode {
        case .dark:
            window.appearance = NSAppearance(named: .darkAqua)
        case .light:
            window.appearance = NSAppearance(named: .aqua)
        case .system:
            window.appearance = nil // Follow system
        }
    }
    
    func setAppearanceMode(_ mode: String) {
        guard defaults.string(forKey: Constants.Defaults.appearanceMode) != mode else { return }

        defaults.set(mode, forKey: Constants.Defaults.appearanceMode)
        
        notifyPreferencesChanged([.appearance])
    }
    
    func toggleDarkMode() {
        let newMode: String
        let current = currentMode
        
        // If system, toggle to opposite of current effective appearance
        if current == .system {
            newMode = isEffectiveDark ? "Light" : "Dark"
        } else if current == .dark {
            newMode = "Light"
        } else {
            newMode = "Dark"
        }
        
        setAppearanceMode(newMode)
    }
    
    // MARK: - Font Management
    
    func increaseFontSize() {
        let currentSize = Constants.FontSize.normalized(
            defaults.double(forKey: Constants.Defaults.fontSize)
        )
        let size = min(currentSize + 1.0, Constants.FontSize.maximum)
        
        defaults.set(size, forKey: Constants.Defaults.fontSize)
        notifyPreferencesChanged([.contentMetrics])
    }
    
    func decreaseFontSize() {
        let currentSize = Constants.FontSize.normalized(
            defaults.double(forKey: Constants.Defaults.fontSize)
        )
        let size = max(currentSize - 1.0, Constants.FontSize.minimum)
        
        defaults.set(size, forKey: Constants.Defaults.fontSize)
        notifyPreferencesChanged([.contentMetrics])
    }
    
    func resetFontSize() {
        defaults.set(Constants.FontSize.defaultValue, forKey: Constants.Defaults.fontSize)
        notifyPreferencesChanged([.contentMetrics])
    }
    
    // MARK: - Shared Config (Workaround for App Groups)
    
    private func getRealHomeDirectory() -> URL? {
        if let pw = getpwuid(getuid()), let homeDir = String(validatingUTF8: pw.pointee.pw_dir) {
            return URL(fileURLWithPath: homeDir)
        }
        return nil
    }

    private func sharedColors(isDark: Bool) -> [String: String] {
        let keys = ThemeColorKeys(isDark: isDark)
        var colors: [String: String] = [:]
        colors["textColor"] = savedColor(forKey: keys.text).map(hexString(from:))
        colors["backgroundColor"] = savedColor(forKey: keys.background).map(hexString(from:))
        return colors
    }

    private func exportSharedConfig() {
        let config: [String: Any] = [
            "fontName": defaults.string(forKey: Constants.Defaults.fontName) ?? "More Perfect DOS VGA",
            "fontSize": Constants.FontSize.normalized(
                defaults.double(forKey: Constants.Defaults.fontSize)
            ),
            "appearanceMode": defaults.string(forKey: Constants.Defaults.appearanceMode) ?? "System",
            "textAlignment": defaults.string(forKey: Constants.Defaults.textAlignment) ?? "Center",
            "highlightLinks": defaults.bool(forKey: Constants.Defaults.highlightLinks),
            // Quick Look can follow system appearance while the app is closed.
            "lightColors": sharedColors(isDark: false),
            "darkColors": sharedColors(isDark: true),
            "linkColor": hexString(from: linkColor),
            "selectionColor": hexString(from: selectionColor),
            "hasCustomLinkColor": defaults.object(forKey: Constants.Defaults.linkColor) != nil,
            "hasCustomSelectionColor": defaults.object(forKey: Constants.Defaults.selectionColor) != nil
        ]
        
        guard let home = getRealHomeDirectory() else { return }
        let url = home.appendingPathComponent(".the-last-nfo-viewer.json")
        
        do {
            let data = try JSONSerialization.data(withJSONObject: config, options: .prettyPrinted)
            try data.write(to: url, options: .atomic)
            DistributedNotificationCenter.default.post(
                name: Self.distributedPreferencesChanged,
                object: nil
            )
        } catch {
            print("Failed to write shared config: \(error)")
        }
    }
    
    private func hexString(from color: NSColor) -> String {
        guard let rgbColor = color.usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int(round(rgbColor.redComponent * 255))
        let g = Int(round(rgbColor.greenComponent * 255))
        let b = Int(round(rgbColor.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
    
    func notifyPreferencesChanged(_ changes: Set<PreferenceChange>) {
        guard !changes.isEmpty else { return }

        if !changes.isDisjoint(with: [.appearance, .contentMetrics, .contentPresentation]) {
            exportSharedConfig()
        }
        NotificationCenter.default.post(
            name: Constants.Notifications.preferencesChanged,
            object: nil,
            userInfo: PreferenceChange.userInfo(for: changes)
        )
    }

    func synchronizeSharedConfig() {
        exportSharedConfig()
    }
    
    // MARK: - Color Resolution
    
    var colorKeys: ThemeColorKeys {
        ThemeColorKeys(isDark: isEffectiveDark)
    }

    private func savedColor(forKey key: String) -> NSColor? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data)
    }

    var textColor: NSColor {
        savedColor(forKey: colorKeys.text) ?? (isEffectiveDark ? .white : .black)
    }
    
    var backgroundColor: NSColor {
        savedColor(forKey: colorKeys.background) ?? (isEffectiveDark ? .black : .white)
    }
    
    var linkColor: NSColor {
        savedColor(forKey: Constants.Defaults.linkColor) ?? .blue
    }
    
    var selectionColor: NSColor {
        savedColor(forKey: Constants.Defaults.selectionColor) ?? .selectedTextBackgroundColor
    }
}
