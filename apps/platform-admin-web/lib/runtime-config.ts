"use client";
export type RuntimeConfig = {
  apiBaseUrl: string;
  cognitoUserPoolId: string;
  cognitoHostedUiDomain: string;
  cognitoIssuer: string;
  cognitoAdminClientId: string;
};
let cached: Promise<RuntimeConfig> | undefined;
export function runtimeConfig() {
  cached ??= fetch("/runtime-config.json", {cache:"no-store"}).then(async response => {
    if(!response.ok) throw new Error("Platform admin runtime configuration is unavailable.");
    return validateRuntimeConfig(await response.json());
  });
  return cached;
}
export function validateRuntimeConfig(value:unknown):RuntimeConfig{
 if(!value||typeof value!=="object")throw new Error("Invalid platform admin runtime configuration.");
 const c=value as Record<string,unknown>;
 for(const key of ["apiBaseUrl","cognitoUserPoolId","cognitoHostedUiDomain","cognitoIssuer","cognitoAdminClientId"]){
  if(typeof c[key]!=="string"||!c[key])throw new Error(`Missing runtime configuration: ${key}`);
 }
 if(!new URL(String(c.cognitoHostedUiDomain)).hostname.includes(".auth."))throw new Error("Invalid Cognito hosted UI domain.");
 if(!new URL(String(c.cognitoIssuer)).hostname.startsWith("cognito-idp."))throw new Error("Invalid Cognito issuer.");
 if("cognitoWebClientId" in c)throw new Error("Business web client must not configure the admin portal.");
 return c as RuntimeConfig;
}
