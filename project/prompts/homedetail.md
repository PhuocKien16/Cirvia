# CIRVIA – IMPLEMENT STITCH UI WITH REAL BACKEND INTEGRATION

## ROLE

You are a Senior Flutter Developer, Spring Boot Backend Engineer, and Mobile UI/UX Engineer working on the existing Cirvia social networking application.

Your task is to implement the five provided Stitch UI designs in the existing Flutter project while integrating all supported functionality with the real Spring Boot REST API and MySQL database.

**CRITICAL: This is an existing working project, not a new project.**

Do not rebuild the architecture, authentication system, backend, database, or application from scratch.

## 1. PROJECT CONTEXT

Cirvia uses:

- Mobile: Flutter / Dart / Material 3
- Backend: Spring Boot REST API
- Database: MySQL
- Database migrations: Flyway
- Web Admin: Existing separate application
- Authentication: Existing authentication and JWT implementation, where applicable
- Architecture: Client–Server using REST API

The Flutter application, Spring Boot backend, and Web Admin are already communicating successfully.

Authentication has been tested and works.

Preserve the working integration.

## 2. PRIMARY OBJECTIVE

Recreate the five Stitch designs as accurately as possible:

1. Home Feed
2. Create Post
3. Post Detail
4. Comments
5. User Profile

Use the provided Stitch screenshots as the primary visual reference.

Aim for high visual fidelity in:

- Layout
- Colors
- Typography
- Spacing
- Component dimensions
- Borders
- Rounded corners
- Icons
- Image positioning
- Navigation
- Floating action button
- Responsive behavior

Do not introduce an unrelated UI style.

Preserve the Cirvia mint-green visual identity.

## 3. ABSOLUTE REQUIREMENT – REAL DATA ONLY

Do not use mock data, fake data, hardcoded user information, or sample social media posts.

Specifically:

- No hardcoded usernames.
- No hardcoded avatars.
- No fake post content.
- No fake post images.
- No hardcoded like counts.
- No hardcoded comment counts.
- No fake profile statistics.
- No artificially generated timestamps.
- No mock repositories.
- No mock API responses.
- No placeholder lists pretending to be real database records.
- No silent fallback from API mode to mock mode.

All dynamic information must come from the existing Spring Boot REST API backed by MySQL.

Flutter must never connect directly to MySQL.

Static interface labels, icons, colors, and appropriate empty-state illustrations are allowed.

If the database has no posts, show a professional empty state:

"Chưa có bài viết nào."

Do not fill the screen with fake posts.

If a request fails, display an appropriate error state and retry action.

Never fabricate successful API responses.

## 4. MANDATORY PROJECT INSPECTION

Before modifying code:

1. Inspect the existing Flutter project structure.
2. Inspect routing and navigation.
3. Inspect the current authentication flow.
4. Inspect the configured API base URL.
5. Inspect HTTP clients, interceptors, and token handling.
6. Inspect models, repositories, services, and state management.
7. Inspect Spring Boot controllers and DTOs.
8. Inspect existing database entities.
9. Inspect Flyway migration files.
10. Identify which REST endpoints already exist.

Create an implementation checklist identifying:

- Existing reusable code.
- Existing working endpoints.
- Missing endpoints.
- Missing database fields.
- UI components requiring implementation.
- Features that should be deferred.

Do not assume an API endpoint exists without inspecting the code.

Do not modify unrelated files.

## 5. UI DESIGN REQUIREMENTS

Use these design tokens as initial references, adjusting them where necessary to match the screenshots:

Primary color: #20BFA9
Secondary color: #00A8D6
Mint background: #E5FFF4
App background: #F8FAFB
Surface: #FFFFFF
Primary text: #172B36
Secondary text: #7B8B95

Use:

- Rounded cards.
- Soft borders.
- Subtle shadows.
- Beautiful image presentation.
- Compact post interactions.
- Consistent spacing.
- Modern Vietnamese typography.
- Smooth scrolling.
- Proper Android safe areas.

All user-facing content must be in Vietnamese.

Translate English titles in the screenshots:

