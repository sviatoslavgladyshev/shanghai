/** Shared HTML shell matching Ateno Interra transactional emails. */

export type AtenoEmailShellInput = {
  title: string;
  headline: string;
  body: string;
  bodyHtml?: string;
  ctaUrl: string;
  ctaLabel: string;
  footerNote?: string;
  siteUrl: string;
  badge?: string;
};

const LOGO_URL =
  "https://firebasestorage.googleapis.com/v0/b/oyola-ai.firebasestorage.app/o/company-logo-with-text.png?alt=media&token=4ea85778-b703-4a86-8626-315b4a51f9b3";
const HERO_URL =
  "https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?w=600&q=80&auto=format&fit=crop";

export function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

export function greetingForName(firstName?: string | null): string {
  const first = String(firstName ?? "").trim().split(/\s+/)[0] ?? "";
  return first ? `Hi ${first},` : "Hi there,";
}

export function renderAtenoEmailShell(input: AtenoEmailShellInput): string {
  const badge = escapeHtml(input.badge ?? "Ateno");
  const siteUrl = escapeHtml(input.siteUrl.replace(/\/$/, ""));
  const ctaUrl = escapeHtml(input.ctaUrl);
  const headline = escapeHtml(input.headline);
  const title = escapeHtml(input.title);
  const ctaLabel = escapeHtml(input.ctaLabel);
  const footerNote = input.footerNote
    ? `<div class="footer-note">${input.footerNote}</div>`
    : "";

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width,initial-scale=1"/>
  <meta name="color-scheme" content="light only"/>
  <meta name="supported-color-schemes" content="light"/>
  <title>${title}</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
      line-height: 1.5;
      color: #1d1d1f;
      margin: 0;
      padding: 0;
      background-color: #ffffff;
      -webkit-font-smoothing: antialiased;
    }
    .wrapper {
      width: 100%;
      background-color: #ffffff;
      padding: 40px 20px;
      box-sizing: border-box;
    }
    .container {
      max-width: 500px;
      margin: 0 auto;
      background-color: #ffffff;
    }
    .header {
      text-align: center;
      margin-bottom: 40px;
    }
    h1 {
      font-size: 24px;
      font-weight: 600;
      letter-spacing: -0.003em;
      margin: 0 0 16px;
      text-align: center;
      color: #1d1d1f;
    }
    .content {
      font-size: 15px;
      font-weight: 400;
      letter-spacing: -0.01em;
      color: #1d1d1f;
    }
    .content p {
      margin: 0 0 16px;
      text-align: center;
    }
    .button-container {
      text-align: center;
      margin: 32px 0;
    }
    .button {
      display: inline-block;
      padding: 12px 24px;
      background-color: #0071e3;
      color: #ffffff !important;
      -webkit-text-fill-color: #ffffff;
      text-decoration: none;
      border-radius: 8px;
      font-size: 15px;
      font-weight: 400;
    }
    .badge {
      display: inline-block;
      padding: 4px 12px;
      background: #f5f5f7;
      border-radius: 999px;
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: #6e6e73;
      margin-bottom: 20px;
    }
    .small-note {
      margin-top: 24px;
      font-size: 13px;
      color: #86868b;
      line-height: 1.6;
      text-align: center;
      word-break: break-all;
    }
    .footer-note {
      margin-top: 20px;
      padding: 16px;
      background: #f5f5f7;
      border-radius: 10px;
      font-size: 13px;
      color: #6e6e73;
      line-height: 1.6;
      text-align: center;
    }
    .divider {
      border-top: 1px solid #d2d2d7;
      margin: 32px 0;
    }
    .footer {
      font-size: 12px;
      color: #86868b;
      text-align: center;
      line-height: 1.4;
      margin-top: 40px;
    }
  </style>
</head>
<body style="margin:0;padding:0;background:#ffffff !important;">
  <table width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#ffffff" style="background:#ffffff !important;">
    <tr>
      <td align="center" style="padding:40px 20px;background:#ffffff !important;">
        <div class="wrapper" style="background:#ffffff !important;padding:0;">
          <div class="container" style="background:#ffffff !important;max-width:500px;margin:0 auto;">
            <div class="header" style="text-align:center;margin-bottom:40px;">
              <img src="${LOGO_URL}" alt="Ateno" width="140" style="max-width:140px;height:auto;display:block;margin:0 auto;" />
            </div>

            <img
              src="${HERO_URL}"
              alt="Ateno"
              width="500"
              style="width:100%;max-width:500px;height:auto;min-height:220px;object-fit:cover;border-radius:12px;display:block;margin:0 auto 32px;background:#f5f5f7;"
            />

            <div style="text-align:center;margin-bottom:20px;">
              <span class="badge">${badge}</span>
            </div>

            <h1>${headline}</h1>

            <div class="content">
              <p>${input.body}</p>
              ${input.bodyHtml ?? ""}

              <div class="button-container">
                <a href="${ctaUrl}" class="button">${ctaLabel}</a>
              </div>

              <p class="small-note">
                Button not working? Copy and paste this link into your browser:<br/>
                <a href="${ctaUrl}" style="color:#0071e3;text-decoration:none;">${ctaUrl}</a>
              </p>

              ${footerNote}

              <div class="divider"></div>

              <p style="font-size:13px;color:#86868b;">Questions? Reply to this email or reach us at <a href="mailto:info@ateno.co" style="color:#0071e3;text-decoration:none;">info@ateno.co</a></p>
            </div>

            <div class="footer">
              <p style="margin:0;">Ateno Inc.</p>
              <p style="margin:4px 0 0;">&copy; 2026 Ateno Inc. All rights reserved.</p>
              <p style="margin:6px 0 0;"><a href="${siteUrl}" style="color:#86868b;text-decoration:none;">ateno.co</a> · <a href="${siteUrl}/privacy" style="color:#86868b;text-decoration:none;">Privacy Policy</a> · <a href="${siteUrl}/terms" style="color:#86868b;text-decoration:none;">Terms of Service</a></p>
            </div>
          </div>
        </div>
      </td>
    </tr>
  </table>
</body>
</html>`;
}
