"use client";
export type RuntimeConfig = {
  apiBaseUrl: string;
  cognitoUserPoolId: string;
  cognitoHostedUiDomain: string;
  cognitoIssuer: string;
  cognitoAdminClientId: string;
};
export const DEPLOYED_ADMIN_CONFIG={
 apiBaseUrl:"https://d25ignn68vj6do.cloudfront.net",
 cognitoUserPoolId:"ap-east-1_8ucf69Kkb",
 cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_8ucf69Kkb",
 cognitoAdminClientId:"3o7q2v01pnglb7p3jpsnb6adih"
} as const;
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
 for(const [key,expected] of Object.entries(DEPLOYED_ADMIN_CONFIG)){
  if(c[key]!==expected)throw new Error(`Unexpected platform admin configuration: ${key}`);
 }
 return c as RuntimeConfig;
}
