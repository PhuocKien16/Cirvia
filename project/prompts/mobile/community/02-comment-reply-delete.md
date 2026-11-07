# CIRVIA – TASK 02: COMMENT REPLIES & DELETION

## OBJECTIVE

Complete the Comment module by implementing:

1. One-level comment replies.
2. Deletion of the current user's comments.

Focus ONLY on these two functions.

## PROJECT CONTEXT

Cirvia uses Flutter, Spring Boot REST API, JWT, MySQL, and Flyway.

The application already supports creating and displaying comments.

Task 01 should already be completed.

Do not modify Task 01 functionality unless a verified regression requires correction.

## STEP 1 – INSPECTION

Read project instructions and inspect:

- Comment entity.
- CommentController.
- CommentService.
- CommentRepository.
- Comment DTOs.
- CommentApiRepository in Flutter.
- CommentController in Flutter.
- CommentsScreen.
- PostDetailScreen.
- Existing parentCommentId support.
- Existing authorization rules.

Check whether backend support for replies and deletion already exists.

Do not create duplicate implementations.

## STEP 2 – ONE-LEVEL REPLIES

Requirements:

- Users can reply to a top-level comment.
- Display replies underneath their parent comment.
- Use a subtle visual indentation.
- Display author name, avatar, content, and timestamp.
- Support a "Trả lời" action.
- Display the parent comment context when composing a reply.
- Allow canceling reply mode.
- Submit replies through the API.
- Persist replies in MySQL.
- Refresh the comment list after successful submission.

Important:

Cirvia V1 supports ONE level of replies only.

Do not create unlimited nested threads.

If a user replies to a reply, enforce the project's agreed one-level rule on the backend and UI.

## STEP 3 – DELETE COMMENTS

Requirements:

- The comment author can delete their comment.
- Provide a delete action in the comment menu.
- Show a confirmation dialog.
- Verify ownership in Spring Boot.
- Handle replies when the parent comment is deleted.
- Follow the existing soft-delete design if available.
- Update the comment list and count correctly.
- Handle failed deletion requests.

The exact behavior for deleting a parent with replies must be consistent and documented.

Do not physically cascade-delete unrelated user content without approval.

## STEP 4 – SECURITY

Verify:

- User A cannot delete User B's comments.
- Unauthenticated users cannot create replies.
- Replies cannot reference comments belonging to a different post.
- Replies cannot bypass the one-level restriction.
- Deleted or hidden comments cannot be replied to when prohibited by business rules.
- Invalid parent comment IDs are rejected.

## STEP 5 – FLUTTER UI

Preserve the existing Stitch design.

Use:

- Mint-green accents.
- Rounded comment cards.
- Compact avatar presentation.
- Clear reply indentation.
- Vietnamese action labels.

Do not redesign the entire Comments screen.

## STEP 6 – TESTING

Test:

1. User A creates a comment.
2. User B replies to User A.
3. The reply appears underneath its parent.
4. User B deletes their reply.
5. User A deletes their own comment.
6. User B cannot delete User A's comment.
7. Replies cannot exceed one level.
8. Counts remain consistent.
9. Data persists correctly after refreshing.

Use real database records.

## RESTRICTIONS

- No mock data.
- No chat implementation.
- No UI redesign.
- No unrelated API modifications.
- No database reset.
- No historical Flyway changes.

Request approval before any necessary schema migration or destructive data change.

## FINAL REPORT

Provide:

- Implemented features.
- Modified files.
- API changes.
- Database changes.
- Authorization checks.
- Test results.
- Remaining limitations.

**STOP after Task 02. Do not start Task 03 automatically.**