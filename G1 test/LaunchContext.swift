//
//  LaunchContext.swift
//  G1 test
//
//  How the app was started.
//

import Foundation

enum LaunchContext {
    /// True when Xcode launched the app only to host unit tests. (UI tests
    /// launch the app normally, so this is false there.)
    static func isUnitTestHost(
        _ environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        environment["XCTestConfigurationFilePath"] != nil
    }
}
