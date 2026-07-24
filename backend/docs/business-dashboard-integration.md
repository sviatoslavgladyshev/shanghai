# Business dashboard integration

The future Next.js dashboard uses the same versioned API. Recommended flow:
short access token in memory and rotating refresh token in Secure/HttpOnly
cookie set by a same-site backend-for-frontend. CORS is an explicit allowlist.
Every organization mutation checks `business_memberships`; global role alone
never grants access to arbitrary businesses.
