# settings

Task 18 adds `Đổi mật khẩu` under `BẢO MẬT TÀI KHOẢN`, navigating to the protected auth route `/change-password`. Password logic remains in the auth controller/repository and backend; Settings keeps its existing account, edit-profile, session, blocked-users, about and logout navigation.

Task 15 reuses AuthController and the private /auth/me projection. Screens only
render current account/session state; Edit Profile and Blocked Users keep their
existing routes, repositories and controllers. No account API, refresh flow,
device registry, mock data or migration is introduced. Version/build metadata
comes from Flutter build defines populated from pubspec.

Logout and authentication failure are coordinated by AuthController, ApiClient,
SessionManager and the application navigator. Widgets never call HTTP or manage
tokens. Public-profile DTOs remain separate from private account data.
