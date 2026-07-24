import {apiFetch} from "./api";
import {safeReturnTo} from "./auth-utils";

type Identity={memberships:Array<{businessId:string}>};

export function workspaceDestination(membershipCount:number){
  if(membershipCount===0)return "/onboarding/business";
  if(membershipCount===1)return "/overview";
  return "/select-business";
}

export async function resolvePostAuthDestination(requested:string|null){
  const safe=requested?safeReturnTo(requested):null;
  // Explicit deep links, especially invitation acceptance, take precedence.
  if(safe&&safe!=="/overview")return safe;
  const identity=await apiFetch<Identity>("/me");
  return workspaceDestination(identity.memberships.length);
}
