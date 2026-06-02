import { Configuration, LogLevel, PublicClientApplication } from '@azure/msal-browser'

const tenantName = import.meta.env.VITE_B2C_TENANT_NAME
const clientId = import.meta.env.VITE_B2C_CLIENT_ID
const userFlow = 'B2C_1_signupsignin'

export const msalConfig: Configuration = {
  auth: {
    clientId,
    authority: `https://${tenantName}.b2clogin.com/${tenantName}.onmicrosoft.com/${userFlow}`,
    knownAuthorities: [`${tenantName}.b2clogin.com`],
    redirectUri: window.location.origin,
    postLogoutRedirectUri: window.location.origin,
  },
  cache: {
    cacheLocation: 'sessionStorage',
    storeAuthStateInCookie: false,
  },
  system: {
    loggerOptions: {
      logLevel: LogLevel.Warning,
    },
  },
}

export const loginRequest = {
  scopes: ['openid', 'profile', 'offline_access'],
}

export const msalInstance = new PublicClientApplication(msalConfig)
