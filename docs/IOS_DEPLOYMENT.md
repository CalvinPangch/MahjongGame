# iPhone build and TestFlight

This needs a Mac with Xcode. It has not been done yet: no build of this game has run on an
iPhone.

## Before you start

- Mac with a current Xcode, and Godot 4.8 with its export templates
  (Editor > Manage Export Templates).
- Your own Apple ID runs the game on your phone for 7 days at a time. TestFlight and the App
  Store need the Apple Developer Program (US$99 a year).

## 1. Fill in your identity

Project > Export > iOS:

| Field | Set to |
|---|---|
| App Store Team ID | your 10-character team ID |
| Bundle Identifier | your own, replacing `com.example.jadetable` |

`docs`, `tests`, `art_source` and `addons/godot_ai` are already excluded, and the Godot AI
plugin removes its own autoload during export.

## 2. Export and run

1. Export Project > `build/ios/JadeTable.ipa`, release mode. With "Export Project Only" on,
   this writes an Xcode project beside it.
2. Open `build/ios/JadeTable.xcodeproj`.
3. Target > Signing & Capabilities: tick "Automatically manage signing" and pick your team.
4. Plug in the iPhone, enable Developer Mode (Settings > Privacy & Security), select it, Run.

## 3. Check on the phone

- [ ] Only landscape, both ways round; nothing under the Dynamic Island or home indicator
- [ ] Tiles easy to tap; haptics on select, discard and claims
- [ ] Steady 60 FPS during the shuffle and deal (Xcode > Debug navigator)
- [ ] Phone stays cool over a full match
- [ ] Take a call or swipe away mid-hand, then reopen: Continue match returns to the same spot
- [ ] Silent switch and other audio behave as you expect

## 4. TestFlight

1. App Store Connect > Apps > New App, using the same bundle identifier.
2. Xcode: destination "Any iOS Device", Product > Archive, Distribute App > App Store Connect.
3. Answer the encryption question. The game uses no networking or custom encryption.
4. App Privacy: "Data Not Collected". Saves stay on the device.
5. Add testers in the TestFlight tab. Raise `application/version` for each upload.

## Before the App Store

**Zung Jung licence.** The published Zung Jung documents are CC BY-NC-SA 3.0 HK, which is
non-commercial. This game implements the rules with its own wording, but if you plan to charge
or show ads, ask the author (Alan Kwan) or a lawyer first.

Fonts are under the SIL Open Font License; include the licence texts from `assets/fonts` in
an acknowledgements screen or your support page.
