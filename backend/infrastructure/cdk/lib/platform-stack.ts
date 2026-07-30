import path from "node:path";
import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import {
  CfnOutput,
  CfnParameter,
  CustomResource,
  Duration,
  IgnoreMode,
  RemovalPolicy,
  Stack,
  type StackProps,
  aws_certificatemanager as acm,
  aws_cloudfront as cloudfront,
  aws_cloudfront_origins as origins,
  aws_cognito as cognito,
  custom_resources as cr,
  aws_ec2 as ec2,
  aws_ecs as ecs,
  aws_ecs_patterns as patterns,
  aws_ecr_assets as ecrAssets,
  aws_elasticloadbalancingv2 as elbv2,
  aws_logs as logs,
  aws_lambda as lambda,
  aws_iam as iam,
  aws_rds as rds,
  aws_s3 as s3,
  aws_s3_deployment as s3deploy,
  aws_secretsmanager as secrets
} from "aws-cdk-lib";
import type { Construct } from "constructs";

type Configuration = {
  region: string;
  natGateways: number;
  multiAzDatabase: boolean;
  databaseInstanceType: string;
  apiDesiredCount: number;
  logRetentionDays: number;
  deletionProtection: boolean;
  corsOrigins: string;
  workerEnabled: boolean;
  /** ECS Container Insights custom metrics. Off by default — burns CloudWatch free-tier metric quota. */
  containerInsights?: boolean;
  emailDeliveryMode?: "disabled" | "log" | "ses";
  sesRegion?: string;
  invitationFromEmail?: string;
  vapidSecretArn?: string;
  vapidPublicKey?: string;
  apnsSecretArn?: string;
  cognitoDomainPrefix?: string;
  mobileCallbackUrls?: string[];
  webCallbackUrls?: string[];
  platformAdminInvitationTtlHours?: number;
  businessInvitationTtlHours?: number;
  platformAdminInviteFromEmail?: string;
  businessInviteFromEmail?: string;
  domainName?: string;
  certificateArn?: string;
  googleIdentityProviderSecretArn?: string;
  appleIdentityProviderSecretArn?: string;
  googleOauthClientIds?: string;
  googleWebClientId?: string;
  appleOauthClientIds?: string;
  appleServicesClientId?: string;
  publicWebBaseUrl?: string;
  /** Optional Secrets Manager ARN with JSON `{ "apiKey": "sk-..." }` for menu AI. */
  openaiSecretArn?: string;
  /** Optional Secrets Manager ARN with JSON Apple Wallet PEM material. */
  appleWalletSecretArn?: string;
  /**
   * Secrets Manager ARN with JSON
   * `{ "serverKey", "webKey", "securityCode" }` for AMap.
   * Prefer this over baking keys into the ECS task env at deploy time.
   */
  amapSecretArn?: string;
};

