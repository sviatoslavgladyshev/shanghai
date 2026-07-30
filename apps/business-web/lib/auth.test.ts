import { describe,expect,it } from "vitest";
import { authErrorMessage,challengeForStep,isNetworkError,isUnrecoverableAuthError,normalizeEmail,passwordError,safeReturnTo,validEmail } from "./auth-utils";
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
  it("hides Cognito and AWS jargon from passthrough errors",()=>{
    expect(authErrorMessage(new Error("Cognito access token is unavailable."))).not.toMatch(/Cognito|AWS/i);
    expect(authErrorMessage(new Error("Amazon SES is still in sandbox mode."))).toMatch(/подтвердить email|поддержк/i);
  });
  it("treats deleted Cognito sessions as unrecoverable",()=>{
    expect(isUnrecoverableAuthError(new Error("User does not exist."))).toBe(true);
    expect(isUnrecoverableAuthError(new Error("AUTH_REQUIRED: Cognito session is no longer valid."))).toBe(true);
    expect(isUnrecoverableAuthError(named("NotAuthorizedException"))).toBe(true);
    expect(isUnrecoverableAuthError(new Error("Network offline"))).toBe(false);
    // Amplify offline noise must not force logout.
    expect(isUnrecoverableAuthError(new Error("Token is unavailable"))).toBe(false);
    expect(isUnrecoverableAuthError(new TypeError("Failed to fetch"))).toBe(false);
    // Transient HTTP 401 during token refresh races must not force logout.
    expect(isUnrecoverableAuthError({ status: 401, message: "Unauthorized" })).toBe(false);
  });
  it("detects connectivity failures",()=>{
    expect(isNetworkError(new TypeError("Failed to fetch"))).toBe(true);
    expect(isNetworkError(new Error("NetworkError when attempting to fetch resource."))).toBe(true);
    expect(isNetworkError(new Error("User does not exist."))).toBe(false);
  });
  it("routes SMS, email, TOTP and new-password challenges",()=>{expect(challengeForStep("CONFIRM_SIGN_IN_WITH_SMS_CODE")).toBe("sms");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_EMAIL_CODE")).toBe("email");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_TOTP_CODE")).toBe("totp");expect(challengeForStep("CONFIRM_SIGN_IN_WITH_NEW_PASSWORD_REQUIRED")).toBe("new-password");expect(challengeForStep("FUTURE_UNKNOWN_STEP")).toBeUndefined()});
  it("preserves only safe protected-route destinations",()=>{expect(safeReturnTo("/bookings")).toBe("/bookings");expect(safeReturnTo("//evil.example")).toBe("/overview")});
  it("restores the complete real production configuration",()=>expect(validateRuntimeConfig(production)).toEqual(production));
  it("production cannot select mock authentication",()=>expect(()=>validateRuntimeConfig({...production,authMode:"mock"})).toThrow(/Mock authentication|Only real Cognito/));
  it("allows mock authentication only in dev_preview",()=>{
    const preview=validateRuntimeConfig({
      ...production,
      environment:"dev_preview",
      authMode:"mock",
      cognitoUserPoolId:"ap-east-1_previewMock",
      cognitoHostedUiDomain:"https://preview-mock.auth.ap-east-1.amazoncognito.com",
      cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_previewMock",
      cognitoWebClientId:"preview-mock-web-client",
    });
    expect(preview.authMode).toBe("mock");
  });
  it.each(["PasswordResetRequiredException","InvalidPasswordException","LimitExceededException","TooManyRequestsException"])("maps %s",name=>expect(authErrorMessage(named(name))).not.toContain("undefined"));
});
