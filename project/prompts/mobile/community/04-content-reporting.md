# CIRVIA – TASK 04: CONTENT REPORTING

## OBJECTIVE

Implement or complete user reporting functionality for:

1. Posts.
2. Comments.

This is part of Cirvia's community safety and moderation system.

Focus on the reporting workflow only.

Do not implement the entire AI moderation system.

## PROJECT CONTEXT

Cirvia consists of:

- Flutter Mobile App.
- Spring Boot REST API.
- MySQL.
- Flyway.
- Web Admin.

Reporting must integrate with the existing architecture.

## STEP 1 – INSPECT EXISTING MODULES

Before coding:

1. Read AGENTS.md.
2. Inspect Git status.
3. Inspect the backend reports module.
4. Inspect existing report entities.
5. Inspect report-related DTOs.
6. Inspect reporting endpoints.
7. Inspect Web Admin report integration.
8. Inspect Flutter reporting functionality.
9. Inspect existing Flyway migrations.

Reuse current reporting infrastructure whenever possible.

Do not create duplicate tables or endpoints.

## STEP 2 – REPORT POST

Add a "Báo cáo bài viết" action in the existing post menu.

When selected:

- Open a reporting interface.
- Display the target post context.
- Allow selecting a violation reason.
- Support an optional description.
- Submit the report through REST API.
- Confirm successful submission.
- Handle errors correctly.

Suggested reasons:

- Nội dung không phù hợp.
- Spam hoặc quảng cáo.
- Quấy rối hoặc xúc phạm.
- Thông tin sai lệch.
- Nội dung nguy hiểm.
- Lý do khác.

Use the existing backend reason enumeration if already defined.

Do not introduce incompatible reason values.

## STEP 3 – REPORT COMMENT

Add a "Báo cáo bình luận" action to the comment menu.

Reuse the reporting UI where appropriate.

Ensure the submitted report references the correct comment ID.

## STEP 4 – BACKEND VALIDATION

Verify:

- Reports require authentication.
- Target content must exist.
- Target content type is valid.
- Report reason is valid.
- The reporting user is resolved from JWT.
- Duplicate reports are handled according to existing policy.
- The report is persisted in MySQL.
- A newly submitted report has the correct initial status.

Do not trust user IDs supplied by Flutter.

## STEP 5 – WEB ADMIN COMPATIBILITY

Verify that submitted reports can be retrieved through the existing Web Admin API.

Do not redesign Web Admin.

Do not implement unrelated moderation workflows.

If Web Admin cannot display new reports because of an API mismatch, document the issue and fix only the minimum necessary compatibility problem.

## STEP 6 – UI DESIGN

Preserve the Cirvia mint-green Stitch design.

Create a clean reporting interface using:

- Clear violation reason selection.
- Optional description field.
- Submit button.
- Loading state.
- Success confirmation.
- Error feedback.

All UI text must be in Vietnamese.

## STEP 7 – TESTING

Verify:

1. User A reports a post.
2. The report is saved in MySQL.
3. User B reports a comment.
4. The report is saved with the correct target ID.
5. Invalid reasons are rejected.
6. Unauthenticated reporting is rejected.
7. Duplicate reporting follows the existing policy.
8. Web Admin can retrieve submitted reports if that capability already exists.

## RESTRICTIONS

DO NOT:

- Implement AI moderation.
- Automatically delete reported content.
- Automatically ban users.
- Implement Chat or Voice Call.
- Redesign Web Admin.
- Reset database.
- Modify historical migrations.

If schema or API contract changes are required, propose them for approval first.

## FINAL REPORT

Provide:

- Implemented functionality.
- Reused APIs.
- Modified files.
- Database changes.
- Test results.
- Known limitations.

**STOP after Task 04. Do not start Task 05 automatically.**