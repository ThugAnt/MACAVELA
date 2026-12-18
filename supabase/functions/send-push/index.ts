// ============================================================
// MACAVELA — Push bildiriş göndərən Edge Function
//
// Tam ünvan: https://<layihə>.supabase.co/functions/v1/send-push
// "Verify JWT" SÖNDÜRÜLMƏLİDİR (webhook publishable açarla çağırır).
//
// Lazım olan secret-lər:
//   FCM_SERVICE_ACCOUNT — Firebase → Project settings → Service accounts →
//     Generate new private key. Faylın bütün JSON mətnini secret kimi yazın.
//   PUSH_WEBHOOK_SECRET — uzun təsadüfi sətir. `app_secrets` cədvəlindəki
//     `push_webhook_secret` dəyəri ilə eyni olmalıdır.
// SUPABASE_URL və SUPABASE_SERVICE_ROLE_KEY Supabase tərəfindən avtomatik verilir.
//
// Sorğu `x-webhook-secret` başlığı ilə gəlməlidir; əks halda 401.
//
// Gələn sorğu: { "notification_id": "<uuid>" }
// Funksiya bildirişi bazadan özü oxuyur, pushed_at ilə bir dəfəlik işarələyir
// və FCM HTTP v1 ilə istifadəçinin cihazlarına göndərir.
// ============================================================

import { createClient } from 'npm:@supabase/supabase-js@2'

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? ''
const SERVICE_ROLE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const FCM_SERVICE_ACCOUNT = Deno.env.get('FCM_SERVICE_ACCOUNT') ?? ''
const PUSH_WEBHOOK_SECRET = Deno.env.get('PUSH_WEBHOOK_SECRET') ?? ''

/** Sabit vaxtlı müqayisə — başlıq sızmasın. */
function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false
  let diff = 0
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i)
  return diff === 0
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

const db = createClient(SUPABASE_URL, SERVICE_ROLE, {
  auth: { persistSession: false, autoRefreshToken: false },
})

async function logSecurityEvent(
  action: string,
  details: Record<string, unknown> = {},
): Promise<void> {
  try {
    await db.from('security_audit_log').insert({
      actor_id: null,
      actor_role: 'anonymous',
      action,
      table_name: null,
      row_id: null,
      details,
    })
  } catch {
    // Audit cədvəli yoxdursa push-i bloklamırıq.
  }
}

type ServiceAccount = {
  client_email: string
  private_key: string
  project_id: string
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'X-Content-Type-Options': 'nosniff',
    },
  })

const b64url = (input: Uint8Array | string): string => {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : input
  let bin = ''
  for (const b of bytes) bin += String.fromCharCode(b)
  return btoa(bin).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_')
}

