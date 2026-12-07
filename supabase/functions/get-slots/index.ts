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

  // Only signed-in users. "Verify JWT" also lets the anon key through (it is
  // a valid JWT), so check that the token belongs to a real user.
  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')
  if (!supabaseUrl || !supabaseAnonKey) {
    return new Response(JSON.stringify({ error: 'Missing server configuration' }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 500,
    })
  }
  const jwt = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data: { user } } = jwt
    ? await createClient(supabaseUrl, supabaseAnonKey).auth.getUser(jwt)
    : { data: { user: null } }
  if (!user) {
    return new Response(JSON.stringify({ error: 'Not signed in' }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 401,
    })
  }

  try {
    let date: string | null = null;
    
    if (req.method === 'POST') {
      try {
        const body = await req.json();
        date = body.date;
      } catch (e: any) {
        // body might be empty
      }
    }
    
    if (!date) {
      const url = new URL(req.url)
      date = url.searchParams.get('date')
    }

    if (!date) {
      throw new Error('Date parameter is required (YYYY-MM-DD)')
    }

    const clientId = Deno.env.get('GOOGLE_CLIENT_ID')
    const clientSecret = Deno.env.get('GOOGLE_CLIENT_SECRET')
    const refreshToken = Deno.env.get('GOOGLE_REFRESH_TOKEN')
    const calendarId = Deno.env.get('CLINIC_CALENDAR_ID')

    if (!clientId || !clientSecret || !refreshToken || !calendarId) {
      throw new Error('Missing Google Calendar configuration')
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
      console.error('get-slots: token refresh failed', tokenResponse.status, tokenData.error, tokenData.error_description)
      throw new Error('Failed to get Google access token')
    }

    const accessToken = tokenData.access_token

    // 2. Query FreeBusy API
    const timeMinStr = `${date}T09:00:00+08:00`;
    const timeMaxStr = `${date}T17:00:00+08:00`;
    let timeMin: string, timeMax: string;
    try {
      timeMin = new Date(timeMinStr).toISOString();
      timeMax = new Date(timeMaxStr).toISOString();
    } catch (err: any) {
      throw new Error(`Invalid time value for ${timeMinStr}`);
    }

    const freeBusyResponse = await fetch('https://www.googleapis.com/calendar/v3/freeBusy', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        timeMin,
        timeMax,
        timeZone: 'Asia/Kuala_Lumpur',
        items: [{ id: calendarId }]
      }),
    })

    const freeBusyData = await freeBusyResponse.json()
    if (!freeBusyResponse.ok) console.error('get-slots: freeBusy failed', freeBusyResponse.status, freeBusyData.error?.status, freeBusyData.error?.message)
    const busySlots = freeBusyData.calendars[calendarId]?.busy || []

    // 3. Generate hourly slots and filter
    const allSlots = ['09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00']
    const availableSlots = allSlots.filter(slot => {
      const slotStart = new Date(`${date}T${slot}:00+08:00`).getTime()
      const slotEnd = slotStart + 60 * 60 * 1000 // 1 hour

      return !busySlots.some((busy: any) => {
        const busyStart = new Date(busy.start).getTime()
        const busyEnd = new Date(busy.end).getTime()
        return (slotStart < busyEnd && slotEnd > busyStart)
      })
    })

    return new Response(JSON.stringify({ available: availableSlots }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 200,
    })

  } catch (error: any) {
    console.error('get-slots: 400', error?.message)
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
