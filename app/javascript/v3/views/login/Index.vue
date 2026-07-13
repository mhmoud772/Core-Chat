<script>
// utils and composables
import { login } from '../../api/auth';
import { mapGetters } from 'vuex';
import { required, email } from '@vuelidate/validators';
import { useVuelidate } from '@vuelidate/core';
import { SESSION_STORAGE_KEYS } from 'dashboard/constants/sessionStorage';
import SessionStorage from 'shared/helpers/sessionStorage';
import { useBranding } from 'shared/composables/useBranding';

// components
import Spinner from 'shared/components/Spinner.vue';
import MfaVerification from 'dashboard/components/auth/MfaVerification.vue';

const ERROR_MESSAGES = {
  'no-account-found': 'LOGIN.OAUTH.NO_ACCOUNT_FOUND',
  'business-account-only': 'LOGIN.OAUTH.BUSINESS_ACCOUNTS_ONLY',
  'saml-authentication-failed': 'LOGIN.SAML.API.ERROR_MESSAGE',
  'saml-not-enabled': 'LOGIN.SAML.API.ERROR_MESSAGE',
};

const IMPERSONATION_URL_SEARCH_KEY = 'impersonation';
const USER_NOT_CONFIRMED_ERROR_CODE = 'user_not_confirmed';
const RTL_LOCALES = ['ar', 'fa', 'he', 'ur'];

export default {
  components: {
    Spinner,
    MfaVerification,
  },
  props: {
    ssoAuthToken: { type: String, default: '' },
    ssoAccountId: { type: String, default: '' },
    ssoConversationId: { type: String, default: '' },
    email: { type: String, default: '' },
    authError: { type: String, default: '' },
  },
  setup() {
    const { replaceInstallationName } = useBranding();
    return {
      replaceInstallationName,
      v$: useVuelidate(),
    };
  },
  data() {
    return {
      credentials: {
        email: '',
        password: '',
      },
      loginApi: {
        message: '',
        showLoading: false,
        hasErrored: false,
      },
      error: '',
      mfaRequired: false,
      mfaToken: null,
      showPassword: false,
      currentLocale: window.chatwootConfig.selectedLocale || 'en',
    };
  },
  validations() {
    return {
      credentials: {
        password: {
          required,
        },
        email: {
          required,
          email,
        },
      },
    };
  },
  computed: {
    ...mapGetters({ globalConfig: 'globalConfig/get' }),
    isRTL() {
      return RTL_LOCALES.includes(this.currentLocale);
    },
    appDir() {
      return this.isRTL ? 'rtl' : 'ltr';
    },
    allowedLoginMethods() {
      return window.chatwootConfig.allowedLoginMethods || ['email'];
    },
    showGoogleOAuth() {
      return (
        this.allowedLoginMethods.includes('google_oauth') &&
        Boolean(window.chatwootConfig.googleOAuthClientId)
      );
    },
    showSignupLink() {
      return window.chatwootConfig.signupEnabled === 'true';
    },
    showSamlLogin() {
      return this.allowedLoginMethods.includes('saml');
    },
  },
  created() {
    if (this.ssoAuthToken) {
      this.submitLogin();
    }
    if (this.authError) {
      const messageKey = ERROR_MESSAGES[this.authError] ?? 'LOGIN.API.UNAUTH';
      const translatedMessage = this.getTranslatedMessage(messageKey);
      this.loginApi.hasErrored = true;
      this.loginApi.message = translatedMessage;
      this.requestIdleCallbackPolyfill(() => {
        const { query } = this.$route;
        this.$router.replace({ query: { ...query, error: undefined } });
      });
    }
  },
  methods: {
    getTranslatedMessage(key) {
      switch (key) {
        case 'LOGIN.OAUTH.NO_ACCOUNT_FOUND':
          return this.$t('LOGIN.OAUTH.NO_ACCOUNT_FOUND');
        case 'LOGIN.OAUTH.BUSINESS_ACCOUNTS_ONLY':
          return this.$t('LOGIN.OAUTH.BUSINESS_ACCOUNTS_ONLY');
        case 'LOGIN.API.UNAUTH':
        default:
          return this.$t('LOGIN.API.UNAUTH');
      }
    },
    requestIdleCallbackPolyfill(callback) {
      if (window.requestIdleCallback) {
        window.requestIdleCallback(callback);
      } else {
        setTimeout(callback, 0);
      }
    },
    showAlertMessage(message) {
      this.loginApi.showLoading = false;
      this.loginApi.message = message;
      this.loginApi.hasErrored = true;
    },
    handleImpersonation() {
      const urlParams = new URLSearchParams(window.location.search);
      const impersonation = urlParams.get(IMPERSONATION_URL_SEARCH_KEY);
      if (impersonation) {
        SessionStorage.set(SESSION_STORAGE_KEYS.IMPERSONATION_USER, true);
      }
    },
    switchLocale(locale) {
      this.currentLocale = locale;
      document.documentElement.lang = locale;
      document.documentElement.dir = RTL_LOCALES.includes(locale)
        ? 'rtl'
        : 'ltr';
      if (window.chatwootConfig) {
        window.chatwootConfig.selectedLocale = locale;
      }
    },
    submitLogin() {
      this.loginApi.hasErrored = false;
      this.loginApi.message = '';
      this.loginApi.showLoading = true;

      const credentials = {
        email: this.email
          ? decodeURIComponent(this.email)
          : this.credentials.email,
        password: this.credentials.password,
        sso_auth_token: this.ssoAuthToken,
        ssoAccountId: this.ssoAccountId,
        ssoConversationId: this.ssoConversationId,
      };

      login(credentials)
        .then(result => {
          if (result?.mfaRequired) {
            this.loginApi.showLoading = false;
            this.mfaRequired = true;
            this.mfaToken = result.mfaToken;
            return;
          }

          this.handleImpersonation();
          this.showAlertMessage(this.$t('LOGIN.API.SUCCESS_MESSAGE'));
        })
        .catch(response => {
          if (response?.errorCode === USER_NOT_CONFIRMED_ERROR_CODE) {
            this.loginApi.showLoading = false;
            this.$router.push({
              name: 'auth_verify_email',
              state: { email: credentials.email },
            });
            return;
          }

          if (this.email) {
            window.location = '/app/login';
          }
          this.loginApi.hasErrored = true;
          this.loginApi.message =
            response?.message || this.$t('LOGIN.API.UNAUTH');
          this.loginApi.showLoading = false;
        });
    },
    submitFormLogin() {
      if (this.v$.credentials.email.$invalid && !this.email) {
        this.loginApi.hasErrored = true;
        this.loginApi.message = this.$t('LOGIN.EMAIL.ERROR');
        return;
      }

      this.submitLogin();
    },
    handleMfaVerified() {
      this.handleImpersonation();
      window.location = '/app';
    },
    handleMfaCancel() {
      this.mfaRequired = false;
      this.mfaToken = null;
      this.credentials.password = '';
    },
    togglePassword() {
      this.showPassword = !this.showPassword;
    },
  },
};
</script>

