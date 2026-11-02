import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { date, time, patientName, phone, userId } = await req.json()

    if (!date || !time || !patientName || !phone || !userId) {
      throw new Error('Missing required fields')
    }

    const clientId = Deno.env.get('GOOGLE_CLIENT_ID')
    const clientSecret = Deno.env.get('GOOGLE_CLIENT_SECRET')
    const refreshToken = Deno.env.get('GOOGLE_REFRESH_TOKEN')
    const calendarId = Deno.env.get('CLINIC_CALENDAR_ID')
    const supabaseUrl = Deno.env.get('SUPABASE_URL')
    const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')

    if (!clientId || !clientSecret || !refreshToken || !calendarId || !supabaseUrl || !supabaseServiceRoleKey) {
      throw new Error('Missing server configuration')
    }

    // 1. Get Access Token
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
    const accessToken = tokenData.access_token

    // 2. Double-check availability
    const slotStartStr = `${date}T${time}:00+08:00`
    const slotStart = new Date(slotStartStr)
    const slotEnd = new Date(slotStart.getTime() + 60 * 60 * 1000)

    const freeBusyResponse = await fetch('https://www.googleapis.com/calendar/v3/freeBusy', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        timeMin: slotStart.toISOString(),
        timeMax: slotEnd.toISOString(),
        timeZone: 'Asia/Kuala_Lumpur',
        items: [{ id: calendarId }]
      }),
    })

    const freeBusyData = await freeBusyResponse.json()
    const busySlots = freeBusyData.calendars[calendarId]?.busy || []

    if (busySlots.length > 0) {
      throw new Error('Slot is no longer available')
    }

    // 3. Create Google Calendar Event with Meet link
    const eventResponse = await fetch(`https://www.googleapis.com/calendar/v3/calendars/${calendarId}/events?conferenceDataVersion=1`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        summary: `Appointment - ${patientName}`,
        start: { dateTime: slotStart.toISOString(), timeZone: 'Asia/Kuala_Lumpur' },
        end: { dateTime: slotEnd.toISOString(), timeZone: 'Asia/Kuala_Lumpur' },
        conferenceData: {
          createRequest: { requestId: `${userId}-${date}-${time}` },
        },
      }),
    })

    const eventData = await eventResponse.json()
    if (!eventData.id) {
      throw new Error('Failed to create calendar event')
    }

    const meetLink = eventData.conferenceData?.entryPoints
      ?.find((e: any) => e.entryPointType === 'video')?.uri ?? null

    // 4. Insert into Supabase appointments table
    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey)
    const { data, error } = await supabase
      .from('appointments')
      .insert({
        user_id: userId,
        date: date,
        time: `${time}:00`,
        patient_name: patientName,
        phone: phone,
        google_event_id: eventData.id,
        meet_link: meetLink,
        status: 'confirmed'
      })
      .select()
      .single()

    if (error) {
      throw new Error(`Database error: ${error.message}`)
    }

    return new Response(JSON.stringify({ success: true, eventId: eventData.id, appointment: data }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 200,
    })

  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
