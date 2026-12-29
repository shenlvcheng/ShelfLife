import SwiftUI

/// 占满宽度的大按钮。
struct PrimaryButtonStyle: ButtonStyle {
    var isEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Font.title2.bold())
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 14).fill(isEnabled ? Color.accentColor : Color.gray))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
