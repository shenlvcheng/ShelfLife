import ShelfLifeCore
import SwiftUI

/// 添加或修改一件食品。识别结果只用于预填，必须由用户点保存。
struct ItemEditor: View {
    private enum Mode: Hashable { case expiry, production }

    private enum PhotoSource: Int, Identifiable {
        case camera, library
        var id: Int { rawValue }
    }

    let store: FoodStore
    let item: FoodItem?

    @Environment(\.presentationMode) private var presentationMode

    @State private var name: String
    @State private var mode = Mode.expiry
    @State private var draft: ExpiryDraft
    @State private var lifeText = ""
    @State private var lifeUnit = ShelfLife.Unit.month
    @State private var photo: Data?
    @State private var notes: [String] = []
    @State private var message: String?
    @State private var isRecognizing = false
    @State private var source: PhotoSource?
    @State private var hasOpenedCamera = false

    private let today = CalendarDay.today

    init(store: FoodStore, item: FoodItem?) {
        self.store = store
        self.item = item
        _name = State(initialValue: item?.name ?? "")
        _draft = State(initialValue: ExpiryDraft(printedExpiry: item?.expiry))
    }

    private var expiry: CalendarDay? {
        mode == .expiry ? draft.printedExpiry : draft.calculatedExpiry
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Form {
                    photoSection
                    resultSection
                    dateSection
                    Section(header: Text("名称（可不填）")) {
                        TextField("例如：牛奶", text: $name).font(.title3)
                    }
                }
                Button("日期正确，保存", action: save)
                    .buttonStyle(PrimaryButtonStyle(isEnabled: canSave))
                    .disabled(!canSave)
                    .padding()
            }
            .navigationTitle(item == nil ? "添加食品" : "修改")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", action: close) }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .fullScreenCover(item: $source) { source in
            Group {
                switch source {
                case .camera:
                    CameraPicker(onPhoto: recognize, onClose: { self.source = nil })
                case .library:
                    PhotoPicker(onPhoto: recognizePicked, onClose: { self.source = nil })
                }
            }
            .ignoresSafeArea()
        }
        .onChange(of: lifeText) { updateShelfLife(text: $0, unit: lifeUnit) }
        .onChange(of: lifeUnit) { updateShelfLife(text: lifeText, unit: $0) }
        .onAppear {
            // 相机关闭后 onAppear 可能再次触发，只自动打开一次。
            guard item == nil, !hasOpenedCamera, CameraPicker.isAvailable else { return }
            hasOpenedCamera = true
            // iOS 14 在页面弹出动画期间不能再弹相机。
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { source = .camera }
        }
    }

    private var canSave: Bool { expiry != nil && !isRecognizing }

    private var photoSection: some View {
        Section(footer: Text("日期和保质期印在不同位置时，可以分别拍，结果会合在一起。")) {
            if let image = previewImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .accessibilityLabel("包装照片")
            }
            if CameraPicker.isAvailable {
                Button { source = .camera } label: {
                    Label(previewImage == nil ? "拍包装上的日期" : "再拍一张", systemImage: "camera")
                }
            }
            Button { source = .library } label: {
                Label("从相册选择", systemImage: "photo")
            }
            if isRecognizing { ProgressView("正在识别…") }
            if let message = message { Text(message).foregroundColor(.orange) }
        }
        .font(.title3)
        .disabled(isRecognizing)
    }

    private var previewImage: UIImage? {
        if let photo { return UIImage(data: photo) }
        return item.flatMap { UIImage(contentsOfFile: store.photoURL(for: $0).path) }
    }

    private var resultSection: some View {
        Section(header: Text("到期日")) {
            if let expiry {
                VStack(alignment: .leading, spacing: 4) {
                    Text(expiry.text).font(Font.largeTitle.bold())
                    Text(Freshness.remainingText(expiry: expiry, today: today))
                        .font(Font.title2.bold())
                        .foregroundColor(Freshness(expiry: expiry, today: today).color)
                }
            } else {
                Text("还不知道，请拍照或在下面填写").font(.title3).foregroundColor(.secondary)
            }
            ForEach(notes + draft.warnings(today: today), id: \.self) {
                Label($0, systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
            }
        }
    }

    private var dateSection: some View {
        Section(header: Text("核对日期")) {
            Picker("填写方式", selection: $mode) {
                Text("直接填到期日").tag(Mode.expiry)
                Text("生产日期+保质期").tag(Mode.production)
            }
            .pickerStyle(SegmentedPickerStyle())

            switch mode {
            case .expiry:
                dateRow("到期日", day: $draft.printedExpiry)
            case .production:
                dateRow("生产日期", day: $draft.production)
                HStack {
                    Text("保质期")
                    TextField("数字", text: $lifeText)
                        .keyboardType(.numbersAndPunctuation)
                        .multilineTextAlignment(.trailing)
                    Picker("单位", selection: $lifeUnit) {
                        ForEach(ShelfLife.Unit.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .font(.title3)
    }

    /// 日期未知时不显示默认值，免得把"今天"误存成到期日。
    @ViewBuilder
    private func dateRow(_ title: String, day: Binding<CalendarDay?>) -> some View {
        if let value = day.wrappedValue {
            DatePicker(
                title,
                selection: Binding(get: { value.localNoon }, set: { day.wrappedValue = CalendarDay(date: $0) }),
                displayedComponents: .date
            )
        } else {
            Button("填写\(title)") { day.wrappedValue = today }
        }
    }

    private func updateShelfLife(text: String, unit: ShelfLife.Unit) {
        draft.shelfLife = Int(text).flatMap { ShelfLife(value: $0, unit: unit) }
    }

    private func recognizePicked(_ image: UIImage?) {
        if let image {
            recognize(image)
        } else {
            message = "这张照片打不开，请换一张。"
        }
    }

    private func recognize(_ image: UIImage) {
        isRecognizing = true
        message = nil
        if previewImage == nil { photo = image.thumbnailData() }
        TextRecognizer.recognize(image) { result in
            isRecognizing = false
            switch result {
            case .success(let lines): apply(ExpiryParser.parse(lines: lines, today: today))
            case .failure: message = "识别失败，请重拍或手动填写。"
            }
        }
    }

    private func apply(_ result: ScanResult) {
        guard !result.isEmpty else {
            message = "没有找到日期。请靠近一点、避开反光再拍，或手动填写。"
            return
        }
        draft.merge(result)
        notes = result.notes
        if let life = draft.shelfLife {
            lifeText = "\(life.value)"
            lifeUnit = life.unit
        }
        mode = draft.printedExpiry == nil ? .production : .expiry
        if draft.expiry == nil {
            message = draft.production == nil ? "找到了保质期，还需要拍生产日期。" : "找到了生产日期，还需要拍保质期。"
        }
    }

    private func save() {
        guard let expiry else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var saved = item ?? FoodItem(name: trimmed, expiry: expiry)
        saved.name = trimmed
        saved.expiry = expiry
        store.save(saved, photo: photo)
        ReminderScheduler.requestPermission()
        close()
    }

    private func close() { presentationMode.wrappedValue.dismiss() }
}

private extension UIImage {
    func thumbnailData() -> Data? {
        let scale = min(1, 800 / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format)
            .image { _ in draw(in: CGRect(origin: .zero, size: target)) }
            .jpegData(compressionQuality: 0.7)
    }
}