/** Google service account ilə FCM üçün OAuth2 access token alır. */
async function getAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000)
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))
  const claims = b64url(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  )
  const unsigned = `${header}.${claims}`
  const pem = sa.private_key.replace(/\\n/g, '\n')
  const derB64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '')
  const der = Uint8Array.from(atob(derB64), (c) => c.charCodeAt(0))
  const key = await crypto.subtle.importKey(
    'pkcs8',
    der,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  )
  const sig = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  )
  const assertion = `${unsigned}.${b64url(new Uint8Array(sig))}`

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body:
      'grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer' +
      `&assertion=${assertion}`,
  })
  if (!res.ok) {
    throw new Error(`Google token xətası: ${res.status} ${await res.text()}`)
  }
  const data = (await res.json()) as { access_token?: string }
  if (!data.access_token) throw new Error('Google access_token gəlmədi')
  return data.access_token
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Yalnız POST' }, 405)

  if (!PUSH_WEBHOOK_SECRET) {
    await logSecurityEvent('push_webhook_misconfigured')
    return json({ error: 'PUSH_WEBHOOK_SECRET təyin olunmayıb' }, 500)
  }
  const provided = req.headers.get('x-webhook-secret') ?? ''
  if (!safeEqual(provided, PUSH_WEBHOOK_SECRET)) {
    await logSecurityEvent('push_webhook_unauthorized')
    return json({ error: 'İcazə yoxdur' }, 401)
  }

  let notificationId = ''
  try {
    const body = (await req.json()) as Record<string, unknown>
    notificationId = String(body.notification_id ?? '').trim()
  } catch {
    return json({ error: 'Yanlış JSON' }, 400)
  }
  if (!notificationId) return json({ error: 'notification_id yoxdur' }, 400)
  if (!UUID_RE.test(notificationId)) {
    return json({ error: 'notification_id yanlışdır' }, 400)
  }

  if (!SUPABASE_URL || !SERVICE_ROLE) {
    return json({ error: 'Supabase env yoxdur' }, 500)
  }

  // Bildirişi bir dəfəlik "götür" — təkrar çağırışlar push göndərmir.
  const { data: row, error: claimError } = await db
    .from('notifications')
    .update({ pushed_at: new Date().toISOString() })
    .eq('id', notificationId)
    .is('pushed_at', null)
    .select('id,user_id,title,body,kind,ref_id')
    .maybeSingle()

  if (claimError) {
    console.error('Bildiriş oxunmadı:', claimError.message)
    return json({ error: 'Bildiriş oxunmadı' }, 500)
  }
  if (!row) return json({ ok: true, skipped: 'artıq göndərilib və ya yoxdur' })

  if (!FCM_SERVICE_ACCOUNT) {
    await db.from('notifications').update({ pushed_at: null }).eq('id', notificationId)
    return json({ error: 'FCM_SERVICE_ACCOUNT təyin olunmayıb' }, 500)
  }

  let sa: ServiceAccount
  try {
    sa = JSON.parse(FCM_SERVICE_ACCOUNT) as ServiceAccount
    if (!sa.client_email || !sa.private_key || !sa.project_id) {
      throw new Error('service account natamamdır')
    }
  } catch (e) {
    await db.from('notifications').update({ pushed_at: null }).eq('id', notificationId)
    console.error('FCM_SERVICE_ACCOUNT yanlışdır:', String(e))
    return json({ error: 'FCM_SERVICE_ACCOUNT yanlışdır' }, 500)
  }

  const { data: tokenRows, error: tokenError } = await db
    .from('device_tokens')
    .select('token')
    .eq('user_id', row.user_id)

  if (tokenError) {
    await db.from('notifications').update({ pushed_at: null }).eq('id', notificationId)
    console.error('Tokenlər oxunmadı:', tokenError.message)
    return json({ error: 'Tokenlər oxunmadı' }, 500)
  }

  const tokens = ((tokenRows ?? []) as Array<{ token: string }>).map((t) => t.token)
  if (tokens.length === 0) return json({ ok: true, sent: 0, reason: 'token yoxdur' })

  let accessToken: string
  try {
    accessToken = await getAccessToken(sa)
  } catch (e) {
    await db.from('notifications').update({ pushed_at: null }).eq('id', notificationId)
    console.error(String(e))
    return json({ error: 'Google token alınmadı' }, 502)
  }

  const endpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`
  const payload = {
    title: row.title ?? '',
    body: row.body ?? '',
    data: {
      kind: String(row.kind ?? ''),
      ref_id: String(row.ref_id ?? ''),
      notification_id: String(row.id ?? ''),
    },
  }

  let sent = 0
  const failed: string[] = []

  for (const token of tokens) {
    const message = {
      message: {
        token,
        notification: { title: payload.title, body: payload.body },
        data: payload.data,
        android: {
          priority: 'HIGH',
          notification: { sound: 'default' },
        },
      },
    }
    try {
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(message),
      })
      if (res.ok) {
        sent++
        continue
      }
      const text = await res.text()
      failed.push(`${res.status}`)
      // Artıq mövcud olmayan tokeni sil.
      if (res.status === 404 || text.includes('UNREGISTERED')) {
        await db.from('device_tokens').delete().eq('token', token)
      } else {
        // Cavab mətnini loglamırıq: token və ya daxili detal ola bilər.
        console.error('FCM xətası:', res.status)
      }
    } catch (e) {
      failed.push(String(e))
      console.error('FCM şəbəkə xətası:', String(e))
    }
  }

  return json({ ok: true, sent, failed: failed.length })
})
