import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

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

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const supabaseClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    )

    const payload = decodeTokenSafe(req.headers.get('Authorization'))
    if (!payload) {
      console.log('[AUTH] Rejecting request: Missing or invalid Authorization header')
      return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
    }
    const { sub: userId } = payload

    const url = new URL(req.url)
    const segments = url.pathname.split('/').filter(Boolean)
    const funcIdx = segments.indexOf('addresses')
    const addressId = funcIdx !== -1 && segments.length > funcIdx + 1 ? segments[funcIdx + 1] : null

    const formatAddress = (addr: any) => {
      if (!addr) return null

      let street = ''
      let city = ''
      let state = ''
      let pincode = ''

      // Attempt to parse the address column as JSON (which stores the structured fields)
      if (addr.address && addr.address.startsWith('{')) {
        try {
          const parsed = JSON.parse(addr.address)
          street = parsed.street || ''
          city = parsed.city || ''
          state = parsed.state || ''
          pincode = parsed.pincode || ''
        } catch (_) {
          street = addr.address
        }
      } else {
        street = addr.address || ''
      }

      let coordinates = null
      if (addr.location) {
        try {
          const geo = typeof addr.location === 'string'
            ? JSON.parse(addr.location)
            : addr.location
          if (geo?.coordinates?.length === 2) {
            const [lng, lat] = geo.coordinates
            coordinates = `${lat},${lng}`
          }
        } catch (_) {
          // ignore
        }
      }

      return {
        addressId: addr.id,
        customerId: addr.customer_id,
        label: addr.label,
        street,
        city,
        state,
        pincode,
        coordinates,
        createdAt: addr.created_at
      }
    }

    // GET /addresses
    if (req.method === 'GET') {
      const { data: addresses, error } = await supabaseClient
        .from('customer_addresses')
        .select('*')
        .eq('customer_id', userId)
        .order('created_at', { ascending: false })

      if (error) throw error

      const formatted = (addresses || []).map(formatAddress)
      return new Response(JSON.stringify(formatted), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    // POST /addresses
    if (req.method === 'POST') {
      const body = await req.json()
      const { street, city, state, pincode, label, isDefault } = body

      if (!street || !city || !state || !pincode) {
        return new Response(JSON.stringify({ error: 'All fields (street, city, state, pincode) are required' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      // Serialize structured address fields as JSON to store in the 'address' column
      const addressJsonStr = JSON.stringify({ street, city, state, pincode })
      const fullAddressText = `${street}, ${city}, ${state} - ${pincode}`

      let lat: number | null = null
      let lng: number | null = null

      // Geocode the address using Google Geocoding API
      try {
        const GOOGLE_MAPS_API_KEY = Deno.env.get('GOOGLE_MAPS_API_KEY') ?? 'AIzaSyDIYQGGC76c29GRg7eBbCxPcvzjeb78GUE'
        const geocodeRes = await fetch(`https://maps.googleapis.com/maps/api/geocode/json?address=${encodeURIComponent(fullAddressText)}&key=${GOOGLE_MAPS_API_KEY}`)
        const geocodeData = await geocodeRes.json()
        if (geocodeData.status === 'OK' && geocodeData.results?.[0]?.geometry?.location) {
          const loc = geocodeData.results[0].geometry.location
          lat = loc.lat
          lng = loc.lng
          console.log(`[ADDRESS_CREATE] Geocoded saved address to: ${lat},${lng}`)
        } else {
          console.warn(`[ADDRESS_CREATE] Geocoding failed: ${geocodeData.status}`)
        }
      } catch (err) {
        console.error('[ADDRESS_CREATE] Geocoding exception:', err)
      }

      const insertData: any = {
        customer_id: userId,
        address: addressJsonStr,
        label: label || 'Home',
        is_default: isDefault || false
      }

      if (lat !== null && lng !== null && !isNaN(lat) && !isNaN(lng)) {
        insertData.location = `POINT(${lng} ${lat})`
      }

      const { data: addressRow, error } = await supabaseClient
        .from('customer_addresses')
        .insert(insertData)
        .select()
        .single()

      if (error) throw error

      return new Response(JSON.stringify(formatAddress(addressRow)), {
        status: 201,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    // DELETE /addresses/:id
    if (req.method === 'DELETE' && addressId) {
      // Verify ownership first
      const { data: existing, error: findError } = await supabaseClient
        .from('customer_addresses')
        .select('id, customer_id')
        .eq('id', addressId)
        .maybeSingle()

      if (findError) throw findError
      if (!existing || existing.customer_id !== userId) {
        return new Response(JSON.stringify({ error: 'Address not found or unauthorized' }), {
          status: 404,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const { error: deleteError } = await supabaseClient
        .from('customer_addresses')
        .delete()
        .eq('id', addressId)

      if (deleteError) throw deleteError

      return new Response(JSON.stringify({ message: 'Address deleted successfully' }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    return new Response(JSON.stringify({ error: 'Not Found' }), {
      status: 404,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  } catch (error: any) {
    console.error('Error handling addresses request:', error)
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
