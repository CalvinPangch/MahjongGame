# Publishing to the App Store

GitHub Actions tests the game, builds it on a cloud Mac, signs it and uploads it to App Store
Connect (`.github/workflows/ios.yml`). You do not need your own Mac.

Not proven yet: no build has been signed, uploaded or run on an iPhone.

| What you do | What runs |
|---|---|
| Push to `main` | Tests and an unsigned iPhone build. Nothing is uploaded. |
| Push a tag such as `v1.0.0` | The same, then sign and upload as version 1.0.0 |
| Actions > iOS > Run workflow | The same, with "Upload to App Store Connect" as a choice |

An upload reaches TestFlight only. Releasing to the public stays a manual step in App Store
Connect.

## One-time setup

1. **Join the Apple Developer Program** (US$99 a year) and note your Team ID, under
   Membership details at developer.apple.com/account.
2. **Register the app ID** at developer.apple.com > Certificates, Identifiers & Profiles >
   Identifiers: an App ID with the explicit bundle ID `com.calvinpangch.mahjong`. No
   capabilities are needed.
3. **Create the app** at appstoreconnect.apple.com > Apps > New App: iOS, that bundle ID, and
   a store name nobody else uses.
4. **Create an API key** at App Store Connect > Users and Access > Integrations > App Store
   Connect API > Team Keys. Role: **Admin**, which cloud signing requires. Download the `.p8`
   file; Apple lets you do that once.
5. **Add the secrets** on GitHub: Settings > Environments > New environment, named
   `app-store`, then Add environment secret for each:

| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | 10-character Team ID |
| `APP_STORE_CONNECT_KEY_ID` | Key ID shown beside the key |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID shown above the key list |
| `APP_STORE_CONNECT_KEY_P8` | The whole text of the `.p8` file, including the BEGIN and END lines |

In the same environment, add yourself under Required reviewers. Every upload then waits for
your approval.

Never commit the `.p8` file. This repository is public, and that key can manage the whole
developer account. If it leaks, revoke it in App Store Connect.

## Publish

```
git tag v1.0.0
git push origin v1.0.0
```

The build number is the workflow's run number, so it always goes up. When Apple finishes
processing, the build appears under TestFlight. After testing, add it to a version in App
Store Connect and press Submit for Review.

For App Privacy, answer "Data Not Collected": saves stay on the device. The app runs on iPad as
well as iPhone, so the store listing needs iPad screenshots too.

## Check on a real iPhone before release

- [ ] Only landscape, both ways round; nothing under the Dynamic Island or home indicator
- [ ] Tiles easy to tap; haptics on select, discard and claims
- [ ] Steady 60 FPS during the shuffle and deal
- [ ] Phone stays cool over a full match
- [ ] Take a call or swipe away mid-hand, then reopen: Continue match returns to the same spot
- [ ] Silent switch and other audio behave as you expect

## With your own Mac instead

A free Apple ID runs the game on your own phone for 7 days at a time. Set your Team ID in
Project > Export > iOS, export to `build/ios/Mahjong.ipa`, open `build/ios/Mahjong.xcodeproj`,
turn on automatic signing, enable Developer Mode on the iPhone and press Run.

## Before the App Store

**Zung Jung licence.** The published Zung Jung documents are CC BY-NC-SA 3.0 HK, which is
non-commercial. This game implements the rules with its own wording, but if you plan to charge
or show ads, ask the author (Alan Kwan) or a lawyer first.

Fonts are under the SIL Open Font License; include the licence texts from `assets/fonts` in
an acknowledgements screen or your support page.

## If it fails

| Message | Fix |
|---|---|
| Add these secrets to the app-store environment | Step 5 |
| Cloud signing permission error | The API key's role is not Admin |
| No profiles for 'com.calvinpangch.mahjong' were found | Step 2, or a wrong Team ID |
| Error finding app record | Step 3 |
| SDK version issue | Apple raised its minimum Xcode; change `macos-26` to a newer image |
