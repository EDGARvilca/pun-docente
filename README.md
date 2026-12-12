# PUN Docente (beta)

Plataforma de práctica para la Prueba Nacional del concurso de nombramiento docente (Perú).
Beta enfocada en Secundaria, Ciencia y Tecnología.

**Stack:** Nuxt 4 + Nuxt UI, Supabase (Postgres con RLS y funciones RPC), despliegue en Vercel.
Tutor IA intercambiable: Gemini (gratis, por defecto) o Claude.

## Funciones

- Acceso por invitación (código) y aceptación de términos y privacidad.
- Diagnóstico, práctica con retroalimentación, simulacro cronometrado (hora del servidor) y repaso espaciado.
- Puntaje proyectado con rango de confianza y etiquetado de errores.
- Tutor IA por pregunta, solo después de responderla y nunca durante un simulacro.
- Panel de administración con doble control: quien redacta una pregunta no puede publicarla.
- Derechos ARCO: exportar datos y eliminar la cuenta.

## Seguridad

- RLS en todas las tablas. El banco de preguntas no es legible directamente: la respuesta correcta
  solo se revela vía RPC después de responder (o al terminar el simulacro).
- Funciones `SECURITY DEFINER` con `search_path` vacío; helpers en el esquema `private`.
- Códigos de invitación guardados como hash SHA-256.
- Cuota diaria de IA por usuario y tope global de gasto, atómicos en la base de datos.
- CSP estricta con nonce, HSTS, `frame-ancestors 'none'`, límite de tamaño y de frecuencia de peticiones.
- Claves de IA y service role solo en el servidor. Auditoría de cambios en preguntas.

## Desarrollo

```bash
pnpm install
cp .env.example .env   # completa las variables
pnpm dev
```

Base de datos local (Postgres) y pruebas de seguridad:

```bash
./scripts_db_test.sh
```

Las migraciones están en `supabase/migrations` y los datos de catálogo en `supabase/seed.sql`.
Las preguntas de ejemplo del seed son originales. Las preguntas oficiales de evaluaciones pasadas
no se incluyen en este repositorio.
