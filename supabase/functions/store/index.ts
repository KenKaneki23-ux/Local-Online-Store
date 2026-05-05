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

    const url = new URL(req.url)
    const path = url.pathname.split('/').pop()

    if (path === 'products' && req.method === 'GET') {
      const shopId = url.searchParams.get('shopId')
      let query = supabaseClient.from('products').select('*')
      if (shopId) query = query.eq('shop_id', shopId)
      
      const { data, error } = await query
      if (error) throw error
      return new Response(JSON.stringify(data), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } })
    }

    if (path === 'shops' && req.method === 'GET') {
      const { data, error } = await supabaseClient.from('shops').select('*')
      if (error) throw error
      return new Response(JSON.stringify(data), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } })
    }

    // Cart Logic (Needs Auth)
    const payload = decodeTokenSafe(req.headers.get('Authorization'))
    if (payload) {
      const userId = payload.sub

      if (path === 'cart' && req.method === 'POST') {
        const { productId, quantity } = await req.json()
        
        // 1. Get or Create Cart
        let { data: cart } = await supabaseClient.from('carts').select('id').eq('customer_id', userId).single()
        if (!cart) {
          const { data: newCart, error: cartError } = await supabaseClient.from('carts').insert({ customer_id: userId }).select().single()
          if (cartError) throw cartError
          cart = newCart
        }

        // 2. Add Item
        const { error: itemError } = await supabaseClient.from('cart_items').upsert({
          cart_id: cart.id,
          product_id: productId,
          quantity: quantity
        })
        if (itemError) throw itemError

        return new Response(JSON.stringify({ message: 'Cart updated' }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } })
      }

      if (path === 'cart' && req.method === 'GET') {
        const { data, error } = await supabaseClient
          .from('carts')
          .select('*, cart_items(*, products(*))')
          .eq('customer_id', userId)
          .single()
        if (error && error.code !== 'PGRST116') throw error // Ignore "not found"
        return new Response(JSON.stringify(data || { items: [] }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } })
      }
    }

    return new Response(JSON.stringify({ error: 'Not Found or Unauthorized' }), {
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
