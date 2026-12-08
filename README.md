# Arm Care Passport

A pitch-count log owned by a youth pitcher's family, not the team. Parents log every outing (travel, school, rec, showcases) in seconds, and the app answers one question: **"Can my kid pitch today, and how many pitches?"**

Native iOS (SwiftUI + SwiftData, iOS 17+). Apple frameworks only: no backend, no accounts, no third-party SDKs. Works fully offline, and all data stays on the phone.

> Limits come from MLB / USA Baseball [Pitch Smart](https://www.mlb.com/pitch-smart) recommendations. They are not medical advice, leagues may have stricter mandatory rules, and any arm pain means stop and see a doctor.

## Layout

| Path | What it is |
| --- | --- |
| `Packages/PitchRules` | Pure Swift rules engine plus tests. The numbers live in `Sources/PitchRules/Rules/pitchsmart.json`. |
| `ArmCarePassport/` | The app: `Models` (SwiftData), `Services`, `Features` (one folder per screen), `Shared`. |
| `ArmCarePassportTests/` | App tests (models, services). |
| `scripts/test.sh` | Runs the rules tests, then the app tests in the iPhone simulator. |
| `site/` | Marketing, support and privacy pages, live at https://arm-care-passport.vercel.app (deploy: `cd site && vercel deploy --prod`). |
| `docs/app-store/` | App Store listing copy, App Privacy answers and screenshots. |
| `scripts/release.sh` | Tests, archives and exports an App Store-signed `.ipa` to `build/export` (`--upload` sends it to App Store Connect). |
| `scripts/make_icon.swift` | Draws the app icon: `swift scripts/make_icon.swift ArmCarePassport/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` |

## Running

Open `ArmCarePassport.xcodeproj` in Xcode 26 and run the `ArmCarePassport` scheme. Run `./scripts/test.sh` for all tests.

Debug builds accept these launch arguments: `-demo` (sample players, skips onboarding), plus `-openLog`, `-openPlayer`, `-openHistory`, `-openRules`, `-openShare` and `-openSettings` to jump straight to a screen.

## Editing the rules

Edit `pitchsmart.json` and bump `version`. The 12-month innings limits come from the Pitch Smart guideline sheet: 60 (ages 7-8), 80 (9-12), 100 (13-18). Ages 19-22 is still `null` with a `"todo"` note, because no checked source gives a limit for that group. `RuleTableTests` checks the JSON against the published table, so update the test when you change the numbers.
