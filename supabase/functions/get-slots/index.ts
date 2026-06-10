import { serve } from "https://deno.land/std@0.177.0/http/server.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  let debugInfo: any = { url: req.url, method: req.method, body: null, extractedDate: null, rawBody: null };
  try {
    let date: string | null = null;
    
    if (req.method === 'POST') {
      try {
        const text = await req.text();
        debugInfo.rawBody = text;
        const body = JSON.parse(text);
        debugInfo.body = body;
        date = body.date;
      } catch (e: any) {
        // body might be empty
      }
    }
    
    if (!date) {
      const url = new URL(req.url)
      date = url.searchParams.get('date')
    }
    debugInfo.extractedDate = date;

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
    return new Response(JSON.stringify({ error: error.message, debugInfo }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
