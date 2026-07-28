import type { BusinessRole } from "@/lib/business-context";

export type Member = {
  userSub: string;
  email: string;
  displayName: string;
  role: string;
  status: string;
  createdAt: string;
};

export type Invitation = {
  id: string;
  email: string;
  role: string;
  status: string;
  createdAt: string;
  expiresAt: string;
};

export type TeamRow =
  | {
      kind: "member";
      id: string;
      email: string;
      displayName: string;
      role: string;
      status: string;
      since: string;
      member: Member;
    }
  | {
      kind: "invitation";
      id: string;
      email: string;
      displayName: string;
      role: string;
      status: "invited";
      since: string;
      invitation: Invitation;
    };

export type RoleFilter = "all" | BusinessRole;
export type StatusFilter = "all" | "active" | "invited" | "inactive";

export type ConfirmKind =
  | { type: "disable"; member: Member }
  | { type: "enable"; member: Member }
  | { type: "remove"; member: Member }
  | { type: "revoke"; invitation: Invitation };
