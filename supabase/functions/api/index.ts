// ============================================================
// MACAVELA API — Supabase Edge Function
//
// Tam ünvan:  https://<layihə>.supabase.co/functions/v1/api
// Tətbiqdə API_BASE_URL-ə məhz bu ünvan yazılır; Flutter tərəfi
// /auth/login kimi yolları özü əlavə edir.
//
// Lazım olan secret: JWT_SECRET (uzun təsadüfi sətir)
// SUPABASE_URL və SUPABASE_SERVICE_ROLE_KEY Supabase tərəfindən
// avtomatik verilir.
//
// "Verify JWT" bu funksiya üçün SÖNDÜRÜLMƏLİDİR — tətbiq Supabase
// tokeni deyil, öz tokenimizi göndərir.
// ============================================================

import { createClient } from 'npm:@supabase/supabase-js@2'
import { SignJWT, jwtVerify } from 'npm:jose@5'

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? ''
const SERVICE_ROLE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const JWT_SECRET = Deno.env.get('JWT_SECRET') ?? ''

const db = createClient(SUPABASE_URL, SERVICE_ROLE, {
  auth: { persistSession: false, autoRefreshToken: false },
})

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
}

class HttpError extends Error {
  status: number
  constructor(status: number, message: string) {
    super(message)
    this.status = status
  }
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json' },
  })

/** Qəpik (tam ədəd) -> "10.00" sətri. Pul heç vaxt float kimi ötürülmür. */
const som = (qepik: number | string | null | undefined): string => {
  const n = Number(qepik ?? 0)
  return (n / 100).toFixed(2)
}

const secretKey = () => new TextEncoder().encode(JWT_SECRET)

async function issueToken(sub: string, role: string): Promise<string> {
  return await new SignJWT({ role })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(sub)
    .setIssuedAt()
    .setExpirationTime('30d')
    .sign(secretKey())
}

async function requireGuide(req: Request): Promise<{ id: string; role: string }> {
  const raw = (req.headers.get('authorization') ?? '').replace(/^Bearer\s+/i, '').trim()
  if (!raw) throw new HttpError(401, 'Token yoxdur')
  try {
    const { payload } = await jwtVerify(raw, secretKey())
    const id = String(payload.sub ?? '')
    if (!id) throw new Error('sub yoxdur')
    return { id, role: String(payload.role ?? 'guide') }
  } catch {
    throw new HttpError(401, 'Token etibarsızdır və ya vaxtı bitib')
  }
}

// ------------------------------------------------------------
// Endpoint-lər
// ------------------------------------------------------------

async function login(req: Request): Promise<Response> {
  const body = await req.json().catch(() => ({}) as Record<string, unknown>)
  const identifier = String((body as Record<string, unknown>).identifier ?? '').trim()
  const password = String((body as Record<string, unknown>).password ?? '')

  if (!identifier || !password) {
    throw new HttpError(400, 'identifier və password tələb olunur')
  }

  const { data, error } = await db.rpc('verify_guide', {
    p_identifier: identifier,
    p_password: password,
  })
  if (error) {
    console.error('verify_guide xətası:', error.message)
    throw new HttpError(500, 'Server xətası')
  }

  const row = (data as Array<{ id: string; role: string }> | null)?.[0]
  if (!row) throw new HttpError(401, 'İstifadəçi adı və ya parol yanlışdır')

  return json({
    access_token: await issueToken(row.id, row.role),
    token_type: 'Bearer',
    expires_in: 30 * 24 * 60 * 60,
  })
}