- Create → Tạo bài viết
- Post Detail → Chi tiết bài viết
- Comments → Bình luận

Avoid unnecessary visual redesigns.

## 6. SCREEN 1 – HOME FEED

Implement the Home Feed using real posts from the Backend.

### Required data

Retrieve:

- Post ID
- Author ID
- Author display name
- Author avatar URL
- Post content
- Optional image URL
- Creation timestamp
- Like count
- Comment count
- Whether the current user liked the post

Use existing API contracts where available.

### Required behavior

- Load posts from the API.
- Display posts in the feed.
- Support scrolling.
- Open post details.
- Navigate to Create Post.
- Like and unlike posts.
- Open comments.
- Refresh posts.
- Show loading skeletons.
- Show empty and error states.

Use pagination if supported by the existing API.

Do not simulate pagination with fake records.

Preserve the Stitch Home Feed design.

## 7. SCREEN 2 – CREATE POST

Implement post creation using the real authenticated user.

### Required functionality

- Enter post text.
- Select one image from the device.
- Preview the selected image.
- Remove the selected image.
- Submit the post to Spring Boot.
- Display progress while publishing.
- Prevent duplicate submissions.
- Validate user input.
- Display success and error feedback.
- Return to Home Feed after successful publication.
- Refresh the feed to display the newly created post.

### Image handling

Support a maximum of ONE image per post.

Use the existing media upload system if one exists.

If image storage is not implemented, inspect the backend and report the missing capability before implementing or changing storage architecture.

Do not store images directly as arbitrary database blobs without an approved design.

Persist image references through the backend.

### Important

Only display a successful publishing message after the backend confirms success.

Do not append a locally fabricated post as if it were persisted.

## 8. SCREEN 3 – POST DETAIL

Implement a complete Post Detail screen.

Retrieve post information using its actual ID.

Display:

- Real author information.
- Real post content.
- Real post image.
- Real timestamps.
- Real engagement counts.
- Current user's like state.
- Real comments.

Required behavior:

- Open post by ID.
- Like/unlike.
- Open comments.
- Refresh post data.
- Handle deleted or unavailable posts.
- Handle loading and API errors.

Preserve the Stitch layout.

## 9. SCREEN 4 – COMMENTS

Implement real comment functionality.

Required behavior:

- Retrieve comments by post ID.
- Display real comment authors.
- Display real timestamps.
- Submit comments to the API.
- Display newly saved comments.
- Prevent duplicate submissions.
- Support one-level replies if the backend supports them.
- Show appropriate loading and error states.

Do not create artificial comments.

If comment likes or nested replies are not implemented in the backend, keep those actions disabled or remove them temporarily.

Do not make nonfunctional controls appear active.

## 10. SCREEN 5 – USER PROFILE

Retrieve the currently authenticated user's information from the existing Backend.

Display:

- Real avatar.
- Real display name.
- Real username.
- Real biography, if supported.
- Real post count.
- Real posts created by the user.
- Real profile statistics supported by the backend.

Never use the sample profile "Linh Nguyễn" from the Stitch screenshot unless that is genuinely the authenticated user's name.

Do not hardcode followers or following counts.

If follow functionality is not implemented, hide those statistics temporarily.

Use the actual authenticated user ID or existing current-user endpoint.

Do not hardcode user IDs.

## 11. NAVIGATION

Preserve the Stitch bottom navigation design:

- Trang chủ
- Khám phá
- Tạo bài viết
- Tin nhắn
- Cá nhân

The central Create Post button should be visually prominent.

Ensure navigation works correctly.

Do not recreate the whole navigation system if existing routes can be reused.

For unfinished Explore or Chat features:

- Preserve their navigation entry points.
- Do not implement fake content.
- Use an appropriate unfinished-feature state if necessary.

## 12. BACKEND AND DATABASE RULES

Use the existing Spring Boot architecture.

Before creating an endpoint:

1. Check whether the endpoint already exists.
2. Check request and response DTOs.
3. Check existing entities and repositories.
4. Check authorization and ownership rules.
5. Identify the minimum required changes.

