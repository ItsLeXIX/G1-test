//
//  LaunchContextTests.swift
//  G1 testTests
//

import Testing
@testable import G1_test

@Suite("LaunchContext")
struct LaunchContextTests {
    /// Runs inside the real host app, so it fails if Xcode ever stops setting
    /// the variable and the app would start using StoreKit during tests.
    @Test func thisRunIsRecognised() {
        #expect(LaunchContext.isUnitTestHost())
    }

    @Test func aNormalLaunchIsNotATestHost() {
        let normal = LaunchContext.isUnitTestHost([:])
        #expect(!normal)
    }
}
