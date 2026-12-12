# Xcode project

[Deutsch](README.md) · **English** · [Project overview](../README.en.md)

Open **OpenLightStudio.xcodeproj** in Finder. The internal target is `OpenLightStudio`; the built app is **Open Lightform.app**. The [build script](../Mac-App-bauen.command) uses both names.

[project.pbxproj](project.pbxproj) connects the Swift and Metal sources, resources, bridging header, and build configurations. Check **Target Membership** when adding a Swift source in Xcode. For new helper files under Resources, confirm the relative path Swift uses in the built app bundle. Personal Xcode settings belong in `xcuserdata`, which is ignored locally.
