// https://nuxt.com/docs/api/configuration/nuxt-config
const supabaseUrl = process.env.NUXT_PUBLIC_SUPABASE_URL || process.env.SUPABASE_URL || ''

export default defineNuxtConfig({
  compatibilityDate: '2026-12-01',
  devtools: { enabled: false },
  modules: ['@nuxt/ui', '@nuxtjs/supabase', 'nuxt-security'],
  css: ['~/assets/css/main.css'],

  app: {
    // Carpeta de archivos distinta en cada despliegue. Vite no siempre cambia el
    // nombre de un archivo cuando cambia su contenido (la lista de dependencias se
    // añade después del hash) y el navegador lo guarda como inmutable: con SRI eso
    // rompía la página tras un despliegue. Con una carpeta por versión no se mezclan.
    buildAssetsDir: `/_nuxt/${(process.env.VERCEL_GIT_COMMIT_SHA || 'local').slice(0, 8)}/`,
    head: {
      htmlAttrs: { lang: 'es-PE' },
      title: 'PUN Docente (beta)',
      meta: [
        { name: 'viewport', content: 'width=device-width, initial-scale=1' },
        { name: 'description', content: 'Prepárate para la Prueba Nacional de nombramiento docente con casos de aula.' },
      ],
    },
  },

  supabase: {
    types: false,
    redirect: true,
    redirectOptions: {
      login: '/login',
      callback: '/confirm',
      // Solo las rutas privadas exigen sesión
      include: ['/app(/*)?', '/sesion(/*)?', '/admin(/*)?', '/cuenta', '/bienvenida', '/onboarding'],
      saveRedirectToCookie: true,
    },
    cookieOptions: { maxAge: 60 * 60 * 8, sameSite: 'lax', secure: true },
  },

  // Secretos: SOLO en el servidor (nunca en runtimeConfig.public)
  runtimeConfig: {
    // Beta: Gemini (nivel gratuito). Para Claude: NUXT_AI_PROVIDER=anthropic,
    // NUXT_AI_MODEL=claude-opus-5-5, precios 4 / 20 USD por millón de tokens.
    aiProvider: 'gemini',          // NUXT_AI_PROVIDER: gemini | anthropic
    aiModel: 'gemini-3.8-flash',   // NUXT_AI_MODEL
    aiFallbackModels: 'gemini-3.6-flash,gemini-3.5-flash-lite', // NUXT_AI_FALLBACK_MODELS (si el principal se satura)
    aiApiKey: '',                  // NUXT_AI_API_KEY (solo servidor)
    aiInputUsdPerMtok: 0,          // NUXT_AI_INPUT_USD_PER_MTOK (0 en nivel gratuito)
    aiOutputUsdPerMtok: 0,         // NUXT_AI_OUTPUT_USD_PER_MTOK
    public: {
      termsVersion: '2026-12-beta',
      programSlug: 'pun-2026-2027',
    },
  },

  // Cabeceras de seguridad (CSP con nonce, HSTS, etc.)
  security: {
    nonce: true,
    headers: {
      contentSecurityPolicy: {
        'default-src': ["'self'"],
        'script-src': ["'self'", "'nonce-{{nonce}}'", "'strict-dynamic'"],
        'style-src': ["'self'", "'unsafe-inline'"],
        'img-src': ["'self'", 'data:', 'https://lh3.googleusercontent.com'],
        'font-src': ["'self'", 'data:'],
        'connect-src': ["'self'", supabaseUrl, supabaseUrl.replace('https://', 'wss://')].filter(Boolean),
        'frame-ancestors': ["'none'"],
        'form-action': ["'self'"],
        'base-uri': ["'none'"],
        'object-src': ["'none'"],
        'upgrade-insecure-requests': true,
      },
      strictTransportSecurity: { maxAge: 31536000, includeSubdomains: true, preload: false },
      referrerPolicy: 'strict-origin-when-cross-origin',
      xFrameOptions: 'DENY',
      permissionsPolicy: { camera: [], microphone: [], geolocation: [] },
      crossOriginEmbedderPolicy: false,
    },
    // En Vercel cada instancia tiene su memoria: el límite real del tutor
    // vive en la BD (ai_try_consume). Este limitador es una primera barrera.
    rateLimiter: { tokensPerInterval: 120, interval: 60000 },
    requestSizeLimiter: { maxRequestSizeInBytes: 64000, maxUploadFileRequestInBytes: 1000000 },
    xssValidator: false, // validamos con Zod y no renderizamos HTML crudo
    hidePoweredBy: true,
  },

  typescript: { strict: true },
})
