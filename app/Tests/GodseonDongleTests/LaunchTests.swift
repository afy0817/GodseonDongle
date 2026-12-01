// SPDX-FileCopyrightText: 2026 GodSeon
// SPDX-License-Identifier: MIT

import AppKit
import XCTest
@testable import GodseonDongle

/// Login-item background launch detection and its UserDefaults key (GodseonDongleApp.swift).
final class LaunchTests: XCTestCase {
    private func openAppEvent(propData: OSType? = nil, eventID: AEEventID = AEEventID(kAEOpenApplication)) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kCoreEventClass),
            eventID: eventID,
            targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        if let propData {
            event.setParam(NSAppleEventDescriptor(enumCode: propData), forKeyword: AEKeyword(keyAEPropData))
        }
        return event
    }

    private func scratchDefaults() throws -> UserDefaults {
        let suite = "GodseonDongleTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testLoginItemEvent() {
        XCTAssertFalse(Launch.isLoginItemEvent(nil))
        XCTAssertFalse(Launch.isLoginItemEvent(openAppEvent()), "normal open has no propData")
        XCTAssertTrue(Launch.isLoginItemEvent(openAppEvent(propData: OSType(keyAELaunchedAsLogInItem))))
        XCTAssertFalse(Launch.isLoginItemEvent(openAppEvent(propData: OSType(keyAELaunchedAsServiceItem))))
        XCTAssertFalse(Launch.isLoginItemEvent(openAppEvent(propData: OSType(keyAELaunchedAsLogInItem),
                                                            eventID: AEEventID(kAEOpenDocuments))))
    }

    func testShouldStartInBackground() throws {
        let defaults = try scratchDefaults()
        let loginEvent = openAppEvent(propData: OSType(keyAELaunchedAsLogInItem))
        let normalEvent = openAppEvent()

        XCTAssertFalse(Launch.isBackgroundEnabled(defaults: defaults), "off by default")
        XCTAssertFalse(Launch.shouldStartInBackground(event: loginEvent, defaults: defaults))
        XCTAssertFalse(Launch.shouldStartInBackground(event: normalEvent, defaults: defaults))

        Launch.setBackgroundEnabled(true, defaults: defaults)
        XCTAssertTrue(Launch.isBackgroundEnabled(defaults: defaults))
        XCTAssertEqual(defaults.object(forKey: Launch.backgroundKey) as? Bool, true)
        XCTAssertTrue(Launch.shouldStartInBackground(event: loginEvent, defaults: defaults))
        XCTAssertFalse(Launch.shouldStartInBackground(event: normalEvent, defaults: defaults), "manual launch opens the window")
        XCTAssertFalse(Launch.shouldStartInBackground(event: nil, defaults: defaults))

        Launch.setBackgroundEnabled(false, defaults: defaults)
        XCTAssertFalse(Launch.isBackgroundEnabled(defaults: defaults))
        XCTAssertNil(defaults.object(forKey: Launch.backgroundKey), "the default leaves no key")
        XCTAssertFalse(Launch.shouldStartInBackground(event: loginEvent, defaults: defaults))
    }
}
