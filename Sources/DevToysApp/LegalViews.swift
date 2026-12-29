// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct LicenseTextView: View {
    @Environment(\.devtoysScheme) private var scheme

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(LegalTexts.license)
                    .font(.subheadline)
                    .foregroundColor(scheme.inkColor)
                    .textSelection(.enabled)
            }
            .padding(16)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("License")
    }
}

public struct PrivacyPolicyView: View {
    @Environment(\.devtoysScheme) private var scheme

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(LegalTexts.privacyPolicy)
                    .font(.subheadline)
                    .foregroundColor(scheme.inkColor)
                    .textSelection(.enabled)
            }
            .padding(16)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("Privacy policy")
    }
}

public struct LicensesView: View {
    @Environment(\.devtoysScheme) private var scheme

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(LegalTexts.licenses.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.0)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(scheme.inkColor)
                        Text(item.1)
                            .font(.footnote)
                            .foregroundColor(scheme.variantColor)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(scheme.slabColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(16)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("Open source licenses")
    }
}
