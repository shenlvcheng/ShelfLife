import ShelfLifeCore
import SwiftUI

struct HomeView: View {
    /// iOS 14 早期版本里同一视图只能挂一个 sheet，所以合并成一个。
    private enum ActiveSheet: Identifiable {
        case add, settings
        case edit(FoodItem)

        var id: String {
            switch self {
            case .add: "add"
            case .settings: "settings"
            case .edit(let item): item.id.uuidString
            }
        }
    }

    @ObservedObject var store: FoodStore
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ReminderScheduler.hourKey) private var reminderHour = ReminderScheduler.defaultHour

    @State private var today = CalendarDay.today
    @State private var activeSheet: ActiveSheet?
    @State private var removing: FoodItem?
    @State private var notificationsDenied = false

    init(store: FoodStore) {
        self.store = store
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if store.items.isEmpty {
                    emptyState
                } else {
                    ScrollView { list }
                }
                Button { activeSheet = .add } label: {
                    Label("添加食品", systemImage: "camera.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding()
            }
            .navigationTitle("保质期")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { activeSheet = .settings } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("设置")
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .add: ItemEditor(store: store, item: nil)
            case .edit(let item): ItemEditor(store: store, item: item)
            case .settings: SettingsView()
            }
        }
        .alert(item: $removing) { item in
            Alert(
                title: Text("从清单移除“\(item.displayName)”？"),
                primaryButton: .destructive(Text("吃完或扔掉了，移除")) { store.remove(item) },
                secondaryButton: .cancel(Text("取消"))
            )
        }
        .onAppear(perform: refresh)
        .onChange(of: store.items) { ReminderScheduler.reschedule(items: $0, hour: reminderHour) }
        .onChange(of: reminderHour) { ReminderScheduler.reschedule(items: store.items, hour: $0) }
        .onChange(of: scenePhase) { if $0 == .active { refresh() } }
        // iPad 一直亮屏当看板时，过了零点也要更新。
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            refresh()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            banners
            Spacer()
            Image(systemName: "cart").font(.system(size: 60)).accessibilityHidden(true)
            Text("还没有食品").font(Font.title.bold())
            Text("买回来后，点下面的按钮拍一下包装上的日期").font(.title3).multilineTextAlignment(.center)
            Spacer()
        }
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity)
        .padding()
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 24) {
            banners
            ForEach(Freshness.allCases, id: \.self) { section($0) }
        }
        .padding()
    }

    @ViewBuilder
    private var banners: some View {
        if let message = store.errorMessage {
            Label(message, systemImage: "exclamationmark.triangle.fill").foregroundColor(.red)
        }
        if notificationsDenied {
            Label("通知已关闭，收不到到期提醒。请到系统设置里打开。", systemImage: "bell.slash.fill")
                .foregroundColor(.orange)
        }
    }

    private func refresh() {
        today = .today
        ReminderScheduler.reschedule(items: store.items, hour: reminderHour)
        ReminderScheduler.checkDenied { notificationsDenied = $0 }
    }

    @ViewBuilder
    private func section(_ freshness: Freshness) -> some View {
        let matching = store.items.filter { Freshness(expiry: $0.expiry, today: today) == freshness }
        if !matching.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("\(freshness.title)（\(matching.count)）", systemImage: freshness.symbol)
                    .font(Font.title2.bold())
                    .foregroundColor(freshness.color)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12)], spacing: 12) {
                    ForEach(matching) { item in
                        FoodCard(
                            item: item, photoURL: store.photoURL(for: item), today: today,
                            onEdit: { activeSheet = .edit(item) }, onRemove: { removing = item }
                        )
                    }
                }
            }
        }
    }
}

private struct FoodCard: View {
    let item: FoodItem
    let photoURL: URL
    let today: CalendarDay
    let onEdit: () -> Void
    let onRemove: () -> Void

    var body: some View {
        let freshness = Freshness(expiry: item.expiry, today: today)
        HStack(spacing: 12) {
            Button(action: onEdit) {
                HStack(spacing: 12) {
                    thumbnail
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.displayName).font(Font.title3.bold()).foregroundColor(.primary)
                        Text(Freshness.remainingText(expiry: item.expiry, today: today))
                            .font(Font.title3.bold()).foregroundColor(freshness.color)
                        Text(item.expiry.text).font(.body).foregroundColor(.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityHint("修改")

            Button(action: onRemove) {
                Image(systemName: "checkmark.circle").font(.largeTitle)
            }
            .accessibilityLabel("吃完或扔掉了")
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(freshness.color.opacity(0.12)))
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image = UIImage(contentsOfFile: photoURL.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
        }
    }
}

extension Freshness {
    var color: Color {
        switch self {
        case .expired: .red
        case .soon: .orange
        case .fresh: .green
        }
    }

    // 不只靠颜色区分，方便色弱用户。
    var symbol: String {
        switch self {
        case .expired: "xmark.octagon.fill"
        case .soon: "exclamationmark.triangle.fill"
        case .fresh: "checkmark.seal.fill"
        }
    }
}
