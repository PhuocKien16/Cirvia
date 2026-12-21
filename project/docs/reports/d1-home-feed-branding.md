# D1 — Home Feed, official logo and Android launcher

Implementation/verification: 16 November 2026. D1 is ready for owner visual review; stop here before D2.

## Result

- Home header is left-aligned at 16dp: exact official C/three-people image followed by lowercase `irvia`, reading Cirvia once. The only trailing control is the existing notification bell, with its real unread badge and route. Header stays white while scrolling.
- Electric Blue `#2563EB` applies to D1 surfaces through `CommunityTheme`; the root `AppTheme` and authentication screens are unchanged.
- Existing real-author avatar strip remains horizontal and uses blue decorative rings. “Tạo tin” explains that Stories are unavailable. Composer and photo shortcut continue to open Create Post; no Story API or alternate publish flow was added.
- Shared PostCard keeps real author/avatar/time, text/image rendering, counters, owner/report actions and navigation. Four equal 48dp actions are exactly **Thích | Bình luận | Lưu | Chia sẻ**, each icon left and label right. Like/Save use filled blue icons/selection for active state; labels remain fixed. Bookmark tooltip still changes to “Bỏ lưu bài viết”. Busy/error/controller behavior is retained.
- Shared bottom bar has four aligned side icons, no visible captions, accessible tooltip/semantic labels and a 60dp blue center plus. Its center is **26dp higher** than the others; it overlaps the bar's top edge by **24dp**. Existing route callbacks and Task 20 return-to-existing-Feed behavior are preserved.
- Android adaptive/legacy launcher icons use the same C symbol on white, without a wordmark. Manifest references are unchanged. The official foreground PNG is copied exactly; no package/icon generator was added.

## Actual screenshots

These are real Flutter/native Android captures, not image mockups. UI QA used the existing isolated REST/MySQL test runtime from Task 20, real persisted test accounts/posts/counts and real Like/Save mutations. The posts called “Task20 feed item…” and gradient test attachments belong to that existing API dataset; D1 added no fixture data or mock repository to the app. Normal app entrypoint remains API mode on port 8888.

| View | Capture |
|---|---|
| Before D1 | [Home baseline](assets/d1/home-before.png) |
| Home top at 360 / 393 / 430dp | [360](assets/d1/home-top-360.png), [393](assets/d1/home-top-393.png), [430](assets/d1/home-top-430.png) |
| Text post/actions | [360](assets/d1/text-actions-360.png), [393](assets/d1/text-actions-393.png), [430](assets/d1/text-actions-430.png) |
| Image post/actions | [360](assets/d1/image-actions-360.png), [393](assets/d1/image-actions-393.png), [430](assets/d1/image-actions-430.png) |
| Like states | [Inactive](assets/d1/like-inactive.png), [active](assets/d1/like-active.png) |
| Bookmark states | [Inactive](assets/d1/bookmark-inactive.png), [active](assets/d1/bookmark-active.png) |
| Feed bottom clearance | [Bottom](assets/d1/feed-bottom.png) |
| Native 360dp, 130% text | [Home](assets/d1/accessibility-home-360-130.png), [actions](assets/d1/accessibility-actions-360-130.png) |
| Android launcher | [Actual launcher screenshot](assets/d1/android-launcher.png) |

Pixel_9_Pro API 37 emulator, density 480 (3×); temporary widths 1080/1179/1290 physical pixels correspond to 360/393/430dp. Original 1280×2856 resolution and system font scale 1.0 were restored after capture. Screenshots show no passwords, OTPs, tokens or operator emails.

## Logo and reference fidelity

Source PNG: 319×346, ARGB, 61,803 fully transparent pixels; 1,919 antialiased partial-alpha pixels. SHA-256 of both original and `drawable-nodpi/cirvia_launcher_mark.png`: `7B1A3B90D9EA4ECB2382DB7ECA815A8410DEA5DD0455CF4CFEB503B2BE2B5C77`.

No crop or padding removal was needed. Home uses the complete image at 36dp height, preserving its proportions and all people details. Wordmark uses the existing platform font, no unlicensed/custom runtime font. Legacy icons were resampled at 48/72/96/144/192px with a white background. Adaptive foreground is 53.47×58dp centered in its layer; maximum opaque-content radius is approximately 31.71dp, inside the 33dp safe-zone radius. The actual Pixel launcher mask was inspected and the symbol is intact.

No separate bottom-bar reference screenshot was available in this turn. The repository's `project/prompts/mobile/design/image.png` depicts a Profile section, not the bottom bar. Geometry follows the owner's explicit dimensions: 60dp plus, 24dp overlap and 26dp elevation above four aligned icons. This is the remaining reference-match limitation for owner review. Auth/Profile/splash branding beyond shared D1 components is intentionally reserved for later work.

