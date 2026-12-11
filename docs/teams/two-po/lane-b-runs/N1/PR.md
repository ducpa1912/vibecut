# Introduce a flag-controlled native DuckSuite shell

Draft for lb/n1-native-shell → ducksuite. Source corrections reviewed. Candidate is uncommitted.

## Why

Move Welcome, project selection and Settings onto a native launch path while keeping the existing editor reachable during migration.

## Review order

1. Follow launch selection and startup failure/retry in DuckSuiteApp.swift, LaunchConfiguration.swift and ContentView.swift.
2. Review NativeAPIClient.swift alongside AppModel.swift and NativeAPIClientTests.swift. Check loopback origin, redirect handling and bearer-token handling for reads and mutations.
3. Review NativeShellView.swift, project.yml and NativeShellUITests.swift for native navigation, test target wiring and coverage of supported window sizes.

## Evidence and remaining risk

Tester 04 independently passed source review after the fixture rename and explicit closure captures. All eight Swift files parsed and the reviewed fingerprints matched. Target compilation, XCTest and native UI execution remain open.

## Dispatcher handoff

After B0 releases the shared slot, reserve a native validation window. Have one independent tester verify candidate fingerprints, compile both test targets, run XCTest and isolated XCUITest, exercise startup failure and retry, and confirm the legacy editor opens. Capture 1024×700, 1280×800 and 1440×900. Return failures with the command and observed result. Record evidence, remaining TODOs and next owner, release the slot, then seek Astra sign-off before N2.
