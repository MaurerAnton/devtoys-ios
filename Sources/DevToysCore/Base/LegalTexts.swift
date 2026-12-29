// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum LegalTexts {
    public static let upstreamRepoURL = "https://github.com/Cir0cuit/devtoys-android"
    public static let upstreamIssuesURL = "\(upstreamRepoURL)/issues"
    public static let iosRepoURL = "https://github.com/MaurerAnton/devtoys-ios"
    public static let iosIssuesURL = "\(iosRepoURL)/issues"

    public static let license = """
    DevToys iOS is a native Swift and SwiftUI port of DevToys for Android.

    Original Android Application Copyright 2026 Bartlomiej Aleksander Smolnik (Cir0cuit).
    Originally licensed under the Apache License, Version 2.0 (the "License");
    you may not use this file except in compliance with the License.
    You may obtain a copy of the Apache License 2.0 at:

        http://www.apache.org/licenses/LICENSE-2.0

    Unless required by applicable law or agreed to in writing, software
    distributed under the License is distributed on an "AS IS" BASIS,
    WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

    This iOS port is licensed under the GNU Affero General Public License v3.0 only (AGPL-3.0-only).
    You may redistribute and/or modify it under the terms of the AGPL-3.0-only license.

    DevToys for Android is an independent adaptation of DevToys (https://github.com/DevToys-app/DevToys),
    the MIT-licensed developer toolbox for Windows, macOS and Linux. It is not affiliated with or
    endorsed by the DevToys project and shares no code with it.

    Source code: \(upstreamRepoURL) (original) and \(iosRepoURL) (iOS port)
    """

    public static let privacyPolicy = """
    DEVTOYS PRIVACY POLICY

    Last Updated: December 2026

    DevToys is an open-source application. This policy informs you regarding the collection, use,
    and disclosure of personal data when you use the application.

    1. STRICT "ZERO-DATA" STANCE
    The Application is built upon a fundamental commitment to privacy and data minimization. It does
    not collect, process, log, or transmit any personal data, usage analytics, telemetry data, or
    crash reports.

    2. LOCAL PROCESSING ONLY
    All operations and utilities provided by the Application process data strictly and exclusively on
    your local device. Your input data, configurations, and generated outputs never leave your device
    and are never routed through any server or third-party infrastructure.

    3. NO DATA COLLECTION OR SHARING
    Because the Application does not collect any data, there is no data sharing, selling, or
    distribution to third parties, advertisers, or analytics providers. Your behavior is not tracked.

    4. DEVICE PERMISSIONS
    The Application has no network access. Taking a photo, picking an image and opening or saving a
    file use the system's own pickers, and the Application receives only the item you choose. If you
    import a MAC vendor list, it is stored only in the app's private storage and never leaves your
    device.

    5. CONTENT SHARED FROM OTHER APPS
    Shared or opened content is passed only to the tool you choose, processed on your device, and
    kept no longer than that tool keeps its input. Secrets (passwords, keys, tokens) are never
    written to persistent storage.

    6. CHILDREN'S PRIVACY
    This strict zero-data policy applies universally. No personally identifiable information is
    collected from anyone, including children under the age of 13.

    7. CHANGES TO THIS PRIVACY POLICY
    Changes to this Privacy Policy are published in the Application and in the public source
    repository. Changes are effective when they are published.

    8. CONTACT
    If you have any questions about this Privacy Policy, please open an issue at:
    \(iosIssuesURL)
    """

    public static let licenses: [(String, String)] = [
        ("DevToys iOS (AGPL-3.0-only)", "Native Swift and SwiftUI port under GNU Affero General Public License v3.0 only."),
        ("DevToys for Android (Apache-2.0)", "Original Kotlin and Jetpack Compose implementation by Bartlomiej Aleksander Smolnik (Cir0cuit), Apache-2.0."),
        ("Apple CryptoKit & Security", "AES-GCM, AES-CBC, PBKDF2, HMAC, SHA, MD5, RSA and EC key generation and X.509 inspection."),
        ("Apple zlib (libz)", "GZip, Zlib and raw Deflate compression and decompression."),
        ("Apple CoreImage & Vision", "QR and barcode generation and on-device image barcode detection."),
        ("WHATWG HTML Standard Entities (BSD-3-Clause)", "Named character references and Unicode Emoji 15.0 data used in HTML Entity Encoder."),
        ("EFF Large Wordlist (CC BY 3.0 US)", "7776-word passphrase wordlist by Electronic Frontier Foundation.")
    ]
}
