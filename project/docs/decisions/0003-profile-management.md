# Task 07: Profile management

- Scope: existing Flutter controller/repository architecture, users/media/post services and OpenAPI; no Web Admin or authentication replacement.
- Reuse V1 user columns (display_name 50, bio 300, avatar_id 255). No schema migration or data reset.
- Reuse local uploads and /uploads/... references. New upload filenames contain the authenticated owner's ID and a random UUID. New avatar attachments must reference an existing upload owned by the current user. Existing avatar references remain readable and can be retained unchanged. No storage provider migration.
- PATCH /api/v1/users/me allows displayName, bio and avatarId only. Omitted bio/avatar preserve values; explicit null clears. Identity comes exclusively from the authenticated principal.
- GET /users/{id} and /users/{id}/posts require authentication and expose a limited public DTO, including no email. Public posts are PUBLISHED only.
- Requirements PROFILE-01/04 require hidden posts to remain visible to their author: /posts/me returns nondeleted own posts with visibility; other public routes retain PUBLISHED filtering. Published count is obtained separately from the public profile; list metadata counts all own nondeleted posts.
- Pagination is ordered by createdAt and id. Flutter rejects obsolete requests after refresh/logout and deduplicates pages.
- Successful profile updates replace AuthController's current user with the confirmed response. Author presentation uses this confirmed identity for the current account; subsequent API reads obtain current names/avatar from users. Session restore and profile refresh fetch /auth/me.
- Verification: profile security/persistence/upload API tests, pagination/session-race Flutter tests, analyze/test/APK build, Maven compile/test. Real MySQL and device acceptance must be reported separately from H2 and unit tests.
- Image validation decodes JPEG/PNG using JDK ImageIO and WebP using pinned imageio-webp 3.15.0. All uploads are limited to 5 MiB and 20 megapixels before pixel decoding. Reference: https://github.com/haraldk/TwelveMonkeys (standard ImageIO reader SPI; no storage provider change).
