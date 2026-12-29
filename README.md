# 保质期

拍下食品包装上的日期，自动算出到期日并提醒。支持 iPhone 和 iPad（iOS / iPadOS 14+），识别在设备上离线完成，照片和清单只存在本机。

## 结构
- `ShelfLife/`：SwiftUI 界面、相机、文字识别、本地通知
- `ShelfLifeCore/`：日期解析、到期计算、提醒合并（不依赖界面，可单独测试）

## 在 Mac 上构建（必须用 Xcode 26）
Xcode 27 最低只支持 iOS 15，会直接报错；Xcode 26 对 iOS 14 只给警告。

```sh
swift test --package-path ShelfLifeCore
xcodebuild build -project ShelfLife.xcodeproj -scheme ShelfLife \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```
模拟器没有相机，请把包装照片拖进模拟器相册，再用"从相册选择"测试。

## 约定
- 识别结果只能预填，必须由用户确认后才保存。
- 到期日 = 生产日期 + 保质期；直接印了到期日时以印刷的为准。
- 发现识别错误时，先把识别出的文字加进 `ExpiryParserTests`，再改解析规则。

## 装到真机之前
- 苹果官方只支持上传最低 iOS 15 的 App，所以 iOS 14 版本要用 Ad Hoc 方式安装，不要指望 TestFlight 或 App Store。
- Xcode 26 的模拟器最低是 iOS 15，iOS 14 的表现必须用真机确认。
- 把 Bundle ID `com.example.ShelfLife` 改成自己的，并选择开发者团队。
- 补一张 1024×1024 的 App 图标。
