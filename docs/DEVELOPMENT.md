# PracticeLog 1.0 开发说明

## 环境

- Xcode 26 或更新版本
- iOS 26 SDK
- Swift 5
- iPhone 真机或 iOS 26 模拟器

项目最低部署版本为 iOS 26.0，只面向 iPhone 竖屏。

## 构建

```bash
xcodebuild -project PracticeLog.xcodeproj -scheme PracticeLog -destination 'generic/platform=iOS Simulator' build
xcodebuild -project PracticeLog.xcodeproj -scheme PracticeLog -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

真机运行需要在 Xcode 中配置自己的 Team 和签名。

## 数据模型

本地数据使用 SwiftData：

- `PracticeSession`：练习记录，包括开始时间、时长、曲目、状态、备注和关联视频。
- `Piece`：曲目。
- `Mood`：练习状态。
- `PracticeVideo`：视频元数据，包括文件路径、缩略图、时长、大小、日期、曲目和最佳标记。

1.0 不包含云同步、多账号或远程备份。

## 文件存储

视频文件保存在 App 沙盒 Documents 下：

- `PracticeVideos/`
- `Thumbnails/`

读取视频和缩略图时统一通过 `VideoFileService` 解析路径。即使 App 更新导致容器路径变化，也会尝试用文件名在当前 Documents 目录恢复。

## 权限

`Info.plist` 包含：

- `NSCameraUsageDescription`
- `NSMicrophoneUsageDescription`
- `NSPhotoLibraryAddUsageDescription`

相册权限只在用户主动导出视频时使用。

## 版本

- `CFBundleShortVersionString`: `1.0`
- `CFBundleVersion`: `1`
- `MARKETING_VERSION`: `1.0`
- `CURRENT_PROJECT_VERSION`: `1`

Git tag 使用 `v1.0.0`。

