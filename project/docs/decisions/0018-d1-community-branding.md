# ADR 0018 — D1 community branding and Android icon

Status: implemented for D1, 16 November 2026; pending owner visual approval before D2.

The owner explicitly authorized `D1-Cirvia-HomeFeed-Logo-Redesign-Codex-FULL.md`, Electric Blue `#2563EB`, asset registration and Android launcher resources. These narrow branding exceptions to the usual UI-only pubspec/Android boundary do not authorize dependency, router, auth, controller or backend changes.

Use the exact supplied transparent `mobile/assets/branding/cirvia_logo.png`. Its SHA-256 is `7B1A3B90D9EA4ECB2382DB7ECA815A8410DEA5DD0455CF4CFEB503B2BE2B5C77`; the adaptive foreground source is a byte-identical copy. No redraw, trace, recoloring, image generation, brand-board embedding or cropping is used. Legacy launcher PNGs are rescaled onto white; adaptive content fits the 66dp safe-zone circle.

Keep `AppTheme` unchanged. `CommunityTheme` owns D1 colors for Feed, shared PostCard actions and shared navigation. Optional presentation colors on existing avatar/identity/bell widgets preserve their defaults elsewhere. Auth, Profile page layouts, Settings, Friends, Notifications, splash and iOS assets retain their existing implementation. Profile/Saved/Detail intentionally receive the shared card/action/navigation presentation only.

Reuse existing repositories/controllers and routes. Story-ready avatars remain real Feed authors; the first “Tạo tin” item explains that Story creation is unavailable. Composer/photo/center-plus use the existing Create Post route. Share and Chat retain their existing unavailable feedback. Like and Save keep real state, counts, pending/error handling and backend synchronization; fixed action labels are Thích, Bình luận, Lưu, Chia sẻ with horizontal icon/text.

Use a 60dp center button overlapping a 64dp bar by 24dp, with its center 26dp above the side-icon centers. Four side controls keep 48dp tap targets and semantic/tooltip labels. The scaffold reserves bottom space and SafeArea protects system gestures. Remove IntrinsicHeight from the action row; do not introduce data fetches or replace Task 20 state/navigation logic.

Validation, real screenshots, build results, file diff and remaining limits are in [the D1 report](../reports/d1-home-feed-branding.md). Roll back individual D1 files/resources against `mobile/build/d1-before`; preserve the pre-existing Tasks 7–20 changes and the owner asset. No database rollback is required. No automatic commit/push and no D2 work.