<template>
  <main
    :dir="appDir"
    class="login-bg relative flex items-center justify-center min-h-screen overflow-hidden px-4 py-12"
  >
    <!-- Animated gradient orbs -->
    <div class="login-orb login-orb-1" />
    <div class="login-orb login-orb-2" />
    <div class="login-orb login-orb-3" />

    <!-- Noise texture overlay -->
    <div class="login-noise" />

    <!-- Two-column layout wrapper -->
    <div
      class="relative z-10 w-full max-w-5xl mx-auto flex flex-col lg:flex-row items-center gap-12"
    >
      <!-- Left: Branding panel (hidden on small screens) -->
      <div class="hidden lg:flex flex-col flex-1 items-start pe-8">
        <img
          :src="globalConfig.logo"
          :alt="globalConfig.installationName"
          class="h-10 w-auto mb-10"
        />
        <h2 class="text-3xl font-bold text-slate-900 leading-tight mb-4">
          {{ $t('LOGIN.BRANDING.TAGLINE') }}
        </h2>
        <p class="text-base text-slate-500 leading-relaxed mb-8 max-w-md">
          {{ $t('LOGIN.BRANDING.SUBTAGLINE') }}
        </p>

        <!-- Feature list -->
        <div class="space-y-4">
          <div class="flex items-center gap-3">
            <div
              class="flex-shrink-0 w-8 h-8 rounded-lg bg-[#000080]/10 flex items-center justify-center"
            >
              <svg
                class="w-4 h-4 text-[#000080]"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
                stroke-width="2"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M20 7l-8-4-8 4m16 0l-8 4m8-4v10l-8 4m0-10L4 7m8 4v10M4 7v10l8 4"
                />
              </svg>
            </div>
            <span class="text-sm text-slate-600">
              {{ $t('LOGIN.BRANDING.FEATURE_1') }}
            </span>
          </div>
          <div class="flex items-center gap-3">
            <div
              class="flex-shrink-0 w-8 h-8 rounded-lg bg-[#000080]/10 flex items-center justify-center"
            >
              <svg
                class="w-4 h-4 text-[#000080]"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
                stroke-width="2"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
                />
              </svg>
            </div>
            <span class="text-sm text-slate-600">
              {{ $t('LOGIN.BRANDING.FEATURE_2') }}
            </span>
          </div>
          <div class="flex items-center gap-3">
            <div
              class="flex-shrink-0 w-8 h-8 rounded-lg bg-[#000080]/10 flex items-center justify-center"
            >
              <svg
                class="w-4 h-4 text-[#000080]"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
                stroke-width="2"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                />
              </svg>
            </div>
            <span class="text-sm text-slate-600">
              {{ $t('LOGIN.BRANDING.FEATURE_3') }}
            </span>
          </div>
        </div>
      </div>

      <!-- Right: Login card -->
      <div
        class="login-card w-full max-w-md rounded-2xl p-8 sm:p-10"
        :class="{ 'login-card-shake': loginApi.hasErrored }"
      >
        <!-- Language switcher -->
        <div class="flex justify-end mb-4">
          <button
            class="text-xs text-slate-400 hover:text-slate-600 transition-colors px-2 py-1 rounded-md hover:bg-slate-100"
            @click="switchLocale(currentLocale === 'ar' ? 'en' : 'ar')"
          >
            {{ currentLocale === 'ar' ? 'English' : 'عربي' }}
          </button>
        </div>

        <!-- Logo (visible on small screens only) -->
        <div class="flex items-center justify-center mb-8 gap-2.5 lg:hidden">
          <img
            :src="globalConfig.logo"
            :alt="globalConfig.installationName"
            class="h-9 w-auto"
          />
        </div>

        <!-- Title -->
        <div class="text-center mb-8">
          <h1 class="text-2xl font-bold text-slate-900 mb-2 leading-tight">
            {{ replaceInstallationName($t('LOGIN.TITLE')) }}
          </h1>
          <p class="text-sm text-slate-500 leading-relaxed">
            {{ $t('LOGIN.SUBTITLE') }}
          </p>
        </div>

        <!-- Inline error alert -->
        <transition name="fade">
          <div
            v-if="loginApi.hasErrored && loginApi.message"
            class="flex items-center gap-3 bg-red-50 border border-red-200 rounded-xl px-4 py-3 mb-6"
          >
            <svg
              class="w-5 h-5 text-red-500 flex-shrink-0"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
              stroke-width="2"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M12 9v3.75m9-.75a9 9 0 11-18 0 9 9 0 0118 0zm-9 3.75h.008v.008H12v-.008z"
              />
            </svg>
            <p class="text-sm text-red-600 leading-snug">
              {{ loginApi.message }}
            </p>
          </div>
        </transition>

        <!-- MFA Verification Section -->
        <div v-if="mfaRequired" class="mt-6">
          <MfaVerification
            :mfa-token="mfaToken"
            @verified="handleMfaVerified"
            @cancel="handleMfaCancel"
          />
        </div>

        <!-- Regular Login Section -->
        <div v-else>
          <div v-if="!email">
            <form class="space-y-5" @submit.prevent="submitFormLogin">
              <!-- Email -->
              <div>
                <label
                  for="login-email"
                  class="block text-[13.5px] font-medium text-slate-700 mb-2"
                >
                  {{ $t('LOGIN.EMAIL.LABEL') }}
                </label>
                <input
                  id="login-email"
                  v-model="credentials.email"
                  type="email"
                  name="email_address"
                  autocomplete="email"
                  data-testid="email_input"
                  :tabindex="1"
                  required
                  :placeholder="$t('LOGIN.EMAIL.PLACEHOLDER')"
                  class="login-input w-full rounded-xl px-4 py-3 text-[14.5px]"
                  :class="[
                    v$.credentials.email.$error ? 'login-input-error' : '',
                  ]"
                  @input="v$.credentials.email.$touch"
                />
                <p
                  v-if="v$.credentials.email.$error"
                  class="mt-1.5 text-xs text-red-500"
                >
                  {{ $t('LOGIN.EMAIL.ERROR') }}
                </p>
              </div>

              <!-- Password -->
              <div>
                <div class="flex items-center justify-between mb-2">
                  <label
                    for="login-password"
                    class="text-[13.5px] font-medium text-slate-700"
                  >
                    {{ $t('LOGIN.PASSWORD.LABEL') }}
                  </label>
                  <router-link
                    v-if="!globalConfig.disableUserProfileUpdate"
                    to="auth/reset/password"
                    class="text-[13px] text-blue-600 hover:text-blue-700 transition-colors"
                    tabindex="4"
                  >
                    {{ $t('LOGIN.FORGOT_PASSWORD') }}
                  </router-link>
                </div>
                <div class="relative">
                  <input
                    id="login-password"
                    v-model="credentials.password"
                    :type="showPassword ? 'text' : 'password'"
                    name="password"
                    autocomplete="current-password"
                    data-testid="password_input"
                    required
                    :tabindex="2"
                    :placeholder="$t('LOGIN.PASSWORD.PLACEHOLDER')"
                    class="login-input w-full rounded-xl px-4 py-3 pe-11 text-[14.5px]"
                    :class="[
                      v$.credentials.password.$error ? 'login-input-error' : '',
                    ]"
                    @input="v$.credentials.password.$touch"
                  />
                  <button
                    type="button"
                    class="login-toggle-pw absolute top-1/2 -translate-y-1/2 end-3 p-1 rounded-md"
                    @click="togglePassword"
                  >
                    <svg
                      v-if="!showPassword"
                      class="w-[18px] h-[18px]"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                      stroke-width="1.8"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178Z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z"
                      />
                    </svg>
                    <svg
                      v-else
                      class="w-[18px] h-[18px]"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                      stroke-width="1.8"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88"
                      />
                    </svg>
                  </button>
                </div>
                <p
                  v-if="v$.credentials.password.$error"
                  class="mt-1.5 text-xs text-red-500"
                >
                  {{ $t('LOGIN.PASSWORD.ERROR') }}
                </p>
              </div>

              <!-- Submit -->
              <button
                type="submit"
                data-testid="submit_button"
                :tabindex="3"
                :disabled="loginApi.showLoading"
                class="login-btn w-full rounded-xl py-3.5 text-[15px] font-semibold text-white flex items-center justify-center gap-2"
              >
                <div v-if="loginApi.showLoading" class="login-spinner" />
                <span>{{ $t('LOGIN.SUBMIT') }}</span>
              </button>
            </form>

            <!-- Signup link -->
            <p
              v-if="showSignupLink"
              class="text-center mt-7 text-[13.5px] text-slate-500"
            >
              {{ $t('LOGIN.NO_ACCOUNT') }}
              <router-link
                to="auth/signup"
                class="text-blue-600 hover:text-blue-700 font-medium transition-colors ms-1"
              >
                {{ $t('LOGIN.CREATE_NEW_ACCOUNT') }}
              </router-link>
            </p>
          </div>
          <div v-else class="flex items-center justify-center py-12">
            <Spinner color-scheme="primary" size="" />
          </div>
        </div>

        <!-- Footer -->
        <p class="text-center mt-8 text-xs text-slate-400">
          {{
            $t('LOGIN.BRANDING.COPYRIGHT', { year: new Date().getFullYear() })
          }}
        </p>
      </div>
    </div>
  </main>