export class AtenoPlatformStack extends Stack {
  constructor(scope: Construct, id: string, props: StackProps & { configuration: Configuration }) {
    super(scope, id, props);
    const c = props.configuration;
    if ((c.domainName && !c.certificateArn) || (!c.domainName && c.certificateArn)) {
      throw new Error("domainName and certificateArn must be configured together");
    }

    const here = path.dirname(fileURLToPath(import.meta.url));
    // Walk up from lib/ or dist/lib/ until we find the backend package root.
    let backendRoot = here;
    for (let i = 0; i < 8; i += 1) {
      if (
        existsSync(path.join(backendRoot, "package.json")) &&
        existsSync(path.join(backendRoot, "apps/api/Dockerfile"))
      ) {
        break;
      }
      backendRoot = path.resolve(backendRoot, "..");
    }
    if (
      !existsSync(path.join(backendRoot, "package.json")) ||
      !existsSync(path.join(backendRoot, "apps/api/Dockerfile"))
    ) {
      throw new Error(`Unable to resolve backend root from ${here}`);
    }
    const repositoryRoot = path.resolve(backendRoot, "..");
    const dockerAssetExclude = [
      "cdk.out",
      "cdk.out/**",
      "**/cdk.out",
      "**/cdk.out/**",
      "infrastructure/cdk/cdk.out",
      "infrastructure/cdk/cdk.out/**",
      "infrastructure/cdk/cdk.out-*/**",
      "node_modules",
      "**/node_modules",
      "**/node_modules/**",
      "**/dist",
      "**/dist/**",
      "**/.next",
      "**/.next/**",
      "**/.vite",
      "**/.vite/**",
      ".env",
      ".env.*",
      "**/.env",
      "**/.env.*",
      "coverage",
      "**/coverage/**",
      ".git",
      ".git/**",
    ];
    const vapidSecretArnParameter = c.workerEnabled && !c.vapidSecretArn
      ? new CfnParameter(this, "VapidSecretArn", {
          type: "String",
          noEcho: true,
          description: "ARN of Secrets Manager JSON secret with subject, publicKey and privateKey"
        })
      : undefined;
    const vapidPublicKeyParameter = c.workerEnabled && !c.vapidPublicKey
      ? new CfnParameter(this, "VapidPublicKey", {
          type: "String",
          description: "Public VAPID key exposed to the browser runtime configuration"
        })
      : undefined;
    const apnsSecretArnParameter = c.workerEnabled && !c.apnsSecretArn
      ? new CfnParameter(this, "ApnsSecretArn", {
          type: "String",
          noEcho: true,
          description: "ARN of Secrets Manager JSON secret with APNs privateKey, keyId, teamId and bundleId"
        })
      : undefined;
    const vapidSecretArn = c.vapidSecretArn ?? vapidSecretArnParameter?.valueAsString;
    const vapidPublicKey = c.vapidPublicKey ?? vapidPublicKeyParameter?.valueAsString;
    const apnsSecretArn = c.apnsSecretArn ?? apnsSecretArnParameter?.valueAsString;

    const vpc = new ec2.Vpc(this, "Network", {
      maxAzs: 2,
      natGateways: c.natGateways
    });
    const databaseSecret = new secrets.Secret(this, "DatabaseSecret", {
      generateSecretString: {
        secretStringTemplate: JSON.stringify({ username: "ateno" }),
        generateStringKey: "password",
        excludePunctuation: true,
        passwordLength: 40
      }
    });
    databaseSecret.applyRemovalPolicy(
      c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.DESTROY
    );
    const userPool = new cognito.UserPool(this, "UserPool", {
      userPoolName: `ateno-china-${this.stackName}`,
      selfSignUpEnabled: true,
      signInAliases: { email: true },
      autoVerify: { email: true },
      passwordPolicy: {
        minLength: 10, requireDigits: true, requireLowercase: true,
        requireUppercase: true, requireSymbols: false
      },
      accountRecovery: cognito.AccountRecovery.EMAIL_ONLY,
      mfa: cognito.Mfa.OPTIONAL,
      mfaSecondFactor: { sms: false, otp: true },
      removalPolicy: c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.DESTROY
    });
    const domain = userPool.addDomain("ManagedLoginDomain", {
      cognitoDomain: {
        domainPrefix: c.cognitoDomainPrefix ?? `ateno-${this.account}-${this.stackName.toLowerCase()}`
      }
    });
    const cognitoHostedUiDomain = domain.baseUrl();
    const cognitoIssuer =
      `https://cognito-idp.${this.region}.${this.urlSuffix}/${userPool.userPoolId}`;
    const oauth = {
      flows: { authorizationCodeGrant: true },
      scopes: [cognito.OAuthScope.OPENID, cognito.OAuthScope.EMAIL, cognito.OAuthScope.PROFILE]
    };
    const socialProviders: Array<"Google" | "Apple"> = [];
    const clientProviders = [cognito.UserPoolClientIdentityProvider.COGNITO];
    const googleOauthClientIds = new Set(
      (c.googleOauthClientIds ?? "").split(",").map((value) => value.trim()).filter(Boolean)
    );
    const appleOauthClientIds = new Set(
      (c.appleOauthClientIds ?? "").split(",").map((value) => value.trim()).filter(Boolean)
    );
    let googleWebClientId = (c.googleWebClientId ?? "").trim();
    let appleServicesClientId = (c.appleServicesClientId ?? "").trim();
    if (googleWebClientId) {
      googleOauthClientIds.add(googleWebClientId);
    }
    if (appleServicesClientId) {
      appleOauthClientIds.add(appleServicesClientId);
    }
    let googleProvider: cognito.UserPoolIdentityProviderGoogle | undefined;
    if (c.googleIdentityProviderSecretArn) {
      const secret = secrets.Secret.fromSecretCompleteArn(
        this, "GoogleIdentityProviderSecret", c.googleIdentityProviderSecretArn
      );
      const googleClientId = secret.secretValueFromJson("clientId").unsafeUnwrap();
      googleWebClientId = googleClientId;
      googleOauthClientIds.add(googleClientId);
      googleProvider = new cognito.UserPoolIdentityProviderGoogle(this, "GoogleIdentityProvider", {
        userPool,
        clientId: googleClientId,
        clientSecretValue: secret.secretValueFromJson("clientSecret"),
        scopes: ["openid", "email", "profile"],
        attributeMapping: {
          email: cognito.ProviderAttribute.GOOGLE_EMAIL,
          fullname: cognito.ProviderAttribute.GOOGLE_NAME
        }
      });
      clientProviders.push(cognito.UserPoolClientIdentityProvider.GOOGLE);
    }
    let appleProvider: cognito.UserPoolIdentityProviderApple | undefined;
    if (c.appleIdentityProviderSecretArn) {
      const secret = secrets.Secret.fromSecretCompleteArn(
        this, "AppleIdentityProviderSecret", c.appleIdentityProviderSecretArn
      );
      const appleServicesId = secret.secretValueFromJson("servicesId").unsafeUnwrap();
      appleServicesClientId = appleServicesId;
      appleOauthClientIds.add(appleServicesId);
      appleProvider = new cognito.UserPoolIdentityProviderApple(this, "AppleIdentityProvider", {
        userPool,
        clientId: appleServicesId,
        teamId: secret.secretValueFromJson("teamId").unsafeUnwrap(),
        keyId: secret.secretValueFromJson("keyId").unsafeUnwrap(),
        privateKeyValue: secret.secretValueFromJson("privateKey"),
        scopes: ["name", "email"],
        attributeMapping: {
          email: cognito.ProviderAttribute.APPLE_EMAIL,
          fullname: cognito.ProviderAttribute.APPLE_NAME
        }
      });
      clientProviders.push(cognito.UserPoolClientIdentityProvider.APPLE);
    }
    // Native social (GIS / Apple JS / mobile SDKs) enables portal buttons from
    // OAuth audience allowlists without requiring Cognito Hosted UI IdPs.
    if (googleOauthClientIds.size > 0) {
      socialProviders.push("Google");
    }
    if (appleOauthClientIds.size > 0) {
      socialProviders.push("Apple");
    }

    const socialAuthPepper = new secrets.Secret(this, "SocialAuthPepper", {
      generateSecretString: {
        passwordLength: 48,
        excludePunctuation: true
      }
    });
    socialAuthPepper.applyRemovalPolicy(
      c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.DESTROY
    );

    const portalBucket = new s3.Bucket(this, "BusinessPortal", {
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      encryption: s3.BucketEncryption.S3_MANAGED,
      enforceSSL: true,
      removalPolicy: c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.DESTROY,
      autoDeleteObjects: !c.deletionProtection
    });
    const portalOrigin = origins.S3BucketOrigin.withOriginAccessControl(portalBucket);
    const cleanUrlFunctionCode =
      "function handler(event){var r=event.request;var u=r.uri;" +
      // Next.js static export also emits RSC flight files as index.txt — never serve them to browsers.
      "if(u.endsWith('/index.txt')){r.uri=u.slice(0,-9)+'index.html';return r;}" +
      "if(u.endsWith('.txt')&&u.indexOf('/_next/')===-1){r.uri='/404.html';return r;}" +
      "if(u.endsWith('/'))r.uri=u+'index.html';" +
      "else if(!u.split('/').pop().includes('.'))r.uri=u+'/index.html';" +
      "return r;}";
    const cleanUrlFunction = new cloudfront.Function(this, "BusinessPortalCleanUrls", {
      code: cloudfront.FunctionCode.fromInline(cleanUrlFunctionCode)
    });
    const portalDistribution = new cloudfront.Distribution(this, "BusinessPortalDistribution", {
      defaultRootObject: "index.html",
      defaultBehavior: {
        origin: portalOrigin,
        viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
        cachePolicy: cloudfront.CachePolicy.CACHING_OPTIMIZED,
        functionAssociations: [{
          function: cleanUrlFunction,
          eventType: cloudfront.FunctionEventType.VIEWER_REQUEST
        }]
      },
      additionalBehaviors: {
        "runtime-config.json": {
          origin: portalOrigin,
          viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
          cachePolicy: cloudfront.CachePolicy.CACHING_DISABLED
        },
        "push-sw.js": {
          origin: portalOrigin,
          viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
          cachePolicy: cloudfront.CachePolicy.CACHING_DISABLED
        }
      },
      priceClass: cloudfront.PriceClass.PRICE_CLASS_200,
      httpVersion: cloudfront.HttpVersion.HTTP2_AND_3,
      errorResponses: [
        {
          httpStatus: 403,
          responseHttpStatus: 404,
          responsePagePath: "/404.html",
          ttl: Duration.minutes(5)
        },
        {
          httpStatus: 404,
          responseHttpStatus: 404,
          responsePagePath: "/404.html",
          ttl: Duration.minutes(5)
        }
      ]
    });
    const portalUrl = `https://${portalDistribution.distributionDomainName}`;
    const adminPortalBucket = new s3.Bucket(this, "PlatformAdminPortal", {
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      encryption: s3.BucketEncryption.S3_MANAGED,
      enforceSSL: true,
      removalPolicy: c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.DESTROY,
      autoDeleteObjects: !c.deletionProtection
    });
    const adminPortalOrigin = origins.S3BucketOrigin.withOriginAccessControl(adminPortalBucket);
    const adminCleanUrlFunction = new cloudfront.Function(this, "PlatformAdminCleanUrls", {
      code: cloudfront.FunctionCode.fromInline(cleanUrlFunctionCode)
    });
    const adminPortalDistribution = new cloudfront.Distribution(this, "PlatformAdminPortalDistribution", {
      defaultRootObject: "index.html",
      defaultBehavior: {
        origin: adminPortalOrigin,
        viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
        cachePolicy: cloudfront.CachePolicy.CACHING_OPTIMIZED,
        functionAssociations: [{
          function: adminCleanUrlFunction,
          eventType: cloudfront.FunctionEventType.VIEWER_REQUEST
        }]
      },
      additionalBehaviors: {
        "runtime-config.json": {
          origin: adminPortalOrigin,
          viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
          cachePolicy: cloudfront.CachePolicy.CACHING_DISABLED
        }
      },
      priceClass: cloudfront.PriceClass.PRICE_CLASS_200,
      httpVersion: cloudfront.HttpVersion.HTTP2_AND_3,
      errorResponses: [
        {
          httpStatus: 403,
          responseHttpStatus: 404,
          responsePagePath: "/404.html",
          ttl: Duration.minutes(5)
        },
        {
          httpStatus: 404,
          responseHttpStatus: 404,
          responsePagePath: "/404.html",
          ttl: Duration.minutes(5)
        }
      ]
    });
    const adminPortalUrl = `https://${adminPortalDistribution.distributionDomainName}`;
    const localWebOrigins = ["http://localhost:3000", "http://127.0.0.1:3000"];
    const webCallbackUrls = [
      `${portalUrl}/auth/callback`,
      ...localWebOrigins.map((origin) => `${origin}/auth/callback`),
      ...(c.webCallbackUrls ?? [])
    ].filter((value, index, values) => values.indexOf(value) === index);
    const webLogoutUrls = [
      `${portalUrl}/sign-in`,
      ...localWebOrigins.map((origin) => `${origin}/sign-in`)
    ];
    const mobileClient = userPool.addClient("MobileClient", {
      generateSecret: false, preventUserExistenceErrors: true,
      accessTokenValidity: Duration.minutes(15), idTokenValidity: Duration.minutes(15),
      refreshTokenValidity: Duration.days(30),
      enableTokenRevocation: true,
      authFlows: {
        userPassword: true,
        userSrp: true,
        adminUserPassword: true
      },
      supportedIdentityProviders: clientProviders,
      oAuth: {
        ...oauth,
        callbackUrls: c.mobileCallbackUrls ?? ["ateno://auth/callback"],
        logoutUrls: ["ateno://auth/logout"]
      }
    });
    const webClient = userPool.addClient("BusinessWebClient", {
      generateSecret: false, preventUserExistenceErrors: true,
      accessTokenValidity: Duration.minutes(15), idTokenValidity: Duration.minutes(15),
      refreshTokenValidity: Duration.days(30),
      enableTokenRevocation: true,
      authFlows: {
        userPassword: true,
        userSrp: true,
        adminUserPassword: true
      },
      supportedIdentityProviders: clientProviders,
      oAuth: {
        ...oauth,
        callbackUrls: webCallbackUrls,
        logoutUrls: webLogoutUrls
      }
    });
    const adminClient = userPool.addClient("PlatformAdminWebClient", {
      generateSecret: false,
      preventUserExistenceErrors: true,
      accessTokenValidity: Duration.minutes(15),
      idTokenValidity: Duration.minutes(15),
      refreshTokenValidity: Duration.hours(8),
      enableTokenRevocation: true,
      authFlows: {
        userPassword: true,
        userSrp: true
      },
      supportedIdentityProviders: [cognito.UserPoolClientIdentityProvider.COGNITO],
      oAuth: {
        ...oauth,
        callbackUrls: [`${adminPortalUrl}/auth/callback`, "http://localhost:3001/auth/callback"],
        logoutUrls: [`${adminPortalUrl}/sign-in`, "http://localhost:3001/sign-in"]
      }
    });
    if (googleProvider) {
      mobileClient.node.addDependency(googleProvider);
      webClient.node.addDependency(googleProvider);
    }
    if (appleProvider) {
      mobileClient.node.addDependency(appleProvider);
      webClient.node.addDependency(appleProvider);
    }
    const database = new rds.DatabaseInstance(this, "Database", {
      engine: rds.DatabaseInstanceEngine.postgres({
        // ap-east-1 does not offer 16.3. CDK 2.262 does not yet expose a
        // VER_16_14 constant, so declare the region-supported version.
        version: rds.PostgresEngineVersion.of("16.14", "16")
      }),
      vpc,
      credentials: rds.Credentials.fromSecret(databaseSecret),
      databaseName: "ateno_china",
      instanceType: new ec2.InstanceType(c.databaseInstanceType),
      multiAz: c.multiAzDatabase,
      allocatedStorage: 30,
      maxAllocatedStorage: 200,
      storageEncrypted: true,
      backupRetention: Duration.days(c.deletionProtection ? 14 : 3),
      deletionProtection: c.deletionProtection,
      removalPolicy: c.deletionProtection ? RemovalPolicy.RETAIN : RemovalPolicy.SNAPSHOT,
      publiclyAccessible: false
    });
    const media = new s3.Bucket(this, "Media", {
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      encryption: s3.BucketEncryption.S3_MANAGED,
      enforceSSL: true,
      versioned: true,
      removalPolicy: RemovalPolicy.RETAIN
    });
    const cluster = new ecs.Cluster(this, "Cluster", {
      vpc,
      containerInsightsV2: c.containerInsights
        ? ecs.ContainerInsights.ENABLED
        : ecs.ContainerInsights.DISABLED
    });

    const apiImage = ecs.ContainerImage.fromAsset(backendRoot, {
      file: "apps/api/Dockerfile",
      platform: ecrAssets.Platform.LINUX_ARM64,
      // CDK stages assets below infrastructure/cdk/cdk.out. Excluding them at
      // the CDK fingerprint/copy layer prevents a previous output directory
      // from recursively becoming part of the next Docker asset.
      ignoreMode: IgnoreMode.GLOB,
      exclude: dockerAssetExclude,
    });
    const migrationEnvironment: Record<string, string> = {
      NODE_ENV: "production",
      PORT: "8080",
      LOG_LEVEL: "info",
      AWS_REGION: this.region,
      DB_HOST: database.dbInstanceEndpointAddress,
      DB_PORT: database.dbInstanceEndpointPort,
      DB_NAME: "ateno_china",
      DB_SSL: "true",
      DB_SSL_CA_PATH: "/app/certs/rds-global-bundle.pem",
      S3_REGION: this.region,
      AMAP_BASE_URL: "https://restapi.amap.com",
    };
    const apiEnvironment: Record<string, string> = {
      ...migrationEnvironment,
      COGNITO_USER_POOL_ID: userPool.userPoolId,
      COGNITO_CLIENT_IDS: `${mobileClient.userPoolClientId},${webClient.userPoolClientId},${adminClient.userPoolClientId}`,
      COGNITO_DOMAIN: cognitoHostedUiDomain,
      GOOGLE_OAUTH_CLIENT_IDS: [...googleOauthClientIds].join(","),
      APPLE_OAUTH_CLIENT_IDS: [...appleOauthClientIds].join(","),
      BUSINESS_PORTAL_URL: portalUrl,
      PLATFORM_ADMIN_PORTAL_URL: adminPortalUrl,
      PUBLIC_WEB_BASE_URL: c.publicWebBaseUrl ?? portalUrl,
      PLATFORM_ADMIN_INVITATION_TTL_HOURS: String(c.platformAdminInvitationTtlHours ?? 72),
      BUSINESS_INVITATION_TTL_HOURS: String(c.businessInvitationTtlHours ?? 168),
      CORS_ORIGINS: [portalUrl, adminPortalUrl, c.publicWebBaseUrl, "http://localhost:3001", "http://localhost:3002",
        ...localWebOrigins, ...c.corsOrigins.split(",")]
        .filter((origin): origin is string => typeof origin === "string" && origin.trim().length > 0)
        .map((origin) => origin.trim())
        .filter((value, index, values) => values.indexOf(value) === index).join(","),
      S3_BUCKET: media.bucketName,
      S3_FORCE_PATH_STYLE: "false",
      EMAIL_DELIVERY_MODE: c.emailDeliveryMode
        ?? ((c.invitationFromEmail || c.platformAdminInviteFromEmail || c.businessInviteFromEmail)
          ? "ses"
          : "log")
    };
    const sesRegion = c.sesRegion ?? "ap-southeast-2";
    apiEnvironment.SES_REGION = sesRegion;
    const invitationFromEmail = c.invitationFromEmail
      ?? c.platformAdminInviteFromEmail
      ?? c.businessInviteFromEmail;
    if (invitationFromEmail) {
      apiEnvironment.INVITATION_FROM_EMAIL = invitationFromEmail;
    }
    if (c.platformAdminInviteFromEmail) {
      apiEnvironment.PLATFORM_ADMIN_INVITE_FROM_EMAIL = c.platformAdminInviteFromEmail;
    }
    if (c.businessInviteFromEmail) {
      apiEnvironment.BUSINESS_INVITE_FROM_EMAIL = c.businessInviteFromEmail;
    }
    const secretEnvironment: Record<string, ecs.Secret> = {
      DB_USER: ecs.Secret.fromSecretsManager(databaseSecret, "username"),
      DB_PASSWORD: ecs.Secret.fromSecretsManager(databaseSecret, "password"),
      SOCIAL_AUTH_PEPPER: ecs.Secret.fromSecretsManager(socialAuthPepper)
    };
    const openaiSecret = c.openaiSecretArn
      ? secrets.Secret.fromSecretCompleteArn(this, "OpenAiSecret", c.openaiSecretArn)
      : undefined;
    if (openaiSecret) {
      secretEnvironment.OPENAI_API_KEY = ecs.Secret.fromSecretsManager(openaiSecret, "apiKey");
    }
    const appleWalletSecret = c.appleWalletSecretArn
      ? secrets.Secret.fromSecretCompleteArn(this, "AppleWalletSecret", c.appleWalletSecretArn)
      : undefined;
    if (appleWalletSecret) {
      // Non-secret Pass Type metadata can live in plaintext task env.
      apiEnvironment.APPLE_PASS_TYPE_IDENTIFIER = "pass.co.ateno.booking";
      apiEnvironment.APPLE_TEAM_IDENTIFIER = "D826CAY3JP";
      apiEnvironment.APPLE_PASS_ORGANIZATION = "Ateno Inc.";
      // PEM material must come from Secrets Manager / ECS secret injection.
      secretEnvironment.APPLE_PASS_CERT_PEM = ecs.Secret.fromSecretsManager(
        appleWalletSecret,
        "certPem"
      );
      secretEnvironment.APPLE_PASS_KEY_PEM = ecs.Secret.fromSecretsManager(
        appleWalletSecret,
        "keyPem"
      );
      secretEnvironment.APPLE_WWDR_CERT_PEM = ecs.Secret.fromSecretsManager(
        appleWalletSecret,
        "wwdrPem"
      );
    }
    const amapSecret = c.amapSecretArn
      ? secrets.Secret.fromSecretCompleteArn(this, "AmapSecret", c.amapSecretArn)
      : undefined;
    if (amapSecret) {
      secretEnvironment.AMAP_SERVER_KEY = ecs.Secret.fromSecretsManager(
        amapSecret,
        "serverKey",
      );
      secretEnvironment.AMAP_WEB_KEY = ecs.Secret.fromSecretsManager(
        amapSecret,
        "webKey",
      );
      secretEnvironment.AMAP_SECURITY_CODE = ecs.Secret.fromSecretsManager(
        amapSecret,
        "securityCode",
      );
    }
    const certificate = c.certificateArn
      ? acm.Certificate.fromCertificateArn(this, "ApiCertificate", c.certificateArn)
      : undefined;
    const service = new patterns.ApplicationLoadBalancedFargateService(this, "Api", {
      cluster,
      desiredCount: c.apiDesiredCount,
      publicLoadBalancer: true,
      openListener: false,
      runtimePlatform: {
        cpuArchitecture: ecs.CpuArchitecture.ARM64,
        operatingSystemFamily: ecs.OperatingSystemFamily.LINUX
      },
      circuitBreaker: { rollback: true },
      minHealthyPercent: 0,
      maxHealthyPercent: 200,
      healthCheckGracePeriod: Duration.minutes(5),
      certificate,
      protocol: certificate ? elbv2.ApplicationProtocol.HTTPS : elbv2.ApplicationProtocol.HTTP,
      redirectHTTP: Boolean(certificate),
      taskImageOptions: {
        image: apiImage,
        containerName: "api",
        containerPort: 8080,
        environment: apiEnvironment,
        secrets: secretEnvironment,
        logDriver: ecs.LogDrivers.awsLogs({
          streamPrefix: "api",
          logRetention: c.logRetentionDays >= 90
            ? logs.RetentionDays.THREE_MONTHS
            : logs.RetentionDays.TWO_WEEKS
        })
      }
    });
    // The pattern emits direct-origin convenience outputs. Remove them so the
    // only client-facing API output is the CloudFront HTTPS distribution.
    service.node.tryRemoveChild("LoadBalancerDNS");
    service.node.tryRemoveChild("ServiceURL");

    const migration = service.taskDefinition.addContainer("migration", {
      image: apiImage,
      essential: false,
      command: ["node", "dist/database/migrate.js"],
      environment: migrationEnvironment,
      secrets: secretEnvironment,
      logging: ecs.LogDrivers.awsLogs({
        streamPrefix: "migration",
        logRetention: c.logRetentionDays >= 90
          ? logs.RetentionDays.THREE_MONTHS
          : logs.RetentionDays.TWO_WEEKS
      })
    });
    service.taskDefinition.defaultContainer!.addContainerDependencies({
      container: migration,
      condition: ecs.ContainerDependencyCondition.SUCCESS
    });
    service.targetGroup.configureHealthCheck({
      path: "/api/v1/ready",
      healthyHttpCodes: "200",
      interval: Duration.seconds(30)
    });
    database.connections.allowDefaultPortFrom(service.service);
    databaseSecret.grantRead(service.taskDefinition.executionRole!);
    socialAuthPepper.grantRead(service.taskDefinition.executionRole!);
    openaiSecret?.grantRead(service.taskDefinition.executionRole!);
    appleWalletSecret?.grantRead(service.taskDefinition.executionRole!);
    amapSecret?.grantRead(service.taskDefinition.executionRole!);
    media.grantReadWrite(service.taskDefinition.taskRole);
    service.taskDefinition.taskRole.addToPrincipalPolicy(new iam.PolicyStatement({
      actions: [
        "cognito-idp:ListUsers",
        "cognito-idp:AdminGetUser",
        "cognito-idp:AdminCreateUser",
        "cognito-idp:AdminSetUserPassword",
        "cognito-idp:AdminInitiateAuth",
        "cognito-idp:AdminUpdateUserAttributes"
      ],
      resources: [userPool.userPoolArn]
    }));
    if (invitationFromEmail) {
      service.taskDefinition.taskRole.addToPrincipalPolicy(new iam.PolicyStatement({
        effect: iam.Effect.ALLOW,
        actions: ["ses:SendEmail"],
        resources: ["*"],
        conditions: {
          StringEquals: {
            "ses:FromAddress": invitationFromEmail
          }
        }
      }));
    }

    const cloudFrontOrigins = new cr.AwsCustomResource(this, "CloudFrontOriginPrefixList", {
      onUpdate: {
        service: "EC2",
        action: "describeManagedPrefixLists",
        parameters: {
          Filters: [{
            Name: "prefix-list-name",
            Values: ["com.amazonaws.global.cloudfront.origin-facing"]
          }]
        },
        physicalResourceId: cr.PhysicalResourceId.of("cloudfront-origin-facing")
      },
      policy: cr.AwsCustomResourcePolicy.fromSdkCalls({
        resources: cr.AwsCustomResourcePolicy.ANY_RESOURCE
      }),
      installLatestAwsSdk: false
    });
    service.loadBalancer.connections.allowFrom(
      ec2.Peer.prefixList(cloudFrontOrigins.getResponseField("PrefixLists.0.PrefixListId")),
      ec2.Port.tcp(80),
      "CloudFront origin-facing network only"
    );
    const apiDistribution = new cloudfront.Distribution(this, "ApiDistribution", {
      defaultBehavior: {
        origin: new origins.LoadBalancerV2Origin(service.loadBalancer, {
          protocolPolicy: cloudfront.OriginProtocolPolicy.HTTP_ONLY
        }),
        allowedMethods: cloudfront.AllowedMethods.ALLOW_ALL,
        cachedMethods: cloudfront.CachedMethods.CACHE_GET_HEAD_OPTIONS,
        cachePolicy: cloudfront.CachePolicy.CACHING_DISABLED,
        originRequestPolicy: cloudfront.OriginRequestPolicy.ALL_VIEWER_EXCEPT_HOST_HEADER,
        viewerProtocolPolicy: cloudfront.ViewerProtocolPolicy.REDIRECT_TO_HTTPS,
        compress: true
      },
      priceClass: cloudfront.PriceClass.PRICE_CLASS_200,
      httpVersion: cloudfront.HttpVersion.HTTP2_AND_3
    });
    const apiUrl = `https://${apiDistribution.distributionDomainName}`;

    let apnsPlatformArn = "DISABLED";
    let apnsSandboxPlatformArn = "DISABLED";
    if (c.workerEnabled && apnsSecretArn) {
      const apnsSecret = secrets.Secret.fromSecretCompleteArn(
        this, "ApnsCredentialsSecret", apnsSecretArn
      );
      const apnsHandler = new lambda.Function(this, "ApnsPlatformApplicationHandler", {
        runtime: lambda.Runtime.NODEJS_22_X,
        handler: "index.handler",
        timeout: Duration.minutes(2),
        code: lambda.Code.fromInline(`
const {SecretsManagerClient,GetSecretValueCommand}=require("@aws-sdk/client-secrets-manager");
const {SNSClient,CreatePlatformApplicationCommand,SetPlatformApplicationAttributesCommand,DeletePlatformApplicationCommand}=require("@aws-sdk/client-sns");
const sm=new SecretsManagerClient({});const sns=new SNSClient({});
exports.handler=async(event)=>{
  if(event.RequestType==="Delete"){
    if(event.PhysicalResourceId&&event.PhysicalResourceId.startsWith("arn:"))
      await sns.send(new DeletePlatformApplicationCommand({PlatformApplicationArn:event.PhysicalResourceId}));
    return {PhysicalResourceId:event.PhysicalResourceId};
  }
  const value=await sm.send(new GetSecretValueCommand({SecretId:event.ResourceProperties.SecretArn}));
  const secret=JSON.parse(value.SecretString||"{}");
  const required=["privateKey","keyId","teamId","bundleId"];
  for(const key of required)if(!secret[key])throw new Error("APNs secret requires "+required.join(", "));
  if(secret.bundleId!=="com.expand.com")throw new Error("APNs bundleId must be com.expand.com");
  const Attributes={
    PlatformPrincipal:secret.keyId,
    PlatformCredential:secret.privateKey,
    ApplePlatformTeamID:secret.teamId,
    ApplePlatformBundleID:secret.bundleId
  };
  if(event.RequestType==="Create"){
    const result=await sns.send(new CreatePlatformApplicationCommand({Name:event.ResourceProperties.Name,Platform:event.ResourceProperties.Platform,Attributes}));
    return {PhysicalResourceId:result.PlatformApplicationArn,Data:{Arn:result.PlatformApplicationArn}};
  }
  await sns.send(new SetPlatformApplicationAttributesCommand({PlatformApplicationArn:event.PhysicalResourceId,Attributes}));
  return {PhysicalResourceId:event.PhysicalResourceId,Data:{Arn:event.PhysicalResourceId}};
};`)
      });
      apnsSecret.grantRead(apnsHandler);
      apnsHandler.addToRolePolicy(new iam.PolicyStatement({
        actions: [
          "sns:CreatePlatformApplication",
          "sns:SetPlatformApplicationAttributes",
          "sns:DeletePlatformApplication"
        ],
        resources: ["*"]
      }));
      const apnsProvider = new cr.Provider(this, "ApnsPlatformApplicationProvider", {
        onEventHandler: apnsHandler
      });
      const apns = new CustomResource(this, "ApnsPlatformApplication", {
        serviceToken: apnsProvider.serviceToken,
        properties: {
          SecretArn: apnsSecret.secretArn,
          Name: `ateno-${this.stackName.toLowerCase()}-ios`,
          Platform: "APNS"
        }
      });
      const apnsSandbox = new CustomResource(this, "ApnsSandboxPlatformApplication", {
        serviceToken: apnsProvider.serviceToken,
        properties: {
          SecretArn: apnsSecret.secretArn,
          Name: `ateno-${this.stackName.toLowerCase()}-ios-sandbox`,
          Platform: "APNS_SANDBOX"
        }
      });
      apnsPlatformArn = apns.getAttString("Arn");
      apnsSandboxPlatformArn = apnsSandbox.getAttString("Arn");
    }

    if (c.workerEnabled) {
      const workerImage = ecs.ContainerImage.fromAsset(backendRoot, {
        file: "apps/worker/Dockerfile",
        platform: ecrAssets.Platform.LINUX_ARM64,
        ignoreMode: IgnoreMode.GLOB,
        exclude: dockerAssetExclude,
      });
      const vapidSecret = vapidSecretArn
        ? secrets.Secret.fromSecretCompleteArn(this, "VapidProviderSecret", vapidSecretArn)
        : undefined;
      const workerTask = new ecs.FargateTaskDefinition(this, "WorkerTask", {
        cpu: 256, memoryLimitMiB: 512,
        runtimePlatform: { cpuArchitecture: ecs.CpuArchitecture.ARM64, operatingSystemFamily: ecs.OperatingSystemFamily.LINUX }
      });
      workerTask.addContainer("notification-worker", {
        image: workerImage,
        environment: {
          NODE_ENV:"production",DB_HOST:database.dbInstanceEndpointAddress,
          DB_PORT:database.dbInstanceEndpointPort,DB_NAME:"ateno_china",
          DB_SSL:"true",DB_SSL_CA_PATH:"/app/certs/rds-global-bundle.pem"
        },
        secrets: {
          DB_USER:ecs.Secret.fromSecretsManager(databaseSecret,"username"),
          DB_PASSWORD:ecs.Secret.fromSecretsManager(databaseSecret,"password"),
          ...(vapidSecret ? {
            VAPID_SUBJECT:ecs.Secret.fromSecretsManager(vapidSecret,"subject"),
            VAPID_PUBLIC_KEY:ecs.Secret.fromSecretsManager(vapidSecret,"publicKey"),
            VAPID_PRIVATE_KEY:ecs.Secret.fromSecretsManager(vapidSecret,"privateKey")
          } : {})
        },
        logging:ecs.LogDrivers.awsLogs({streamPrefix:"notification-worker",logRetention:logs.RetentionDays.TWO_WEEKS})
      });
      const workerService = new ecs.FargateService(this,"WorkerService",{
        cluster,taskDefinition:workerTask,desiredCount:1,
        circuitBreaker:{rollback:true},minHealthyPercent:0,maxHealthyPercent:200
      });
      database.connections.allowDefaultPortFrom(workerService);
      workerTask.addToTaskRolePolicy(new iam.PolicyStatement({
        actions:["sns:Publish"],
        resources:["*"]
      }));
      databaseSecret.grantRead(workerTask.executionRole!);
      vapidSecret?.grantRead(workerTask.executionRole!);
    }

    new s3deploy.BucketDeployment(this, "BusinessPortalDeployment", {
      destinationBucket: portalBucket,
      distribution: portalDistribution,
      distributionPaths: ["/*"],
      sources: [
        s3deploy.Source.asset(path.join(repositoryRoot, "apps/business-web/out"), {
          // Next.js `output: "export"` also writes RSC flight payloads as *.txt.
          // Those are not user-facing pages — exclude so browsers never open them.
          exclude: ["**/*.txt"]
        }),
        s3deploy.Source.data("runtime-config.json", this.toJsonString({
          environment: "production",
          authMode: "cognito",
          apiBaseUrl: apiUrl,
          cognitoUserPoolId: userPool.userPoolId,
          cognitoHostedUiDomain,
          cognitoIssuer,
          cognitoWebClientId: webClient.userPoolClientId,
          socialProviders,
          googleClientId: googleWebClientId
            || [...googleOauthClientIds].find((id) => id.includes(".apps.googleusercontent.com"))
            || "",
          appleClientId: appleServicesClientId
            || [...appleOauthClientIds].find((id) => id.endsWith(".web"))
            || [...appleOauthClientIds][0]
            || "",
          ...(vapidPublicKey ? { vapidPublicKey } : {})
        }))
      ]
    });
    new s3deploy.BucketDeployment(this, "PlatformAdminPortalDeployment", {
      destinationBucket: adminPortalBucket,
      distribution: adminPortalDistribution,
      distributionPaths: ["/*"],
      sources: [
        s3deploy.Source.asset(path.join(repositoryRoot, "apps/platform-admin-web/out"), {
          exclude: ["**/*.txt"]
        }),
        s3deploy.Source.data("runtime-config.json", this.toJsonString({
          apiBaseUrl: apiUrl,
          cognitoUserPoolId: userPool.userPoolId,
          cognitoHostedUiDomain,
          cognitoIssuer,
          cognitoAdminClientId: adminClient.userPoolClientId
        }))
      ]
    });

    new CfnOutput(this, "CloudFrontApiUrl", {
      value: apiUrl,
      description: "Public HTTPS API base URL; clients must use this output"
    });
    new CfnOutput(this, "AlbOriginUrl", {
      value: `http://${service.loadBalancer.loadBalancerDnsName}`,
      description: "CloudFront origin diagnostics only; blocked except from CloudFront and never a client URL"
    });
    new CfnOutput(this, "ApiReadinessUrl", { value: `${apiUrl}/api/v1/ready` });
    new CfnOutput(this, "BusinessPortalUrl", { value: portalUrl });
    new CfnOutput(this, "PlatformAdminPortalUrl", { value: adminPortalUrl });
    new CfnOutput(this, "WorkerStatus", {
      value: c.workerEnabled ? "ENABLED_DATABASE_OUTBOX" : "DISABLED",
      description: "Notification delivery worker status"
    });
    new CfnOutput(this, "ImageArchitecture", { value: "linux/arm64" });
    new CfnOutput(this, "CognitoUserPoolId", { value: userPool.userPoolId });
    new CfnOutput(this, "CognitoMobileClientId", { value: mobileClient.userPoolClientId });
    new CfnOutput(this, "CognitoBusinessWebClientId", { value: webClient.userPoolClientId });
    new CfnOutput(this, "CognitoPlatformAdminWebClientId", { value: adminClient.userPoolClientId });
    new CfnOutput(this, "CognitoDomain", {
      value: cognitoHostedUiDomain,
      description: "Full Cognito hosted UI domain"
    });
    new CfnOutput(this, "CognitoIssuer", {
      value: cognitoIssuer,
      description: "Cognito user-pool OIDC issuer"
    });
    new CfnOutput(this, "CognitoHostedUiUrl", {
      value: `${cognitoHostedUiDomain}/login?client_id=${webClient.userPoolClientId}&response_type=code&scope=openid+email+profile&redirect_uri=${portalUrl}/auth/callback`
    });
    new CfnOutput(this, "SnsApnsPlatformApplicationArn", { value: apnsPlatformArn });
    new CfnOutput(this, "SnsApnsSandboxPlatformApplicationArn", { value: apnsSandboxPlatformArn });
  }
}
