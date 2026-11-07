# CIRVIA – TASK 03: MULTI-USER DATA CONSISTENCY & AUTHORIZATION

## OBJECTIVE

Verify and fix data consistency and authorization issues involving multiple authenticated users.

Do not add new features.

Focus on stability, security, and correct synchronization.

## SCOPE

Inspect:

- Authentication.
- User identity.
- Feed retrieval.
- Post creation.
- Post editing.
- Post deletion.
- Likes.
- Comments.
- Comment replies.
- Comment deletion.
- Profile post history.

## STEP 1 – INSPECT

Read project instructions and inspect:

- JWT authentication.
- Spring Security configuration.
- Current-user resolution.
- Post and Comment services.
- Ownership checks.
- Flutter session handling.
- Flutter repositories and controllers.
- UI refresh logic.
- API error handling.

Identify possible stale data or authorization issues.

## STEP 2 – VERIFY MULTI-USER BEHAVIOR

Use two separate test accounts.

Account A:

- Create a post.
- Edit the post.
- Add a comment.
- Delete its own content.

Account B:

- View Account A's post.
- Like the post.
- Comment on the post.
- Reply to Account A's comment.
- Attempt unauthorized modifications.

Verify the correct behavior after each action.

## STEP 3 – DATA CONSISTENCY

Ensure:

- Feed content comes from MySQL through REST API.
- Like counts update correctly.
- Comment counts update correctly.
- Editing a post refreshes displayed content.
- Deleted posts disappear from normal feeds.
- Post Detail displays up-to-date data.
- User Profile displays the correct user's posts.
- Switching accounts does not expose cached private data.
- Restarting the app does not lose persisted records.

Fix verified synchronization issues using the existing architecture.

## STEP 4 – SECURITY

Verify:

- JWT validity and expiration handling.
- Authentication requirements.
- USER/ADMIN role boundaries.
- Post ownership.
- Comment ownership.
- Unauthorized access responses.
- Proper 401/403 behavior.
- No client-side privilege escalation.
- No hardcoded user IDs.
- No exposed credentials.

Do not weaken authentication or authorization to make tests pass.

## STEP 5 – ERROR HANDLING

Verify behavior when:

- Backend is unavailable.
- MySQL is unavailable.
- Access token expires.
- API returns 401 or 403.
- Post has been deleted.
- Network request times out.
- A user attempts a duplicate action.

Errors must not be replaced with mock success responses.

## STEP 6 – TESTING

Run relevant unit and integration tests.

Use safe, clearly identified test records.

Never modify unrelated existing user data.

If the environment lacks a running MySQL instance or two test accounts, report exactly which tests are blocked and provide manual verification instructions.

## RESTRICTIONS

DO NOT:

- Add new features.
- Redesign UI.
- Implement Chat.
- Modify unrelated modules.
- Reset database tables.
- Delete existing user records.
- Replace the security architecture.

## COMPLETION REPORT

Provide:

1. Verified scenarios.
2. Failed scenarios.
3. Bugs fixed.
4. Files modified.
5. Test evidence.
6. Remaining risks.

**STOP after Task 03. Do not automatically begin Task 04.**