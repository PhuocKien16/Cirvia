# CIRVIA – TASK 05: COMMUNITY MODULE INTEGRATION TEST

## OBJECTIVE

Perform a comprehensive integration and regression review of the Cirvia Community module.

Tasks 01–04 should already be completed.

Focus on verification and necessary bug fixes.

Do not introduce new features.

## 1. MODULES TO VERIFY

- Authentication.
- Home Feed.
- Create Post.
- Edit Post.
- Delete Post.
- Image Upload.
- Like/Unlike.
- Comments.
- One-level Replies.
- Comment Deletion.
- Content Reporting.
- Post Detail.
- Profile Post History.

## 2. BACKEND VERIFICATION

Inspect the corresponding REST APIs.

Verify:

- Correct HTTP methods.
- Correct status codes.
- Request validation.
- Response DTO consistency.
- Authorization.
- Ownership enforcement.
- Database persistence.
- Pagination behavior.
- Soft-delete behavior.
- Error handling.

Do not modify existing API contracts without justification.

## 3. DATABASE VERIFICATION

Inspect:

- Flyway migration history.
- JPA entities.
- MySQL table relationships.
- Foreign keys.
- Indexes.
- Soft-delete fields.
- Referential integrity.

Do not change database schema unless a verified defect requires it.

Do not reset or delete existing data.

## 4. FLUTTER VERIFICATION

Verify:

- No mock data in production flows.
- API requests use the configured backend URL.
- JWT is attached correctly.
- Loading states work.
- Error states work.
- Empty states work.
- Feed refresh works.
- Post interactions update correctly.
- Navigation works.
- UI does not overflow.
- No duplicate submissions.
- No uncaught exceptions.

Preserve the Stitch design.

## 5. MULTI-USER TEST

Use two test accounts.

Test this sequence:

1. User A logs in.
2. User A creates a post.
3. User A edits the post.
4. User A uploads one image.
5. User B logs in.
6. User B views the post.
7. User B likes the post.
8. User B comments.
9. User A replies.
10. User B deletes their own comment or reply.
11. User B reports the post.
12. Verify the report is persisted.
13. User B attempts unauthorized editing.
14. User B attempts unauthorized deletion.
15. Verify both unauthorized operations are rejected.
16. User A deletes the post.
17. Verify the post disappears from normal feeds.
18. Restart the app.
19. Verify all remaining data is consistent.

Use safe test data.

## 6. AUTOMATED CHECKS

Run available checks:

Flutter:

- flutter analyze
- flutter test
- Relevant build verification

Backend:

- Maven compilation
- Relevant unit tests
- Relevant integration tests

Also inspect any existing CI workflow.

Report commands and results.

Do not claim success when a test was not executed.

## 7. UI REVIEW

Compare the existing Flutter screens with the approved Stitch designs:

- Home Feed.
- Create Post.
- Post Detail.
- Comments.
- Profile.

Only fix functional UI problems such as:

- Layout overflow.
- Unreadable text.
- Broken navigation.
- Missing interaction feedback.
- Incorrect loading indicators.

Do not perform a large visual redesign.

## 8. FINAL ACCEPTANCE REPORT

Create a Markdown report containing:

1. Executive summary.
2. Implemented features.
3. Passed tests.
4. Failed tests.
5. Tests not executed.
6. Remaining bugs.
7. Modified files.
8. Database/API compatibility.
9. Security findings.
10. Recommended next development module.

Classify findings:

- P0: Critical blocker.
- P1: Important issue.
- P2: Minor improvement.

Only mark the Community module complete when all mandatory functional and security tests pass.

## RESTRICTIONS

- No new product features.
- No unrelated refactoring.
- No database reset.
- No mock success responses.
- No Chat implementation.
- No Voice Call implementation.
- No major UI redesign.

**STOP after Task 05 and present the acceptance report. Do not automatically begin the next Cirvia module.**