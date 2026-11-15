import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// Cancels one of the caller's appointments: deletes its Google Calendar
// event (so the slot can be booked again) and sets status = 'cancelled'.
// Counterpart of book-slot. Safe to retry: an event that is already gone
// counts as deleted, and an already-cancelled appointment returns success.

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })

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

  // The caller must be a signed-in user ("Verify JWT" also lets the anon key
  // through, so resolve the token to a real user).
  const jwt = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data: { user } } = jwt
    ? await supabase.auth.getUser(jwt)
    : { data: { user: null } }
  if (!user) {
    return json({ error: 'Not signed in' }, 401)
  }

  try {
    const { appointmentId } = await req.json()
    if (!appointmentId || typeof appointmentId !== 'string') {
      return json({ error: 'Missing appointmentId' }, 400)
    }

    // 1. Only the caller's own appointment. Someone else's id looks the same
    //    as a missing one.
    const { data: appointment, error: loadError } = await supabase
      .from('appointments')
      .select('id, status, google_event_id')
      .eq('id', appointmentId)
      .eq('user_id', user.id)
      .maybeSingle()

    if (loadError) {
      throw new Error(`Database error: ${loadError.message}`)
    }
    if (!appointment) {
      return json({ error: 'Appointment not found' }, 404)
    }
    if (appointment.status === 'cancelled') {
      return json({ success: true, appointment }, 200)
    }
    if (appointment.status !== 'confirmed') {
      return json({ error: `A ${appointment.status} appointment can't be cancelled` }, 409)
    }

    // 2. Delete the calendar event first. If Google fails, nothing is
    //    cancelled and the user can retry. 404 / 410 = already gone.
    if (appointment.google_event_id) {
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

      const deleteResponse = await fetch(
        `https://www.googleapis.com/calendar/v3/calendars/${encodeURIComponent(calendarId)}` +
          `/events/${encodeURIComponent(appointment.google_event_id)}` +
          // Decision AP: the patient is a guest, so Google emails them the
          // cancellation.
          `?sendUpdates=all`,
        {
          method: 'DELETE',
          headers: { 'Authorization': `Bearer ${tokenData.access_token}` },
        },
      )
      if (!deleteResponse.ok && deleteResponse.status !== 404 && deleteResponse.status !== 410) {
        throw new Error(`Failed to delete calendar event (${deleteResponse.status})`)
      }
    }

    // 3. Mark it cancelled (service role; owner already checked above).
    const { data: updated, error: updateError } = await supabase
      .from('appointments')
      .update({ status: 'cancelled' })
      .eq('id', appointment.id)
      .eq('user_id', user.id)
      .select()
      .single()

    if (updateError) {
      throw new Error(`Database error: ${updateError.message}`)
    }

    return json({ success: true, appointment: updated }, 200)
  } catch (error: any) {
    return json({ error: error.message }, 400)
  }
})
