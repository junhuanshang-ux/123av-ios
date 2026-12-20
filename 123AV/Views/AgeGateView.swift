import SwiftUI

struct AgeGateView: View {
    @AppStorage("age_confirmed") private var ageConfirmed = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                LogoView()
                    .scaleEffect(1.8)
                    .padding(.bottom, 8)
                Text("18+")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.accent)
                Text("本应用仅面向成年用户")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                Text("内容由第三方站点实时提供。继续前请确认你已达到所在地区的法定成年年龄，并自行遵守当地法律法规。")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 28)
                Spacer()
                Button {
                    ageConfirmed = true
                } label: {
                    Text("我已知晓，继续")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Theme.accent)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }
}