async function businesses(): Promise<Response> {
  const { data, error } = await db
    .from('businesses')
    .select(
      'id,name,category,address,latitude,longitude,commission_percent,' +
        'commission_label,description,image_url,' +
        'products:business_products(id,name,description,price_qepik,image_url,sales_count)',
    )
    .eq('active', true)
    .order('name')

  if (error) {
    console.error('businesses xətası:', error.message)
    throw new HttpError(500, 'Server xətası')
  }

  const rows = (data ?? []) as unknown as Array<Record<string, unknown>>
  return json(
    rows.map((b) => ({
      id: b.id,
      name: b.name,
      category: b.category ?? '',
      address: b.address ?? '',
      latitude: b.latitude,
      longitude: b.longitude,
      commission_percent: b.commission_percent === null ? null : Number(b.commission_percent),
      commission_label: b.commission_label ?? '',
      description: b.description ?? '',
      image_url: b.image_url ?? '',
      products: ((b.products ?? []) as Array<Record<string, unknown>>).map((p) => ({
        id: p.id,
        name: p.name,
        description: p.description ?? '',
        price_qepik: Number(p.price_qepik ?? 0),
        image_url: p.image_url ?? '',
        sales_count: Number(p.sales_count ?? 0),
      })),
    })),
  )
}

async function balance(guideId: string): Promise<Response> {
  const { data, error } = await db.rpc('guide_balance', { p_guide: guideId })
  if (error) {
    console.error('guide_balance xətası:', error.message)
    throw new HttpError(500, 'Server xətası')
  }

  const row = ((data ?? []) as Array<Record<string, unknown>>)[0] ?? {}
  return json({
    total_earned: som(row.total_earned_qepik as number),
    available: som(row.available_qepik as number),
    pending: som(row.pending_qepik as number),
    paid: som(row.paid_qepik as number),
    cancelled: som(row.cancelled_qepik as number),
  })
}

async function transactions(guideId: string): Promise<Response> {
  const { data, error } = await db
    .from('transactions')
    .select(
      'id,status,gross_qepik,commission_qepik,created_at,tourist_name,card_last8,' +
        'businesses(name),transaction_items(name,quantity,unit_price_qepik)',
    )
    .eq('guide_id', guideId)
    .order('created_at', { ascending: false })

  if (error) {
    console.error('transactions xətası:', error.message)
    throw new HttpError(500, 'Server xətası')
  }

  const rows = (data ?? []) as unknown as Array<Record<string, unknown>>
  return json(
    rows.map((t) => {
      const business = t.businesses as { name?: string } | null
      const items = (t.transaction_items ?? []) as Array<Record<string, unknown>>
      return {
        id: t.id,
        business_name: business?.name ?? '',
        status: t.status,
        gross_amount: som(t.gross_qepik as number),
        commission_amount: t.commission_qepik === null ? null : som(t.commission_qepik as number),
        created_at: t.created_at,
        tourist_name: t.tourist_name ?? '',
        card_last8: t.card_last8 ?? '',
        items: items.map((i) => ({
          name: i.name,
          quantity: Number(i.quantity ?? 1),
          unit_price_qepik: Number(i.unit_price_qepik ?? 0),
        })),
      }
    }),
  )
}

// ------------------------------------------------------------
// Marşrutlaşdırma
// ------------------------------------------------------------

/** "/functions/v1/api/auth/login" -> "/auth/login" */
function routeOf(pathname: string): string {
  const marker = '/functions/v1/api'
  let p = pathname
  if (p.startsWith(marker)) p = p.slice(marker.length)
  if (!p.startsWith('/')) p = '/' + p
  p = p.replace(/\/+$/, '')
  return p === '' ? '/' : p
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS })
  }

  try {
    if (!JWT_SECRET) throw new HttpError(500, 'JWT_SECRET təyin olunmayıb')

    const route = routeOf(new URL(req.url).pathname)

    if (route === '/health') return json({ ok: true, time: new Date().toISOString() })

    if (route === '/auth/login') {
      if (req.method !== 'POST') throw new HttpError(405, 'Yalnız POST')
      return await login(req)
    }

    if (route === '/businesses') {
      await requireGuide(req)
      return await businesses()
    }

    if (route === '/guide/balance') {
      const guide = await requireGuide(req)
      return await balance(guide.id)
    }

    if (route === '/guide/transactions') {
      const guide = await requireGuide(req)
      return await transactions(guide.id)
    }

    throw new HttpError(404, `Naməlum yol: ${route}`)
  } catch (e) {
    if (e instanceof HttpError) return json({ error: e.message }, e.status)
    console.error('Gözlənilməz xəta:', e)
    return json({ error: 'Daxili server xətası' }, 500)
  }
})
