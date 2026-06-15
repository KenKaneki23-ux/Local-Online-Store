import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const supabaseClient = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
)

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
  } catch (e: any) {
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
    const segments = url.pathname.split('/').filter(Boolean)
    const shopsIndex = segments.indexOf('shops')
    const subRoute = shopsIndex !== -1 && segments.length > shopsIndex + 1 ? segments[shopsIndex + 1] : null

    if (req.method === 'GET') {
      const { data, error } = await supabaseClient
        .from('shops')
        .select(`
          id,
          name,
          description,
          category,
          address,
          coordinates,
          logo_url,
          is_active,
          seller_id,
          users!shops_seller_id_fkey ( id, phone )
        `)
        .eq('is_active', true)
      
      if (error) throw error

      // Map Supabase fields and fetch categories
      const shops = await Promise.all(data.map(async (shop: any) => {
        const { data: products } = await supabaseClient
          .from('products')
          .select('category')
          .eq('seller_id', shop.seller_id)
          .eq('is_available', true)

        const categories = [...new Set([
          shop.category || shop.description,
          ...(products || []).map((p: any) => p.category)
        ].filter(Boolean))]

        return {
          shopId: shop.id,
          sellerId: shop.seller_id,
          shopName: shop.name,
          address: shop.address,
          coordinates: shop.coordinates,
          phone: shop.users?.phone || '',
          rating: 4.5, // Mock rating as per original Node logic
          logoUrl: shop.logo_url || 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&q=80&w=200',
          categories,
        }
      }))

      return new Response(JSON.stringify(shops), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (req.method === 'PUT') {
      const payload = decodeTokenSafe(req.headers.get('Authorization'))
      if (!payload) {
        return new Response(JSON.stringify({ error: 'Authentication required' }), {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }
      
      const userId = payload.sub
      const role = payload.role

      if (role !== 'SELLER') {
        return new Response(JSON.stringify({ error: 'Only sellers can update shop details' }), {
          status: 403,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      if (subRoute === 'coordinates') {
        const body = await req.json()
        const { coordinates } = body
        if (!coordinates) {
          return new Response(JSON.stringify({ error: 'coordinates is required' }), {
            status: 400,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          })
        }

        const coordPattern = /^-?\d+(\.\d+)?,-?\d+(\.\d+)?$/;
        if (!coordPattern.test(coordinates.trim())) {
          return new Response(JSON.stringify({ error: 'Invalid coordinate format. Expected: latitude,longitude.' }), {
            status: 400,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          })
        }

        const { data: shop, error } = await supabaseClient
          .from('shops')
          .update({ coordinates: coordinates.trim() })
          .eq('seller_id', userId)
          .select('id, coordinates')
          .single()

        if (error) throw error

        return new Response(JSON.stringify({ message: 'Shop coordinates updated successfully', coordinates: shop.coordinates }), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      if (subRoute === 'bank-details') {
        const body = await req.json()
        const { bankName, accountNumber, accountHolderName } = body

        if (!bankName || !accountNumber || !accountHolderName) {
          return new Response(JSON.stringify({ error: 'All bank detail fields are required' }), {
            status: 400,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          })
        }

        const { data: shop, error } = await supabaseClient
          .from('shops')
          .update({
            bank_account: bankName,
            account_number: accountNumber,
            bank_holder_name: accountHolderName,
          })
          .eq('seller_id', userId)
          .select()
          .single()

        if (error) throw error

        return new Response(JSON.stringify({ message: 'Bank details saved successfully', shop }), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }
    }

    return new Response(JSON.stringify({ error: 'Method Not Allowed' }), {
      status: 405,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
