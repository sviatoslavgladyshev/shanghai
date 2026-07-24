import { describe,expect,it } from "vitest";
import { authErrorMessage,challengeForStep,normalizeEmail,passwordError,safeReturnTo,validEmail } from "./auth-utils";
import { validateRuntimeConfig,type RuntimeConfig } from "./runtime-config";

const production:RuntimeConfig={
  environment:"production",authMode:"cognito",
  apiBaseUrl:"https://d25ignn68vj6do.cloudfront.net",
  cognitoUserPoolId:"ap-east-1_8ucf69Kkb",
  cognitoHostedUiDomain:"https://ateno-729545760730-dev.auth.ap-east-1.amazoncognito.com",
  cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_8ucf69Kkb",
  cognitoWebClientId:"51nk7i0fmj05n5uddfb6q3o3s3",
  socialProviders:[],
};
const named=(name:string)=>({name});

describe("custom Cognito authentication",()=>{
  it("normalizes and validates sign-up email",()=>{expect(normalizeEmail(" User@Example.COM ")).toBe("user@example.com");expect(validEmail("user@example.com")).toBe(true)});
  it("enforces the deployed Cognito password policy",()=>{expect(passwordError("short")).toBeTruthy();expect(passwordError("Correct1234")).toBeUndefined()});
  it("maps an existing account",()=>expect(authErrorMessage(named("UsernameExistsException"))).toContain("зарегистрирован"));
  it("maps confirmation-required and incorrect/expired codes",()=>{expect(authErrorMessage(named("UserNotConfirmedException"))).toContain("подтвердите");expect(authErrorMessage(named("CodeMismatchException"))).toContain("Неверный");expect(authErrorMessage(named("ExpiredCodeException"))).toContain("истёк")});
  it("does not enumerate missing users or wrong passwords",()=>expect(authErrorMessage(named("UserNotFoundException"))).toBe(authErrorMessage(named("NotAuthorizedException"))));
  it("routes SMS, email, TOTP and new-password challenges",()=>{expect(challengeForStep("CONFIRM_SIGN_IN_WITH_SMS_CODE")).toBe("sms");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_EMAIL_CODE")).toBe("email");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_TOTP_CODE")).toBe("totp");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_NEW_PASSWORD_REQUIRED")).toBe("new-password");expect(challengeForStep("FUTURE_UNKNOWN_STEP")).toBeUndefined()});
  it("preserves only safe protected-route destinations",()=>{expect(safeReturnTo("/bookings")).toBe("/bookings");expect(safeReturnTo("//evil.example")).toBe("/overview")});
  it("restores the complete real production configuration",()=>expect(validateRuntimeConfig(production)).toEqual(production));
  it("production cannot select mock authentication",()=>expect(()=>validateRuntimeConfig({...production,authMode:"mock"})).toThrow("Only real Cognito"));
  it.each(["PasswordResetRequiredException","InvalidPasswordException","LimitExceededException","TooManyRequestsException"])("maps %s",name=>expect(authErrorMessage(named(name))).not.toContain("undefined"));
});
