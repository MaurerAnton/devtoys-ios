// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct BasicAuthToolView: View {
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var decodeMode = false
    @State private var user = "alice"
    @State private var password = "secret"
    @State private var headerInput = ""
    @State private var decodedUser = ""
    @State private var decodedPass = ""
    @State private var encodedToken = ""
    @State private var error: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        if decodeMode {
            if headerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                decodedUser = ""
                decodedPass = ""
                return
            }
            do {
                let pair = try parseBasicAuth(headerInput)
                decodedUser = pair.0
                decodedPass = pair.1
            } catch {
                self.error = error.localizedDescription
                decodedUser = ""
                decodedPass = ""
            }
        } else {
            do {
                encodedToken = try basicAuthToken(user: user, password: password)
            } catch {
                self.error = error.localizedDescription
                encodedToken = ""
            }
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([false, true], selection: $decodeMode, title: { $0 ? "Decode" : "Encode" })
            if decodeMode {
                MonoTextEditor("Authorization header or token", text: $headerInput, minHeight: 100, identifier: "basic_auth_input")
                if let error = error {
                    ErrorBannerView(error)
                } else if !decodedUser.isEmpty || !decodedPass.isEmpty {
                    LabeledValueSlab([
                        ("Username", decodedUser),
                        ("Password", decodedPass)
                    ], sensitive: true, identifierPrefix: "basic_decoded")
                }
            } else {
                SingleLineField("Username", text: $user, identifier: "basic_user", isError: user.contains(":"))
                SingleLineField("Password", text: $password, isSecure: true, showToggle: true, identifier: "basic_pass")
                if let error = error {
                    ErrorBannerView(error)
                } else if !user.isEmpty || !password.isEmpty {
                    LabeledValueSlab([
                        ("Header", "Authorization: Basic \(encodedToken)"),
                        ("Value", "Basic \(encodedToken)"),
                        ("curl", "curl -H \"Authorization: Basic \(encodedToken)\"")
                    ], sensitive: true, identifierPrefix: "basic_encoded")
                }
            }
        }
        .onAppear { recompute() }
        .onChange(of: decodeMode) { _ in recompute() }
        .onChange(of: user) { _ in recompute() }
        .onChange(of: password) { _ in recompute() }
        .onChange(of: headerInput) { _ in recompute() }
    }
}