If new database structures are necessary:

- Use Flyway migrations.
- Do not manually alter production database tables.
- Do not delete existing data.
- Do not reset the database.
- Do not modify historical migrations already applied.
- Create new versioned migrations only when justified.

Before any schema change, provide the proposed migration for review.

Keep all changes compatible with the existing Web Admin.

Do not break working authentication or authorization.

## 13. SECURITY

Preserve the existing JWT authentication flow.

Ensure:

- Authenticated requests use the existing token mechanism.
- Expired tokens are handled correctly.
- Unauthorized requests are handled safely.
- Users cannot edit or delete other users' posts.
- User identity is determined by the backend.
- Post content is validated server-side.
- Image uploads are validated.
- Sensitive information is not logged.
- No database credentials are embedded in Flutter.

Do not disable security to make integration easier.

## 14. STATE MANAGEMENT AND ARCHITECTURE

Follow the project's existing architecture.

Reuse the existing state-management solution.

Separate:

- UI components.
- State management.
- API services.
- Repositories.
- Data models.

Create reusable Flutter widgets for:

- Post cards.
- Author headers.
- Like buttons.
- Comment items.
- Image previews.
- Loading skeletons.
- Empty states.
- Error states.

Avoid duplicated logic.

Do not introduce an entirely new architectural pattern without justification.

## 15. FEATURE SCOPE

Prioritize:

1. Home Feed.
2. Create Post.
3. Post Detail.
4. Comments.
5. User Profile.

Do not implement these future features now unless already supported:

- Stories.
- Group chat.
- Voice calls.
- Video calls.
- Complex follow systems.
- AI writing suggestions.
- Advanced location tagging.
- Advanced sharing.

Keep the design extensible for future modules.

## 16. TESTING REQUIREMENTS

After implementation:

- Run Flutter static analysis.
- Verify Flutter builds successfully.
- Test actual API requests.
- Verify authentication remains functional.
- Test creating a real post.
- Test retrieving the created post.
- Test like/unlike.
- Test adding comments.
- Test profile data retrieval.
- Test empty database states.
- Test API failure handling.
- Test image upload if supported.
- Check that Web Admin integration remains unaffected.

Verify that persisted data remains available after restarting the Flutter application.

Do not claim a test passed unless it was actually executed.

## 17. IMPLEMENTATION WORKFLOW

Do not implement all five screens in one uncontrolled operation.

### Phase A – Inspection

Analyze the existing project and report the implementation plan.

### Phase B – Design System

Implement reusable UI components matching Stitch.

### Phase C – Home Feed

Implement the complete Home Feed and connect it to the real API.

### Phase D – Create Post

Implement post creation, persistence, and image handling.

### Phase E – Post Detail and Comments

Implement real interactions and backend integration.

### Phase F – Profile

Implement profile data and user post history.

### Phase G – Verification

Run tests, review UI fidelity, and verify data persistence.

After each phase, summarize modified files, implemented features, and verification results.

## 18. IMPORTANT RESTRICTIONS

DO NOT:

- Create a new Flutter project.
- Rebuild the Spring Boot backend.
- Replace existing authentication.
- Change working API configurations unnecessarily.
- Generate mock social media data.
- Hardcode profile information.
- Hardcode post statistics.
- Bypass REST API.
- Connect Flutter directly to MySQL.
- Delete existing database tables.
- Change historical Flyway migrations.
- Introduce unnecessary dependencies.
- Implement unrelated future features.
- Make major architectural changes without approval.

## 19. FIRST ACTION

Start by inspecting the repository.

Then provide:

1. Current project structure analysis.
2. Existing API and database capability report.
3. Mapping between the five Stitch screens and backend endpoints.
4. Missing functionality and required changes.
5. Implementation sequence.
6. Potential integration risks.

**STOP after this analysis and wait for my approval before modifying code.**

Once approved, begin implementation with the Home Feed screen.

The final objective is a visually accurate Cirvia Flutter interface using real, persistent MySQL data through Spring Boot REST APIs, without mock content or broken existing functionality.