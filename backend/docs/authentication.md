# Authentication

Passwords use Argon2id. Access JWTs are short-lived. Opaque refresh tokens are
stored only as SHA-256 hashes combined with a server pepper. Rotation revokes
the old session; reuse revokes the complete token family. Logout and logout-all
revoke server sessions.

`AuthProvider` is an external boundary for future Apple, WeChat, phone or
Cognito adapters. Business authorization requires both a role and membership
in the target organization. Browser clients should receive refresh tokens in
Secure, HttpOnly, SameSite cookies; never localStorage.
