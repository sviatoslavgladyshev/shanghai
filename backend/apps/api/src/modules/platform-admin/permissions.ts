export type AdminRole="super_admin"|"support"|"reviewer";
export const platformAdminPermissions:Record<AdminRole,ReadonlySet<string>>={
 super_admin:new Set([
  "read",
  "membership.write",
  "business.status",
    "business.verification.write",
  "invitation.revoke",
  "client.status",
  "platform_admin.manage"
 ]),
 support:new Set(["read","membership.write","invitation.revoke"]),
  reviewer:new Set(["read","business.verification.write"])
};
