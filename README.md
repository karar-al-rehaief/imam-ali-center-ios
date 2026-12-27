# Imam Ali Center for iPhone

This SwiftUI app adapts the [Imam Ali Center website](https://imamalicenter.org/) for iPhone. It targets iOS 17 and later. Use Xcode with an installed iOS Simulator runtime.

## Preview on a separate iPhone

Double-click **Preview.command** in Finder. The launcher builds and runs the app on **IAC • App Preview**. To see its screen, open Simulator and choose **File → Open Simulator → [iOS version] → IAC • App Preview**. The launcher prints the version and device ID in Terminal.

The launcher reuses the project’s verified device ID or creates a dedicated iPhone. Its device receipt and Xcode build files live in `.iac-preview` beside the project. It leaves the simulator running for you to explore.

## Open in Xcode

Open **ImamAliCenter.xcodeproj**, choose the **ImamAliCenter** scheme, select **IAC • App Preview** as the destination, and press **⌘R**. The launcher creates this destination on first use if needed. For a physical iPhone, choose your development team in the app target’s **Signing & Capabilities** settings.

## Content and connectivity

The SwiftUI screens use bundled articles, gallery photos, form definitions and weekly programs. The Hijri calendar uses the device’s Umm al-Qura calendar. Local observances can vary. Twelver Shia (Ja’fari) prayer times are calculated offline at the Center’s coordinates using 16° for Fajr, 4° for Maghrib and 14° for Isha. The content is a snapshot and schedule changes require an app update.

General inquiries, newsletter requests and volunteering open a draft addressed to admin@imamalicenter.org. Service and rental requests use the Center’s verification and submission APIs. Staff confirm hall availability and arrange payment. Square handles donations and membership payments. Third-party video, map, and payment services require connectivity.
