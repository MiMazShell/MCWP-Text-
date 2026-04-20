# MCWP Text Tool

macOS SwiftUI application. Open `MCWP Text Tool.xcodeproj` in Xcode.

## Project layout

```
MCWP Text Tool/
├── MCWP Text Tool.xcodeproj/
│
├── App/                              # Entry point + global state
│   ├── MCWPApp.swift                   @main App, RootView, Sidebar, Dashboard
│   └── AppStore.swift                  Central ObservableObject
│
├── Models/                           # Pure data structures (Codable)
│   ├── Models.swift                    Participants, assessments, scales, tasks
│   └── CarePlanAndSF36.swift           Care plan + SF-36 domain models
│
├── Features/                         # UI per feature area
│   ├── Assessment/
│   │   ├── AssessmentViews.swift       Section content views for the dashboard
│   │   └── CFAAssessmentScale.swift    CFA wizard + scoring engine + views
│   ├── Scales/
│   │   └── ScalesAndSupport.swift      Katz, PHQ-9, GAD-7, Lawton, PAM-13, SDOH
│   ├── CarePlan/
│   │   └── CarePlanAndSF36Views.swift  Care plan + SF-36 views/export
│   ├── Trends/
│   │   └── TrendsReportsAndReview.swift Participant trends, population reports
│   └── ImportExport/
│       └── ImportExport.swift          XLSX import/export (no external deps)
│
├── Resources/
│   ├── Assets.xcassets                 App icon + accent color
│   └── MCWP_ImportExport_Template.xlsx Import template bundled into the app
│
└── Supporting Files/
    └── MCWPTool-Bridging-Header.h      (Empty placeholder. Not wired into
                                         build settings — safe to delete or
                                         wire up via SWIFT_OBJC_BRIDGING_HEADER
                                         if you later need to expose ObjC code
                                         to Swift.)
```

## Build targets

- Deployment target: macOS 26.3
- Swift: 5.0 (default actor isolation: `@MainActor`, approachable concurrency enabled)
- App Sandbox: enabled (read-only user-selected files, hardened runtime on)
- Bundle ID: `com.MCWP.MCWP-Text-Tool`

## Notes on what changed from the prior zip

- **Build phases were empty** in the previous `project.pbxproj` — no Swift
  files were being compiled and no resources bundled. Both phases are now
  populated correctly.
- The junk files `testwrite.txt`, `typecheck.err`, `typecheck.out` (leftover
  from a prior command-line typecheck attempt) have been removed.
- The flat file layout has been reorganized into the folder structure above;
  the Xcode groups mirror the folders so Finder and Xcode stay in sync.
