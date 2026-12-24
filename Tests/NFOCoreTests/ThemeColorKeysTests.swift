import Foundation
import XCTest
@testable import NFOCore

final class ThemeColorKeysTests: XCTestCase {
    func testMigrationMovesColorsOnlyToTheActiveAppearance() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let light = ThemeColorKeys(isDark: false)
        let dark = ThemeColorKeys(isDark: true)
        let text = Data([1])
        let background = Data([2])
        defaults.set(text, forKey: Constants.Defaults.textColor)
        defaults.set(background, forKey: Constants.Defaults.backgroundColor)

        dark.migrateLegacyColors(in: defaults)
        light.migrateLegacyColors(in: defaults)

        XCTAssertEqual(defaults.data(forKey: dark.text), text)
        XCTAssertEqual(defaults.data(forKey: dark.background), background)
        XCTAssertNil(defaults.data(forKey: light.text))
        XCTAssertNil(defaults.data(forKey: light.background))
        XCTAssertNil(defaults.data(forKey: Constants.Defaults.textColor))
        XCTAssertNil(defaults.data(forKey: Constants.Defaults.backgroundColor))
    }

    func testMigrationPreservesAnExistingThemeOverride() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let light = ThemeColorKeys(isDark: false)
        defaults.set(Data([1]), forKey: Constants.Defaults.textColor)
        defaults.set(Data([2]), forKey: light.text)

        light.migrateLegacyColors(in: defaults)

        XCTAssertEqual(defaults.data(forKey: light.text), Data([2]))
        XCTAssertNil(defaults.data(forKey: Constants.Defaults.textColor))
    }
}
