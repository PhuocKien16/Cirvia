# CIRVIA – TASK 01: EDIT & DELETE POSTS

## ROLE

You are a Senior Flutter and Spring Boot Developer working on Cirvia.

Project: Cirvia – Social Community Application.

Repository: https://github.com/PhuocKien16/Cirvia

## OBJECTIVE

Implement and verify the ability for authenticated users to edit and delete their own posts.

Focus ONLY on post editing and deletion.

Do not implement unrelated features.

## PROJECT CONTEXT

Current architecture:

- Mobile: Flutter / Dart.
- Backend: Spring Boot REST API.
- Database: MySQL.
- Database Migration: Flyway.
- Authentication: JWT.
- Web Admin: Existing separate application.

The application already supports creating posts, displaying posts, liking posts, and viewing post details.

Preserve all existing functionality.

## STEP 1 – INSPECT THE EXISTING PROJECT

Before modifying code:

1. Read AGENTS.md and project documentation.
2. Inspect the current Git status.
3. Inspect the Post entity.
4. Inspect PostController and PostService.
5. Inspect PostRepository.
6. Inspect Flutter PostController and PostApiRepository.
7. Inspect PostCardWidget and PostDetailScreen.
8. Inspect current authentication and authorization.
9. Inspect existing Flyway migrations.

Identify whether edit and delete APIs already exist.

Reuse existing implementations whenever possible.

Do not create duplicate APIs.

## STEP 2 – IMPLEMENT EDIT POST

Requirements:

- Only the original post author can edit their post.
- Add an "Chỉnh sửa bài viết" action in the post menu.
- Reuse the existing Stitch design system.
- Prefill the editor with the existing post content.
- Support updating text.
- Preserve the existing post image unless the user explicitly replaces or removes it.
- Support a maximum of one image.
- Validate input.
- Send the update through the Spring Boot REST API.
- Save changes to MySQL.
- Update the existing updatedAt timestamp.
- Refresh the UI after successful update.
- Show appropriate loading, success, and error states.

Use an existing endpoint if available.

If no endpoint exists, implement a conventional REST update endpoint while preserving existing API contracts.

## STEP 3 – IMPLEMENT DELETE POST

Requirements:

- Only the post author can delete their own post.
- Add a "Xóa bài viết" action.
- Show a confirmation dialog.
- Never delete immediately when the user taps the menu item.
- Perform deletion through the backend.
- Prefer the project's existing soft-delete strategy.
- Do not physically delete posts or related records without verifying the data model and obtaining approval.
- Hide deleted posts from normal feeds and profiles.
- Prevent interaction with deleted posts.
- Refresh the feed after successful deletion.
- Handle errors correctly.

## STEP 4 – SECURITY

Verify:

- Unauthenticated users cannot edit or delete posts.
- User A cannot edit User B's posts.
- User A cannot delete User B's posts.
- The server derives the current user from authentication.
- Client-supplied author IDs cannot bypass authorization.
- Deleted or hidden posts cannot be modified through ordinary user endpoints.

Enforce permissions in Spring Boot, not only Flutter.

## STEP 5 – FLUTTER UI

Preserve the current Cirvia design:

- Mint-green primary color.
- Rounded cards.
- Existing typography.
- Existing bottom navigation.
- Existing PostCardWidget design.

Do not redesign Home Feed.

Implement only the UI components necessary for editing and deleting posts.

## STEP 6 – TESTING

Verify:

1. User A creates a post.
2. User A edits the post.
3. Updated content appears in Home Feed.
4. Updated content persists after app restart.
5. User B cannot edit User A's post.
6. User B cannot delete User A's post.
7. User A deletes their post.
8. The deleted post disappears from normal feeds.
9. Existing like and comment functionality remains operational.

Use real Backend APIs and MySQL.

Do not use mock data.

## RESTRICTIONS

DO NOT:

- Rebuild the Flutter application.
- Replace authentication.
- Modify unrelated modules.
- Implement comments.
- Implement chat.
- Implement reporting.
- Redesign the UI.
- Reset the database.
- Modify historical Flyway migrations.
- Delete existing user data.
- Change Web Admin without a verified compatibility requirement.

If a database migration is required, explain the change and request approval before applying it.

## COMPLETION REQUIREMENTS

Run relevant Flutter and Backend checks.

Report:

1. Files modified.
2. APIs added or reused.
3. Database changes, if any.
4. Security checks.
5. Tests executed and results.
6. Remaining issues.

Do not claim success without verification.

**STOP after completing Task 01. Do not automatically start Task 02.**