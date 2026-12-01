// swift-tools-version: 5.9

// Swift Playgrounds app package. Open this folder in Swift Playgrounds on iPad.
// Before uploading to TestFlight, open App Settings in Playgrounds and choose your team
// and a bundle ID of your own (for example com.yourname.familytimer).

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Family Timer",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "Family Timer",
            targets: ["AppModule"],
            bundleIdentifier: "com.example.familytimer",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .clock),
            accentColor: .presetColor(.teal),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
