# Arm Care Passport App Store listing

App Store Connect app ID 6844634775. Version 1.0 (build 202612081206) submitted 2026-12-08, release after approval.

Bundle ID `com.mikaelaarey.armcarepassport` · SKU `arm-care-passport-ios-1` · iPhone only

## Name and subtitle

- **Name (30 max):** Arm Care Passport
- **Subtitle (30 max):** Youth pitch count & rest log

## Promotional text (170 max)

Travel, school, rec, showcases: no single coach sees every pitch. Log each outing in seconds and know if your kid can pitch today, and how many pitches.

## Description

Arm Care Passport is a pitch-count log your family keeps, not the team. Many young pitchers play for several teams at once, and no single coach sees all of their pitches. Log every outing in seconds, and the app answers one question: can my kid pitch today, and how many pitches?

A CLEAR ANSWER FOR EVERY PLAYER
• Ready: "Up to 75 pitches today, within Pitch Smart guidelines"
• Rest: "Rest until Tue, Dec 8", with the reason
• Warnings for two days in a row, getting close to the 12-month innings limit, and arm soreness
• Hints like "Up to 20: can pitch again tomorrow"

LOG IN SECONDS
• Big number pad and +/- buttons, built for one hand at the field
• Your last team is filled in, and recent teams are one tap away
• Games, bullpens, practices and showcases, with innings, notes and an optional soreness rating
• See the rest it will need before you save

SHARE WITH ANY COACH
• A clean status card by text or image: first name, status and last outing
• No photo, birth date or soreness on the card

HISTORY AND TOTALS
• Calendar of every outing
• Season totals and totals per team
• Months off throwing over the last year, with the recommended goal

YOUR RULES
• Built on the Pitch Smart recommendations from MLB and USA Baseball, by age group
• Copy the defaults and set your league's mandatory rules
• Softball has no official limits, so set your own

ALSO
• Reminder when a player's rest ends, plus an optional daily reminder to log
• Export every outing as a CSV file for a spreadsheet
• Several players on one phone
• Dark Mode, large text and VoiceOver

PRIVATE BY DESIGN
No accounts, no ads and no tracking. Arm Care Passport works offline, and everything you enter stays on your iPhone.

Pitch Smart guidelines are recommendations, not medical advice. Leagues may have stricter mandatory rules. Any arm pain means stop throwing and see a doctor. Arm Care Passport isn't affiliated with or endorsed by MLB or USA Baseball.

## Keywords (100 max, comma-separated)

pitch count,pitcher,youth baseball,softball,rest days,innings,tracker,travel ball,coach,parent,log

Words already in the name (arm, care, passport) are indexed automatically, so they aren't repeated. Trademarked terms (Pitch Smart, Little League, MLB) are left out of keywords, since Apple rejects those; they can appear in the description.

## URLs

- **Support:** https://arm-care-passport.vercel.app/support
- **Marketing:** https://arm-care-passport.vercel.app
- **Privacy policy:** https://arm-care-passport.vercel.app/privacy

## Other fields

- **Category:** Sports
- **Price:** Free, in all territories except mainland China, matching your other apps.
- **Copyright:** 2026 Mikaela Arey
- **Age rating:** 4+ (Apple's result). Every questionnaire answer is None or No, except Health or Wellness Topics = Yes, because the app gives Pitch Smart injury-prevention guidance and says to see a doctor for arm pain.
- **Content rights:** doesn't use third-party content. **Encryption:** none beyond Apple's (`ITSAppUsesNonExemptEncryption = NO`).

## App Review notes

> Arm Care Passport works fully offline with no account, so no demo account is needed. To see the main features: add a player on first launch (a birth date about 10 years ago gives the 9-10 age group), then tap Log Outing, enter a pitch count and save. The card on the home screen shows the player's Pitch Smart status. All data stays on the device. Notifications are local and only scheduled after the user turns them on in Settings → Reminders.

## App Privacy answers (App Store Connect → App Privacy)

Data collection: **No, we do not collect data from this app.**

Everything is stored on the device with SwiftData. The app has no server, no accounts, and no analytics, advertising or crash-reporting SDKs. Sharing and CSV export only happen through the iOS share sheet when the user chooses. This matches the bundled privacy manifest (`ArmCarePassport/Resources/PrivacyInfo.xcprivacy`).

## Screenshots

Six 6.9-inch iPhone screenshots (1320 × 2868) are in `screenshots/`, taken on the iPhone 17 Pro Max simulator with the `-demo` sample players and a 9:41 status bar:

1. `1-home.png`: home screen with a Rest card and a Ready card
2. `2-log.png`: Log Outing with the live "after this" rest preview
3. `3-player.png`: player page with innings and months off
4. `4-history.png`: history calendar and season totals
5. `5-share.png`: share card for a coach
6. `6-settings.png`: reminders, CSV export and rule sets

To retake them: `xcrun simctl status_bar <device> override --time 9:41`, then launch with `-demo` plus `-openLog -logPitches 45`, `-openPlayer`, `-openHistory`, `-openShare` or `-openSettings`.