</template>

<style scoped>
/* ── Background ── */
.login-bg {
  background: linear-gradient(160deg, #f0f4f8 0%, #e8edf5 40%, #f8fafc 100%);
}

/* ── Animated gradient orbs ── */
.login-orb {
  position: fixed;
  border-radius: 50%;
  filter: blur(80px);
  pointer-events: none;
  will-change: transform;
}

.login-orb-1 {
  width: 600px;
  height: 600px;
  background: radial-gradient(
    circle,
    rgba(30, 64, 175, 0.08) 0%,
    transparent 70%
  );
  top: -10%;
  left: -5%;
  animation: loginOrbFloat1 24s ease-in-out infinite;
}

.login-orb-2 {
  width: 500px;
  height: 500px;
  background: radial-gradient(
    circle,
    rgba(99, 102, 241, 0.06) 0%,
    transparent 70%
  );
  bottom: -15%;
  right: -8%;
  animation: loginOrbFloat2 28s ease-in-out infinite;
}

.login-orb-3 {
  width: 350px;
  height: 350px;
  background: radial-gradient(
    circle,
    rgba(59, 130, 246, 0.05) 0%,
    transparent 70%
  );
  top: 50%;
  left: 60%;
  animation: loginOrbFloat3 20s ease-in-out infinite;
}

@keyframes loginOrbFloat1 {
  0%,
  100% {
    transform: translate(0, 0) scale(1);
  }
  33% {
    transform: translate(60px, 40px) scale(1.05);
  }
  66% {
    transform: translate(-30px, 70px) scale(0.95);
  }
}

@keyframes loginOrbFloat2 {
  0%,
  100% {
    transform: translate(0, 0) scale(1);
  }
  33% {
    transform: translate(-50px, -30px) scale(1.08);
  }
  66% {
    transform: translate(40px, -50px) scale(0.92);
  }
}

@keyframes loginOrbFloat3 {
  0%,
  100% {
    transform: translate(0, 0) scale(1);
  }
  50% {
    transform: translate(-40px, 30px) scale(1.1);
  }
}

/* ── Noise overlay ── */
.login-noise::after {
  content: '';
  position: fixed;
  inset: 0;
  opacity: 0.015;
  background-image: url("data:image/svg+xml,%3Csvg viewBox='0 0 256 256' xmlns='http://www.w3.org/2000/svg'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.85' numOctaves='4' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23n)'/%3E%3C/svg%3E");
  background-size: 128px 128px;
  pointer-events: none;
  z-index: 1;
}

/* ── Glass card ── */
.login-card {
  background: rgba(255, 255, 255, 0.85);
  backdrop-filter: blur(24px) saturate(1.4);
  -webkit-backdrop-filter: blur(24px) saturate(1.4);
  border: 1px solid rgba(0, 0, 0, 0.06);
  box-shadow:
    0 0 0 1px rgba(255, 255, 255, 0.5) inset,
    0 25px 60px -12px rgba(0, 0, 0, 0.12),
    0 0 80px -20px rgba(30, 64, 175, 0.06);
  animation: loginCardReveal 0.7s cubic-bezier(0.16, 1, 0.3, 1) forwards;
  opacity: 0;
}

@keyframes loginCardReveal {
  0% {
    opacity: 0;
    transform: translateY(16px) scale(0.98);
  }
  100% {
    opacity: 1;
    transform: translateY(0) scale(1);
  }
}

.login-card-shake {
  animation: loginShake 0.5s ease-in-out;
}

@keyframes loginShake {
  0%,
  100% {
    transform: translateX(0);
  }
  10%,
  30%,
  50%,
  70%,
  90% {
    transform: translateX(-4px);
  }
  20%,
  40%,
  60%,
  80% {
    transform: translateX(4px);
  }
}

/* ── Error fade transition ── */
.fade-enter-active,
.fade-leave-active {
  transition:
    opacity 0.3s ease,
    transform 0.3s ease;
}
.fade-enter-from,
.fade-leave-to {
  opacity: 0;
  transform: translateY(-4px);
}

/* ── Input fields ── */
.login-input {
  background: #ffffff;
  border: 1px solid #d1d5db;
  color: #111827;
  transition:
    border-color 0.2s ease,
    box-shadow 0.2s ease,
    background 0.2s ease;
}

.login-input::placeholder {
  color: #9ca3af;
}

.login-input:focus {
  outline: none;
  border-color: #000080;
  box-shadow:
    0 0 0 3px rgba(30, 64, 175, 0.12),
    0 0 16px -4px rgba(30, 64, 175, 0.1);
  background: #ffffff;
}

.login-input:-webkit-autofill,
.login-input:-webkit-autofill:hover,
.login-input:-webkit-autofill:focus {
  -webkit-text-fill-color: #111827;
  -webkit-box-shadow: 0 0 0 1000px #ffffff inset;
  transition: background-color 5000s ease-in-out 0s;
}

.login-input-error {
  border-color: #ef4444;
}

.login-input-error:focus {
  border-color: #ef4444;
  box-shadow: 0 0 0 3px rgba(239, 68, 68, 0.12);
}

/* ── Submit button ── */
.login-btn {
  background: linear-gradient(135deg, #000080 0%, #2563eb 100%);
  box-shadow:
    0 4px 16px -2px rgba(30, 64, 175, 0.35),
    0 0 0 1px rgba(255, 255, 255, 0.1) inset;
  transition: all 0.2s ease;
}

.login-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow:
    0 8px 28px -4px rgba(30, 64, 175, 0.45),
    0 0 0 1px rgba(255, 255, 255, 0.15) inset;
}

.login-btn:active:not(:disabled) {
  transform: translateY(0);
  box-shadow: 0 2px 8px -2px rgba(30, 64, 175, 0.35);
}

.login-btn:disabled {
  opacity: 0.7;
  cursor: not-allowed;
}

/* ── Password toggle ── */
.login-toggle-pw {
  color: #9ca3af;
  transition: color 0.15s ease;
}

.login-toggle-pw:hover {
  color: #6b7280;
}

/* ── Spinner ── */
.login-spinner {
  width: 18px;
  height: 18px;
  border: 2px solid rgba(255, 255, 255, 0.3);
  border-top-color: #fff;
  border-radius: 50%;
  animation: loginSpin 0.6s linear infinite;
}

@keyframes loginSpin {
  to {
    transform: rotate(360deg);
  }
}
</style>
