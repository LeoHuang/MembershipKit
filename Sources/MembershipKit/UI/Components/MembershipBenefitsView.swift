import SwiftUI

struct MembershipBenefitsView: View {
    let title: String
    let benefits: [MembershipBenefit]
    let accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.title3.weight(.bold))

            VStack(alignment: .leading, spacing: 13) {
                ForEach(benefits) { benefit in
                    HStack(alignment: .firstTextBaseline, spacing: 11) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(accentColor)
                        Text(benefit.text)
                            .font(.body)
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
