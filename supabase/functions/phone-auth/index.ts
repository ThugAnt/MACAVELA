// ============================================================
// MACAVELA — Telefon təsdiqi və hesab kodu bərpası (real SMS OTP)
//
// Tam ünvan: https://<layihə>.supabase.co/functions/v1/phone-auth
// "Verify JWT" SÖNDÜRÜLMƏLİDİR; `verify` rejimində JWT funksiya özü yoxlayır.
//
// Lazım olan konfiqurasiya (Supabase Dashboard):
//   Authentication → Sign In / Providers → Phone: aktiv, Twilio bağlı.
//   Bu funksiyanın secret-i YOXDUR: SUPABASE_URL, SUPABASE_ANON_KEY və
//   SUPABASE_SERVICE_ROLE_KEY Supabase tərəfindən avtomatik verilir.
//   service_role açarı yalnız serverdədir, APK-da saxlanılmır.
//
// Sorğu:  POST { "action": "start" | "verify" | "resend",
//                 "purpose": "verify" | "recover",
//                 "phone": "+994501234567", "code": "123456" }
// Cavab:  { "ok": true, ... } və ya { "ok": false, "code": "..." }
//
// Təhlükəsizlik:
//   - recover: telefon mövcud deyilsə və ya təsdiqlənməyibsə də cavab eynidir
//     (generic ok). Yalnız təsdiqlənmiş Auth telefonu olan istifadəçiyə SMS gəlir.
//   - OTP yalnız Supabase Auth vasitəsilə göndərilir (shouldCreateUser: false).
//   - 60 saniyəlik göndərmə intervalı, 5 cəhd limiti, 300 saniyə OTP müddəti.
//   - Başqa istifadəçinin hesab məlumatı qaytarılmır: recover yalnız OTP ilə
//     təsdiqlənmiş Auth istifadəçisinin öz sətirini oxuyur.
//   - OTP, telefon və tokenlər loglanmır.
// ============================================================

import { createClient, SupabaseClient } from 'npm:@supabase/supabase-js@2'

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? ''
const SERVICE_ROLE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const ANON_KEY = Deno.env.get('SUPABASE_ANON_KEY') ??
  'sb_publishable_AK_8xV7pPLTpNbGI9mDREg_NsFOMf6R'

const OTP_TTL_SECONDS = 300
const RESEND_SECONDS = 60
const MAX_ATTEMPTS = 5

const admin = createClient(SUPABASE_URL, SERVICE_ROLE, {
  auth: { persistSession: false, autoRefreshToken: false },
})

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...CORS },
  })
}

/** Telefonu E.164 formatına gətirir; uyğun deyilsə null. */
function normalizePhone(input: unknown): string | null {
  if (typeof input !== 'string') return null
  let s = input.trim().replace(/[\s\-().]/g, '')
  if (s.startsWith('00')) s = `+${s.slice(2)}`

  if (s.startsWith('+')) {
    const digits = s.slice(1)
    if (!/^[1-9][0-9]{7,14}$/.test(digits)) return null
    if (digits.startsWith('994') && digits.length !== 12) return null
    return `+${digits}`
  }

  const digits = s.replace(/\D/g, '')
  if (digits.length === 10 && digits.startsWith('0')) {
    return `+994${digits.slice(1)}`
  }
  if (digits.length === 9) return `+994${digits}`
  if (digits.length === 12 && digits.startsWith('994')) return `+${digits}`
  return null
}

function clientWithJwt(token: string): SupabaseClient {
  return createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
}

