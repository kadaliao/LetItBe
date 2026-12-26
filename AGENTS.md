# letitbe Development Guidelines

Auto-generated from all feature plans. Last updated: 2026-01-18

## Active Technologies

- iOS 18+，Swift 6 + SwiftUI（`@Observable`），Metal（那坨泥），WidgetKit / ActivityKit / App Intents；无第三方依赖

## Project Structure

见 README.md 的“工程”一节。工程由 `ios/LetItBeApp/project.yml` 生成。

## Commands

```bash
cd ios/LetItBeApp
xcodegen generate
xcodebuild test -project LetItBeApp.xcodeproj -scheme LetItBeApp -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Code Style

Swift 6: Follow standard conventions

## Recent Changes

- 001-mvp-core-flow: Added Swift 5.9 + SwiftUI（UI），Combine（状态流转，若需）

<!-- MANUAL ADDITIONS START -->
<!-- MANUAL ADDITIONS END -->