## Checks actually run

| Check | Actual result |
|---|---|
| Baseline analyze | 0 errors/warnings, 18 pre-existing infos; exit 1 |
| Baseline targeted Flutter tests | 31 passed |
| Full final `flutter test --no-pub --reporter expanded` | **251 passed** |
| D1 geometry + PostCard matrix | 21 passed across 360/393/430dp, text 100/130/200%; short, long, image, long-name, busy/error cases |
| Final header checks | Nine passed, including left 16dp, white scrolled header, exact asset and sole bell |
| Final analyze | **0 errors, 0 warnings, 16 existing infos**, exit 1; two old BottomNav opacity infos disappeared |
| Real API/native UI | Login, fixed labels, Like toggle/restore, Bookmark toggle/restore, Comment, Notification and Create Post passed |
| Extra native checks | Explore, Profile return with exactly one Feed request, honest Share/Chat/Story feedback, 130% native text and Android Back from composer passed |
| Normal Android APK | Build succeeded on retry, correct normal package, streamed installation succeeded |
| Launcher | Actual Android launcher screenshot inspected; official C/people icon intact |
| Scope/diff | Compared with the D1 snapshot; unrelated auth/controllers/repositories/router/theme/lockfile remain unchanged |

[Native results](assets/d1/native-checks.json) and [extra native results](assets/d1/native-extra-checks.json) contain only pass/fail checks. Unit data remains in tests. Screenshot helpers/artifacts under `mobile/build/d1-tools` are ignored local QA; they read only existing private fixture credentials in memory with driver communication logging disabled. No fixture credentials are compiled into the normal app.

The first extended layout pass exposed a real unequal button height at 200% text (48.56dp versus 48dp); the component now uses fixed 48dp height. Geometry assertions account only for sub-pixel float rounding, retain equal-width/equal-height/order/horizontal checks and include pending Bookmark spinner. Presentation expectations were updated for the approved blue/fixed labels; permissions and business assertions were retained. Native inspection also caught the inherited centered/tinted AppBar; this was corrected and all affected screenshots recaptured.

Initial universal APK packaging failed with `There is not enough space on the disk` while copying a generated APK. Only duplicate/intermediate APKs created by D1 were removed, then the explicit x64 build completed successfully. No database backups or prior task artifacts were deleted. Existing Gradle/Kotlin support warnings were not addressed through dependency upgrades in this UI task.

## Files and reusable components

Reuse: `FeedScreen`, `PostCardWidget`, `PostInteractionBar`, `PostActionButton`, `BookmarkButton`, `AuthorIdentity`, `ProfileAvatar`, `NotificationBell` and `BottomNavBar`; all keep existing repositories/controllers/callbacks.

Modified presentation: Feed screen, the four shared post widgets, BottomNavBar, optional avatar/author/bell color parameters and `test/post_card_layout_test.dart`. Added `CommunityTheme`, `CirviaWordmark` and `test/d1_home_branding_test.dart`. Asset/config changes: one asset registration in pubspec, five existing launcher PNGs replaced, a copied foreground PNG plus foreground/adaptive XML. Added ADR 0018, this report and actual screenshot/check artifacts. Full paths and D1-only line statistics are linked in the accompanying [diff summary](assets/d1/diff-summary.txt).

`pubspec.lock` SHA-256 remains `AF8D8F587E747651717B224976B817B7882453977681E9409A10135A989F6CDA`, identical to the D1 baseline. No dependency version changed. No backend, database, Flyway, API, auth, router, model, repository, business policy, checking rule, iOS or splash modification was made. No commit/push.

## APK, rollback and limits

Installed normal APK: `mobile/build/d1-cirvia-debug.apk`, package `vn.cirvia.cirvia_mobile`, normal `lib/main.dart`, API `http://10.0.2.2:8888/api/v1`. SHA-256: `7D34A8AE3CDCD86FD684CA59DBBF169B5F49CE5B1620BD9D95908BEEA4A2A454`. The Flutter engine included is x86_64: this artifact is for the tested emulator, not an ARM-phone release. Data was retained through `adb install -r`; no app clear/uninstall or authentication bypass was used. The separate `.benchmark` package remains test-only on the existing isolated API.

Physical Android/OEM launchers and release FPS were not tested; no 60 FPS claim is made. Share, Chat and Stories are still unavailable by design. Fitted horizontal labels retain full semantic text; their visual size is constrained by the four-column layout when accessibility text is enlarged. Main Auth/Profile/Settings/Friends/Notifications page designs and splash are unchanged outside the explicitly shared card/navigation presentation.

The pre-existing workspace contains Tasks 7–20 changes. Rollback only D1-listed files against `mobile/build/d1-before` and preserve those earlier edits and the supplied logo. Do not reset the worktree. D1 stops here for visual approval before D2 Profile Redesign.
