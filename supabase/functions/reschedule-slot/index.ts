import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// Moves one of the caller's appointments to a new slot (decision AP).
// - Only the caller's own, confirmed, future appointment; the same slot is
//   refused.
// - The new slot must be free on the clinic calendar (freeBusy).
// - The row is moved first: the unique index (one confirmed appointment per
//   slot) rejects a slot someone else just took.
// - Then the existing Calendar event's time is patched (sendUpdates=all), so
//   its Meet link and guests stay. If Google fails, the row is moved back.
// Patients still can't change date / time themselves (RLS: status →
// cancelled only); this function writes with the service role.
//
// Request: { appointmentId, date: 'YYYY-MM-DD', time: 'HH:mm' }
// Response: { success, appointment } | { error, code? }
//   code 'slot_taken' (409): someone else has that time; nothing changed.

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })

// Same slots as get-slots and book-slot.
const SLOTS = ['09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00']
const TIME_ZONE = 'Asia/Kuala_Lumpur'
const SLOT_TAKEN = { error: 'Slot is no longer available', code: 'slot_taken' }

const startOf = (date: string, time: string) => new Date(`${date}T${time.slice(0, 5)}:00+08:00`)

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !supabaseServiceRoleKey) {
    return json({ error: 'Missing server configuration' }, 500)
  }
  const supabase = createClient(supabaseUrl, supabaseServiceRoleKey)

  // Signed-in user only ("Verify JWT" also lets the anon key through).
  const jwt = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data: { user } } = jwt
    ? await supabase.auth.getUser(jwt)
    : { data: { user: null } }
  if (!user) {
    return json({ error: 'Not signed in' }, 401)
  }

  // Set once the row has been moved, so a later failure can move it back.
  let moved: { id: string; date: string; time: string } | null = null

  try {
    const { appointmentId, date, time } = await req.json()
    if (!appointmentId || typeof appointmentId !== 'string') {
      return json({ error: 'Missing appointmentId' }, 400)
    }
    if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date) || !SLOTS.includes(time)) {
      return json({ error: 'Invalid date or time' }, 400)
    }

    // 1. Only the caller's own appointment (someone else's id looks missing).
    const { data: appointment, error: loadError } = await supabase
      .from('appointments')
      .select('id, status, date, time, google_event_id')
      .eq('id', appointmentId)
      .eq('user_id', user.id)
      .maybeSingle()
    if (loadError) throw new Error(`Database error: ${loadError.message}`)
    if (!appointment) return json({ error: 'Appointment not found' }, 404)
    if (appointment.status !== 'confirmed') {
      return json({ error: `A ${appointment.status} appointment can't be rescheduled` }, 409)
    }
    if (startOf(appointment.date, appointment.time).getTime() <= Date.now()) {
      return json({ error: 'This appointment has already started' }, 409)
    }
    if (!appointment.google_event_id) {
      return json({ error: 'This appointment has no calendar event to move' }, 409)
    }

    const newStart = startOf(date, time)
    const newEnd = new Date(newStart.getTime() + 60 * 60 * 1000)
    if (newStart.getTime() <= Date.now()) {
      return json({ error: 'That time has already passed' }, 400)
    }
    if (appointment.date === date && appointment.time.slice(0, 5) === time) {
      return json({ error: 'That is already the appointment time', code: 'same_slot' }, 400)
    }

    const accessToken = await googleAccessToken()
    const calendarId = Deno.env.get('CLINIC_CALENDAR_ID')!

    // 2. The new slot must be free on the clinic calendar.
    if (await calendarBusy(accessToken, calendarId, newStart, newEnd)) {
      return json(SLOT_TAKEN, 409)
    }

    // 3. Move the row first (claims the new slot; 23505 = just taken).
    const { error: moveError } = await supabase
      .from('appointments')
      .update({ date, time: `${time}:00` })
      .eq('id', appointment.id)
      .eq('status', 'confirmed')
    if (moveError) {
      if (moveError.code === '23505') return json(SLOT_TAKEN, 409)
      throw new Error(`Database error: ${moveError.message}`)
    }
    moved = { id: appointment.id, date: appointment.date, time: appointment.time }

    // 4. Patch the existing event's time: same event, Meet link and guests.
    //    The title is reset too, so events booked with the patient's name
    //    in the title lose it when moved (PDPA; same title as book-slot).
    const patchResponse = await fetch(
      `https://www.googleapis.com/calendar/v3/calendars/${encodeURIComponent(calendarId)}` +
        `/events/${encodeURIComponent(appointment.google_event_id)}?sendUpdates=all`,
      {
        method: 'PATCH',
        headers: { 'Authorization': `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          summary: 'VerdaSense appointment',
          start: { dateTime: newStart.toISOString(), timeZone: TIME_ZONE },
          end: { dateTime: newEnd.toISOString(), timeZone: TIME_ZONE },
        }),
      },
    )
    if (!patchResponse.ok) {
      throw new Error(`Failed to move calendar event (${patchResponse.status})`)
    }
    moved = null // done: nothing to roll back

    const { data: updated, error: reloadError } = await supabase
      .from('appointments')
      .select()
      .eq('id', appointment.id)
      .single()
    if (reloadError) throw new Error(`Database error: ${reloadError.message}`)

    return json({ success: true, appointment: updated }, 200)
  } catch (error: any) {
    // Move the row back so the original appointment is kept.
    if (moved) {
      await supabase
        .from('appointments')
        .update({ date: moved.date, time: moved.time })
        .eq('id', moved.id)
    }
    return json({ error: error.message }, 400)
  }
})

async function googleAccessToken(): Promise<string> {
  const clientId = Deno.env.get('GOOGLE_CLIENT_ID')
  const clientSecret = Deno.env.get('GOOGLE_CLIENT_SECRET')
  const refreshToken = Deno.env.get('GOOGLE_REFRESH_TOKEN')
  const calendarId = Deno.env.get('CLINIC_CALENDAR_ID')
  if (!clientId || !clientSecret || !refreshToken || !calendarId) {
    throw new Error('Missing server configuration')
  }
  const tokenResponse = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      client_id: clientId,
      client_secret: clientSecret,
      refresh_token: refreshToken,
      grant_type: 'refresh_token',
    }),
  })
  const tokenData = await tokenResponse.json()
  if (!tokenData.access_token) {
    throw new Error('Failed to get Google access token')
  }
  return tokenData.access_token
}

async function calendarBusy(accessToken: string, calendarId: string, start: Date, end: Date): Promise<boolean> {
  const response = await fetch('https://www.googleapis.com/calendar/v3/freeBusy', {
    method: 'POST',
    headers: { 'Authorization': `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      timeMin: start.toISOString(),
      timeMax: end.toISOString(),
      timeZone: TIME_ZONE,
      items: [{ id: calendarId }],
    }),
  })
  const data = await response.json()
  if (!response.ok) {
    throw new Error(`Failed to check availability (${response.status})`)
  }
  return (data.calendars?.[calendarId]?.busy ?? []).length > 0
}
