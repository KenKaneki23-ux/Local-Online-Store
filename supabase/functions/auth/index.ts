import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"
import bcrypt from "https://esm.sh/bcryptjs@2.4.3"
import { create } from "https://deno.land/x/djwt@v2.8/mod.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const supabaseClient = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
)

async function generateToken(user: any) {
  const jwtSecret = Deno.env.get('JWT_SECRET') ?? 'your_very_secret_key_here_12345'
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(jwtSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  )
  return await create(
    { alg: "HS256", typ: "JWT" },
    { 
      email: user.email, 
      role: user.role.toUpperCase(), 
      sub: user.id, 
      exp: Math.floor(Date.now() / 1000) + (7 * 24 * 60 * 60) 
    }, 
    key
  )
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
    const url = new URL(req.url)
    const path = url.pathname.split('/').pop()

    if (path === 'signup') {
      const { email, password, role, full_name, name, phone, shopName, address, coordinates, category } = await req.json()

      if (!email || !password || !role) {
        return new Response(JSON.stringify({ error: 'Email, password and role are required' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const { data: existingUser } = await supabaseClient
        .from('users')
        .select('id')
        .eq('email', email)
        .single()

      if (existingUser) {
        return new Response(JSON.stringify({ error: 'User already exists' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const salt = await bcrypt.genSalt(10)
      const passwordHash = await bcrypt.hash(password, salt)

      const { data: newUser, error: userError } = await supabaseClient
        .from('users')
        .insert({
          email,
          password_hash: passwordHash,
          role: role.toLowerCase(),
          full_name: full_name || name || shopName || 'New User',
          phone: phone || '',
        })
        .select()
        .single()

      if (userError) throw userError

      if (role === 'SELLER') {
        await supabaseClient.from('shops').insert({
          seller_id: newUser.id,
          name: shopName || 'My Shop',
          address: address || '',
          coordinates: coordinates || null,
          category: category || null,
          description: category || null,
        })
      } else if (role === 'RIDER') {
        await supabaseClient.from('rider_profiles').insert({
          rider_id: newUser.id,
          is_online: false,
        })
      }

      const token = await generateToken(newUser)

      let responseProfile = { ...newUser, name: newUser.full_name }
      if (role === 'SELLER') {
        const { data: shop } = await supabaseClient.from('shops').select('*').eq('seller_id', newUser.id).single()
        responseProfile = { 
          ...responseProfile, 
          sellerId: shop?.id, 
          shopId: shop?.id,
          shopName: shop?.name,
          address: shop?.address,
          coordinates: shop?.coordinates,
          bankName: shop?.bank_account,
          accountNumber: shop?.account_number,
          accountHolderName: shop?.bank_holder_name,
          category: shop?.description
        }
      } else if (role === 'RIDER') {
        const { data: rider } = await supabaseClient.from('rider_profiles').select('id').eq('rider_id', newUser.id).single()
        responseProfile = { ...responseProfile, riderId: rider?.id }
      }

      return new Response(JSON.stringify({
        message: 'User created successfully',
        token,
        profile: responseProfile,
        role: role.toUpperCase()
      }), {
        status: 201,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (path === 'login') {
      const { email, password } = await req.json()

      const { data: user, error } = await supabaseClient
        .from('users')
        .select('*')
        .eq('email', email)
        .single()

      if (error || !user) {
        return new Response(JSON.stringify({ error: 'Invalid email or password' }), {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const isPasswordValid = await bcrypt.compare(password, user.password_hash)
      if (!isPasswordValid) {
        return new Response(JSON.stringify({ error: 'Invalid email or password' }), {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const token = await generateToken(user)

      const { password_hash: _, ...profile } = user
      let responseProfile = { ...profile, name: profile.full_name }
      if (user.role.toUpperCase() === 'SELLER') {
        const { data: shop } = await supabaseClient.from('shops').select('*').eq('seller_id', user.id).single()
        if (shop) {
          responseProfile.sellerId = shop.id
          responseProfile.shopId = shop.id
          responseProfile.shopName = shop.name
          responseProfile.address = shop.address
          responseProfile.coordinates = shop.coordinates
          responseProfile.bankName = shop.bank_account
          responseProfile.accountNumber = shop.account_number
          responseProfile.accountHolderName = shop.bank_holder_name
          responseProfile.category = shop.description
        }
      } else if (user.role.toUpperCase() === 'RIDER') {
        const { data: rider } = await supabaseClient.from('rider_profiles').select('id').eq('rider_id', user.id).single()
        responseProfile.riderId = rider?.id
      }

      return new Response(JSON.stringify({
        message: 'Login successful',
        token,
        profile: responseProfile,
        role: user.role.toUpperCase()
      }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (path === 'me') {
      const payload = decodeTokenSafe(req.headers.get('Authorization'))
      if (!payload) {
        return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
      }
      const userId = payload.sub

      const { data: user, error } = await supabaseClient
        .from('users')
        .select('*')
        .eq('id', userId)
        .single()

      if (error || !user) {
        return new Response(JSON.stringify({ error: 'User not found' }), { status: 404, headers: corsHeaders })
      }

      const { password_hash: _, ...profile } = user
      let responseProfile = { ...profile, name: profile.full_name }
      if (user.role.toUpperCase() === 'SELLER') {
        const { data: shop } = await supabaseClient.from('shops').select('*').eq('seller_id', user.id).single()
        if (shop) {
          responseProfile.sellerId = shop.id
          responseProfile.shopId = shop.id
          responseProfile.shopName = shop.name
          responseProfile.address = shop.address
          responseProfile.coordinates = shop.coordinates
          responseProfile.bankName = shop.bank_account
          responseProfile.accountNumber = shop.account_number
          responseProfile.accountHolderName = shop.bank_holder_name
          responseProfile.category = shop.description
        }
      } else if (user.role.toUpperCase() === 'RIDER') {
        const { data: rider } = await supabaseClient.from('rider_profiles').select('*').eq('rider_id', user.id).single()
        responseProfile = { 
          ...responseProfile, 
          ...rider, 
          riderId: rider?.id,
          isOnline: rider?.is_online,
          currentLocation: rider?.current_location,
          lastActive: rider?.last_active
        }
      }

      return new Response(JSON.stringify({ role: user.role.toUpperCase(), profile: responseProfile }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (path === 'status') {
      const payload = decodeTokenSafe(req.headers.get('Authorization'))
      if (!payload) {
        return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
      }
      const userId = payload.sub
      
      const body = await req.json()
      const { isOnline, currentLocation } = body

      let geoPoint = null
      if (currentLocation && typeof currentLocation === 'string') {
        const [lat, lng] = currentLocation.split(',').map(n => parseFloat(n.trim()))
        if (!isNaN(lat) && !isNaN(lng)) {
          geoPoint = `POINT(${lng} ${lat})` // WKT format: POINT(lng lat)
        }
      }

      const { data, error } = await supabaseClient
        .from('rider_profiles')
        .update({ 
          is_online: isOnline,
          current_location: geoPoint,
          last_active: new Date().toISOString()
        })
        .eq('rider_id', userId)
        .select()
        .single()

      if (error) throw error

      return new Response(JSON.stringify({ message: 'Status updated', profile: data }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (path === 'fcm-token') {
      const payload = decodeTokenSafe(req.headers.get('Authorization'))
      if (!payload) {
        return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
      }
      const userId = payload.sub
      
      const { token } = await req.json()
      if (!token) {
        return new Response(JSON.stringify({ error: 'Token is required' }), { status: 400, headers: corsHeaders })
      }

      const { error } = await supabaseClient
        .from('users')
        .update({ fcm_token: token })
        .eq('id', userId)

      if (error) throw error

      return new Response(JSON.stringify({ message: 'FCM token updated successfully' }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    return new Response(JSON.stringify({ error: 'Not Found' }), {
      status: 404,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