function anonymousClient(): SupabaseClient {
  return createClient(SUPABASE_URL, ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
}

async function userFromRequest(
  req: Request,
): Promise<{ id: string; token: string } | null> {
  const header = req.headers.get('Authorization') ?? ''
  if (!header.startsWith('Bearer ')) return null
  const token = header.slice(7).trim()
  if (!token) return null
  try {
    const client = clientWithJwt(token)
    const { data, error } = await client.auth.getUser(token)
    if (error || !data?.user) return null
    return { id: data.user.id, token }
  } catch {
    return null
  }
}

async function rpc(name: string, params: Record<string, unknown>) {
  try {
    const { data, error } = await admin.rpc(name, params)
    if (error) return { ok: false, code: 'server' }
    if (data && typeof data === 'object') {
      return data as Record<string, unknown>
    }
    return { ok: false, code: 'server' }
  } catch {
    return { ok: false, code: 'server' }
  }
}

async function lookupPhone(phone: string) {
  try {
    const { data, error } = await admin.rpc('phone_identity_lookup', {
      p_phone: phone,
    })
    if (error) return null
    const rows = Array.isArray(data) ? data : []
    return rows.length > 0 ? (rows[0] as Record<string, unknown>) : null
  } catch {
    return null
  }
}

async function markProfileVerified(userId: string, phone: string) {
  try {
    await admin
      .from('profiles')
      .update({ phone, phone_verified: true })
      .eq('id', userId)
  } catch {
    // Profil yenilənmədi — Auth təsdiqi qalır; təkrar cəhd mümkündür.
  }
}

async function handleStart(req: Request, body: Record<string, unknown>) {
  const purpose = body.purpose === 'verify' ? 'verify' : 'recover'
  const phone = normalizePhone(body.phone)
  if (!phone) return json({ ok: false, code: 'invalid_phone' })

  if (purpose === 'verify') {
    const auth = await userFromRequest(req)
    if (!auth) return json({ ok: false, code: 'unauthorized' }, 401)

    try {
      const { data } = await admin.auth.admin.getUserById(auth.id)
      const current = data?.user
      if (current?.phone === phone && current?.phone_confirmed_at) {
        return json({ ok: false, code: 'already_verified' })
      }
    } catch {
      // Davam edirik; aşağıdakı yoxlama yenidən aparılır.
    }

    // Bu nömrə başqa Auth istifadəçisinə aiddirsə, kod göndərilmir.
    // Cavab ümumidir (başqasının nömrəsi haqqında məlumat verilmir).
    const existing = await lookupPhone(phone)
    if (existing && existing.user_id !== auth.id) {
      return json({ ok: false, code: 'cannot_send' })
    }

    const begin = await rpc('phone_otp_begin', {
      p_phone: phone,
      p_purpose: 'verify',
      p_user_id: auth.id,
      p_ttl_seconds: OTP_TTL_SECONDS,
      p_cooldown_seconds: RESEND_SECONDS,
    })
    if (begin.ok !== true) return json(begin)

    try {
      const userClient = clientWithJwt(auth.token)
      const { error } = await userClient.auth.updateUser({ phone })
      if (error) {
        // SMS göndərilmədi — istifadəçi dərhal yenidən cəhd edə bilsin.
        await admin
          .from('phone_otp_challenges')
          .delete()
          .eq('phone', phone)
          .eq('purpose', 'verify')
        return json({ ok: false, code: 'sms_failed' })
      }
    } catch {
      await admin
        .from('phone_otp_challenges')
        .delete()
        .eq('phone', phone)
        .eq('purpose', 'verify')
      return json({ ok: false, code: 'sms_failed' })
    }

    return json({
      ok: true,
      resend_after: RESEND_SECONDS,
      expires_in: OTP_TTL_SECONDS,
    })
  }

  // recover: cavab həmişə ümumidir.
  const begin = await rpc('phone_otp_begin', {
    p_phone: phone,
    p_purpose: 'recover',
    p_user_id: null,
    p_ttl_seconds: OTP_TTL_SECONDS,
    p_cooldown_seconds: RESEND_SECONDS,
  })

  if (begin.ok !== true) {
    if (begin.code === 'rate_limited') {
      const retry = Number(begin.retry_after ?? RESEND_SECONDS)
      return json({
        ok: true,
        resend_after: Number.isFinite(retry) ? retry : RESEND_SECONDS,
        expires_in: OTP_TTL_SECONDS,
      })
    }
    return json({ ok: false, code: 'server' })
  }

  // Yalnız Auth telefoni təsdiqlənmiş və profili təsdiqli istifadəçiyə SMS.
  const target = await lookupPhone(phone)
  const eligible = !!target &&
    target.phone_confirmed === true &&
    target.phone_verified === true &&
    target.status === 'active'

  if (eligible) {
    try {
      const anon = anonymousClient()
      const { error } = await anon.auth.signInWithOtp({
        phone,
        options: { shouldCreateUser: false },
      })
      if (error) {
        // SMS provayderi xətası — istifadəçiyə ümumi cavab qaytarılır.
        console.error('phone-auth: SMS göndərilmədi')
      }
    } catch {
      console.error('phone-auth: SMS sorğusu alınmadı')
    }
  }

  return json({
    ok: true,
    resend_after: RESEND_SECONDS,
    expires_in: OTP_TTL_SECONDS,
  })
}

async function handleVerify(req: Request, body: Record<string, unknown>) {
  const purpose = body.purpose === 'verify' ? 'verify' : 'recover'
  const phone = normalizePhone(body.phone)
  const code = String(body.code ?? '').replace(/\D/g, '')
  if (!phone) return json({ ok: false, code: 'invalid_phone' })
  if (!/^[0-9]{6}$/.test(code)) return json({ ok: false, code: 'invalid_otp' })

  let auth: { id: string; token: string } | null = null
  if (purpose === 'verify') {
    auth = await userFromRequest(req)
    if (!auth) return json({ ok: false, code: 'unauthorized' }, 401)
  }

  // Hər cəhd (uğurlu və ya uğursuz) sayılır: maksimum 5 cəhd.
  const attempt = await rpc('phone_otp_attempt', {
    p_phone: phone,
    p_purpose: purpose,
  })
  if (attempt.ok !== true) return json(attempt)

  if (purpose === 'verify' && auth) {
    try {
      const userClient = clientWithJwt(auth.token)
      const { data, error } = await userClient.auth.verifyOtp({
        type: 'phone_change',
        phone,
        token: code,
      })
      if (error || !data?.user || data.user.id !== auth.id) {
        return json({ ok: false, code: 'invalid_otp' })
      }
    } catch {
      return json({ ok: false, code: 'invalid_otp' })
    }

    await rpc('phone_otp_mark_verified', {
      p_phone: phone,
      p_purpose: 'verify',
    })
    await markProfileVerified(auth.id, phone)
    return json({ ok: true, phone })
  }

  // recover: OTP yalnız Supabase Auth-da yoxlanılır (shouldCreateUser: false).
  let session: { access_token: string; refresh_token: string } | null = null
  let userId = ''
  try {
    const anon = anonymousClient()
    const { data, error } = await anon.auth.verifyOtp({
      type: 'sms',
      phone,
      token: code,
    })
    if (
      error || !data?.session || !data?.user ||
      data.user.phone !== phone || !data.user.phone_confirmed_at
    ) {
      return json({ ok: false, code: 'invalid_otp' })
    }
    session = {
      access_token: data.session.access_token,
      refresh_token: data.session.refresh_token,
    }
    userId = data.user.id
  } catch {
    return json({ ok: false, code: 'invalid_otp' })
  }

  // Yalnız OTP ilə təsdiqlənmiş istifadəçinin öz məlumatı oxunur.
  try {
    const { data: profile, error: profileError } = await admin
      .from('profiles')
      .select('full_name, role, status, phone, phone_verified')
      .eq('id', userId)
      .maybeSingle()

    if (
      profileError || !profile ||
      profile.phone_verified !== true ||
      profile.phone !== phone
    ) {
      return json({ ok: false, code: 'not_verified' })
    }
    if (
      profile.status !== 'active'
    ) {
      return json({ ok: false, code: 'blocked' })
    }

    let guideCode = ''
    try {
      const { data: guide } = await admin
        .from('guides')
        .select('guide_code')
        .eq('user_id', userId)
        .maybeSingle()
      guideCode = String(guide?.guide_code ?? '')
    } catch {
      guideCode = ''
    }

    await rpc('phone_otp_mark_verified', {
      p_phone: phone,
      p_purpose: 'recover',
    })

    return json({
      ok: true,
      access_token: session.access_token,
      refresh_token: session.refresh_token,
      account: {
        full_name: String(profile.full_name ?? ''),
        role: String(profile.role ?? 'guide'),
        guide_code: guideCode,
      },
    })
  } catch {
    return json({ ok: false, code: 'server' })
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: CORS })
  }
  if (req.method !== 'POST') {
    return json({ ok: false, code: 'method' }, 405)
  }

  let body: Record<string, unknown>
  try {
    const parsed = await req.json()
    if (!parsed || typeof parsed !== 'object') {
      return json({ ok: false, code: 'bad_request' }, 400)
    }
    body = parsed as Record<string, unknown>
  } catch {
    return json({ ok: false, code: 'bad_request' }, 400)
  }

  const action = String(body.action ?? 'start')
  try {
    if (action === 'start' || action === 'resend') {
      return await handleStart(req, body)
    }
    if (action === 'verify') {
      return await handleVerify(req, body)
    }
    return json({ ok: false, code: 'bad_request' }, 400)
  } catch {
    console.error('phone-auth: gözlənilməz xəta')
    return json({ ok: false, code: 'server' }, 500)
  }
})
