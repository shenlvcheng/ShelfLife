import SwiftUI

struct SettingsView: View {
    @Environment(\.presentationMode) private var presentationMode
    @AppStorage(ReminderScheduler.hourKey) private var reminderHour = ReminderScheduler.defaultHour

    var body: some View {
        NavigationView {
            Form {
                Section(footer: Text("到期前 7 天、3 天、当天和过期后第 1 天提醒，同一天的合并成一条。")) {
                    Picker("提醒时间", selection: $reminderHour) {
                        ForEach(6..<23, id: \.self) { Text("\($0):00").tag($0) }
                    }
                }
            }
            .font(.title3)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { presentationMode.wrappedValue.dismiss() }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
