import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// Books one slot for the signed-in caller (decision AP):
// 1. checks the clinic calendar is free (freeBusy),
// 2. claims the slot in the database first (unique index: one confirmed
//    appointment per slot), so two patients can't both get it,
// 3. creates the Google Calendar event with the patient as a guest
//    (sendUpdates=all → Google emails the invite); a Meet link only for
//    video calls; the clinic address for in-clinic visits,
// 4. stores the event id and Meet link on the claimed row.
// If Google fails after the claim, the row is removed again.
//
// Backward compatible with the live phase2 app: same request body
// ({date, time, patientName, phone}) and response ({success, eventId,
// appointment}); `type` is optional (missing = in_clinic).

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })

// Same slots as get-slots (unchanged): hourly, 09:00–16:00, Malaysia time.
const SLOTS = ['09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00']
const TIME_ZONE = 'Asia/Kuala_Lumpur'
const SLOT_TAKEN = { error: 'Slot is no longer available', code: 'slot_taken' }
// Calendar event title (PDPA: never the patient's name). Same in reschedule-slot.
const EVENT_TITLE = 'VerdaSense appointment'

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

  // The caller must be a signed-in user. "Verify JWT" also lets the anon key
  // through (it is a valid JWT), so resolve the token to a real user and use
  // that id and email. Anything identifying in the body is ignored.
  const jwt = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data: { user } } = jwt
    ? await supabase.auth.getUser(jwt)
    : { data: { user: null } }
  if (!user) {
    return json({ error: 'Not signed in' }, 401)
  }
  const userId = user.id
  const guestEmail = user.email ?? null

  let claimedId: string | null = null

  try {
    const { date, time, patientName, phone, type } = await req.json()

    if (!date || !time || !patientName || !phone) {
      return json({ error: 'Missing required fields' }, 400)
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !SLOTS.includes(time)) {
      return json({ error: 'Invalid date or time' }, 400)
    }
    if (type !== undefined && type !== null && type !== 'in_clinic' && type !== 'video') {
      return json({ error: 'Invalid appointment type' }, 400)
    }
    const appointmentType: 'in_clinic' | 'video' = type === 'video' ? 'video' : 'in_clinic'

    const slotStart = new Date(`${date}T${time}:00+08:00`)
    const slotEnd = new Date(slotStart.getTime() + 60 * 60 * 1000)
    if (slotStart.getTime() <= Date.now()) {
      return json({ error: 'That time has already passed' }, 400)
    }

    const accessToken = await googleAccessToken()
    const calendarId = Deno.env.get('CLINIC_CALENDAR_ID')!

    // 1. The clinic calendar must be free (staff may block time there too).
    if (await calendarBusy(accessToken, calendarId, slotStart, slotEnd)) {
      return json(SLOT_TAKEN, 409)
    }

    // Clinic details (single row). Missing table / row: no address.
    const { data: clinic } = await supabase
      .from('clinic_settings')
      .select('name, address')
      .maybeSingle()
    const location = appointmentType === 'in_clinic' ? (clinic?.address ?? null) : null

    // 2. Claim the slot. The partial unique index rejects a second confirmed
    //    appointment in the same slot (23505).
    const { data: claimed, error: claimError } = await supabase
      .from('appointments')
      .insert({
        user_id: userId,
        date,
        time: `${time}:00`,
        patient_name: patientName,
        phone,
        status: 'confirmed',
        appointment_type: appointmentType,
        location,
      })
      .select()
      .single()

    if (claimError) {
      console.error('book-slot: slot claim failed', claimError.code, claimError.message)
      if (claimError.code === '23505') return json(SLOT_TAKEN, 409)
      throw new Error(`Database error: ${claimError.message}`)
    }
    claimedId = claimed.id

    // 3. Calendar event. Guests get Google's invite email (sendUpdates=all).
    const event: Record<string, unknown> = {
      // PDPA: no patient name in the title or description; the attendee
      // email (the invite) is the only personal data sent to Google.
      summary: EVENT_TITLE,
      start: { dateTime: slotStart.toISOString(), timeZone: TIME_ZONE },
      end: { dateTime: slotEnd.toISOString(), timeZone: TIME_ZONE },
    }
    if (guestEmail) event.attendees = [{ email: guestEmail }]
    if (location) event.location = location
    if (appointmentType === 'video') {
      event.conferenceData = {
        createRequest: {
          requestId: `${claimed.id}`,
          conferenceSolutionKey: { type: 'hangoutsMeet' },
        },
      }
    }

    const eventResponse = await fetch(
      `https://www.googleapis.com/calendar/v3/calendars/${encodeURIComponent(calendarId)}/events` +
        `?conferenceDataVersion=1&sendUpdates=all`,
      {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(event),
      },
    )
    const eventData = await eventResponse.json()
    if (!eventResponse.ok || !eventData.id) {
      console.error('book-slot: event insert failed', eventResponse.status, eventData.error?.status, eventData.error?.message)
      throw new Error(`Failed to create calendar event (${eventResponse.status})`)
    }

    // Google may still be creating the Meet link ("pending"): store null,
    // the app then says "The link is in your calendar invite".
    const meetLink = appointmentType === 'video'
      ? eventData.conferenceData?.entryPoints?.find((e: any) => e.entryPointType === 'video')?.uri ?? null
      : null

    // 4. Store the event on the claimed row.
    const { data, error } = await supabase
      .from('appointments')
      .update({ google_event_id: eventData.id, meet_link: meetLink })
      .eq('id', claimed.id)
      .select()
      .single()

    if (error) {
      // Keep calendar and database in step: remove the event, then the row.
      await deleteEvent(accessToken, calendarId, eventData.id)
      throw new Error(`Database error: ${error.message}`)
    }
    claimedId = null // booked: nothing to roll back

    const inviteSent = !!guestEmail &&
      Array.isArray(eventData.attendees) &&
      eventData.attendees.some((a: any) => a.email?.toLowerCase() === guestEmail.toLowerCase())

    return json({
      success: true,
      eventId: eventData.id,
      appointment: data,
      inviteSent,
      inviteEmail: inviteSent ? guestEmail : null,
    }, 200)
  } catch (error: any) {
    console.error('book-slot: 400', error?.message)
    // Roll the claim back so the slot is free again.
    if (claimedId) {
      await supabase.from('appointments').delete().eq('id', claimedId)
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
    console.error('book-slot: token refresh failed', tokenResponse.status, tokenData.error, tokenData.error_description)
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
    console.error('book-slot: freeBusy failed', response.status, data.error?.status, data.error?.message)
    throw new Error(`Failed to check availability (${response.status})`)
  }
  return (data.calendars?.[calendarId]?.busy ?? []).length > 0
}

async function deleteEvent(accessToken: string, calendarId: string, eventId: string): Promise<void> {
  try {
    await fetch(
      `https://www.googleapis.com/calendar/v3/calendars/${encodeURIComponent(calendarId)}` +
        `/events/${encodeURIComponent(eventId)}?sendUpdates=all`,
      { method: 'DELETE', headers: { 'Authorization': `Bearer ${accessToken}` } },
    )
  } catch (_) {
    // Best effort: a leftover event only blocks the slot in get-slots.
  }
}
