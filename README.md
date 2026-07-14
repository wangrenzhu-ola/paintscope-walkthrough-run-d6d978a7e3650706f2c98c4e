# PaintScope Walkthrough

PaintScope is a native SwiftUI iPhone app for solo residential painting contractors who need a room-by-room, source-linked scope before leaving a property.

The app keeps room photos, reviewed speech transcripts, visible-text extraction, manual dimensions, scope items, exclusions, and homeowner decisions in local storage. Optional Kimi-backed drafting is gated by an exact payload review and an HTTPS backend proxy; the client contains no provider key. A complete manual flow remains available offline.

## Build

```sh
xcodegen generate
xcodebuild -project PaintScopeWalkthrough.xcodeproj -scheme PaintScopeWalkthrough -configuration Debug -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
swift test
```

The project uses Swift 5 mode and an iOS 14 deployment target. The source-verification-only acceptance policy intentionally skips Simulator boot, install, launch, screenshots, and runtime PASS claims.
