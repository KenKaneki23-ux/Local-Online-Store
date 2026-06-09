import { serve } from "https://deno.land/std@0.168.0/http/server.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

function decodeTokenSafe(authHeader: string | null) {
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null
  try {
    const token = authHeader.replace('Bearer ', '')
    const parts = token.split('.')
    if (parts.length < 2) return null
    
    // Add padding if necessary for atob
    let base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/')
    while (base64.length % 4) {
      base64 += '='
    }
    
    const payload = JSON.parse(atob(base64))
    return payload
  } catch (e) {
    console.error('Token decode error:', e.message)
    return null
  }
}

const GOOGLE_MAPS_API_KEY = Deno.env.get('GOOGLE_MAPS_API_KEY') ?? 'AIzaSyDIYQGGC76c29GRg7eBbCxPcvzjeb78GUE'

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const payload = decodeTokenSafe(req.headers.get('Authorization'))
    if (!payload) {
      return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
    }

    const url = new URL(req.url)
    const origin = url.searchParams.get('origin')
    const destination = url.searchParams.get('destination')

    if (!origin || !destination) {
      return new Response(JSON.stringify({ error: 'Both origin and destination coordinates are required' }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    const [originLat, originLng] = origin.split(',')
    const [destLat, destLng] = destination.split(',')

    // Call OSRM public API (longitude,latitude format)
    const osrmUrl = `http://router.project-osrm.org/route/v1/driving/${originLng},${originLat};${destLng},${destLat}?overview=full&geometries=polyline`
    const osrmRes = await fetch(osrmUrl)
    const data = await osrmRes.json()

    if (data.code !== 'Ok' || !data.routes || data.routes.length === 0) {
      console.error('OSRM API error:', data.code, data.message)
      return new Response(JSON.stringify({ error: data.message || `Routing API returned status: ${data.code}` }), {
        status: 502,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    const route = data.routes[0]
    
    const responsePayload = {
      distance: route.distance, // in meters
      duration: route.duration, // in seconds
      polyline: route.geometry, // encoded polyline string
    }

    return new Response(JSON.stringify(responsePayload), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
