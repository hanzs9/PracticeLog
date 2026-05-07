# 练琴记 PracticeLog

练琴记是一款 iOS 26 练习记录 App，面向个人乐器练习者。它把练习计时、视频录制、视频复盘、练习记录和统计回顾放在一个轻量工具里，适合钢琴、吉他、小提琴、声乐等日常练习场景。

当前版本：`1.0`

## 功能亮点

- 练习计时：开始、暂停、继续、结束练习，并保存为本地记录。
- 视频录制：支持曲目选择、倒计时录制、连续录制、前后摄像头切换。
- 视频库：三列缩略图网格、搜索、筛选、排序、多选、全选和批量删除。
- 视频回看：自动播放、循环播放、精细进度条、静音、导出、标记最佳、删除和裁剪入口。
- 手动补录：用右上角加号补录过去的练习时长、曲目、状态、备注和关联视频。
- 统计回顾：总时长、本周日均、连续天数、年度活跃图、曲目投入和近 7 天趋势。
- 本地优先：使用 SwiftData 与 App Sandbox，视频和记录默认保存在本机。

## 系统要求

- iOS 26.0+
- iPhone，竖屏使用
- Xcode 26 或更新版本
- SwiftUI、SwiftData、AVFoundation、AVKit、Swift Charts

## 快速开始

1. 克隆仓库：

```bash
git clone https://github.com/hanzs9/PracticeLog.git
cd PracticeLog
```

2. 使用 Xcode 打开：

```bash
open PracticeLog.xcodeproj
```

3. 选择 `PracticeLog` scheme，连接 iPhone 或选择 iOS 26 模拟器。

4. 点击 Run。首次录制视频时，系统会请求相机和麦克风权限。

## 命令行构建

```bash
xcodebuild -project PracticeLog.xcodeproj -scheme PracticeLog -destination 'generic/platform=iOS Simulator' build
xcodebuild -project PracticeLog.xcodeproj -scheme PracticeLog -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 项目结构

```text
PracticeLog/
  PracticeLogApp.swift       App 入口和 SwiftData 容器
  RootTabView.swift          四个主 Tab
  PracticeView.swift         练习首页和计时入口
  VideoRecorderView.swift    全屏录制页
  VideoLibraryView.swift     视频库、筛选、多选和缩略图
  VideoDetailView.swift      相册式视频回看页
  VideoTrimView.swift        视频裁剪页
  RecordsView.swift          练习记录列表
  StatsView.swift            统计页
  Models.swift               SwiftData 数据模型
  VideoFileService.swift     视频文件、缩略图路径和删除
  Utilities.swift            主题、格式化和通用 UI
docs/
  USER_GUIDE.md              使用教程
  DEVELOPMENT.md             开发说明
```

## 隐私与权限

练琴记不会上传你的练习记录或视频。数据默认保存在本机 App 沙盒中。

使用录制功能需要：

- 相机权限：录制练习画面
- 麦克风权限：录制练习声音
- 相册写入权限：仅在你主动导出视频时使用

## 版本

`v1.0.0` 是第一个上传版，重点完成个人练习、视频复盘和本地统计的闭环。

详细记录见 [CHANGELOG.md](CHANGELOG.md)。

## License

MIT License. See [LICENSE](LICENSE).

