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
    const segments = url.pathname.split('/').filter(Boolean)
    // For URL like /products/shop/:id, segments are ["products", "shop", ":id"]
    const sellerId = segments[1] === 'shop' ? segments[2] : null
    const productId = segments[0] === 'products' && segments[1] !== 'shop' ? segments[1] : null

    if (req.method === 'GET' && sellerId) {
      let queryId = sellerId
      let responseShopId = sellerId
      
      // If the ID provided is a Shop ID, find the corresponding User ID
      const { data: shop } = await supabaseClient
        .from('shops')
        .select('seller_id')
        .eq('id', sellerId)
        .single()
      
      if (shop) {
        queryId = shop.seller_id
      } else {
        const { data: sellerShop } = await supabaseClient
          .from('shops')
          .select('id')
          .eq('seller_id', sellerId)
          .single()
        if (sellerShop) {
          responseShopId = sellerShop.id
        }
      }

      const { data, error } = await supabaseClient
        .from('products')
        .select('*')
        .or(`seller_id.eq.${queryId},seller_id.eq.${sellerId}`)
        .eq('is_available', true)
      
      if (error) throw error

      const products = data.map(product => ({
        productId: product.id,
        sellerId: product.seller_id,
        shopId: responseShopId,
        name: product.name,
        description: product.description,
        price: product.price,
        category: product.category,
        isAvailable: product.is_available,
        imageUrl: product.image_url || 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&q=80&w=200'
      }))

      return new Response(JSON.stringify(products), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    const payload = decodeTokenSafe(req.headers.get('Authorization'))
    const userId = payload?.sub || ''

    if (req.method === 'POST') {
      const body = await req.json()
      const { name, description, price, category, isAvailable } = body
      
      // Use userId from token if available, otherwise fallback to body.sellerId
      const finalSellerId = userId || body.sellerId

      if (!finalSellerId) {
        return new Response(JSON.stringify({ error: 'Authentication required' }), {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const { data, error } = await supabaseClient
        .from('products')
        .insert({
          name,
          description,
          price: parseFloat(price),
          category,
          is_available: isAvailable !== undefined ? isAvailable : true,
          seller_id: finalSellerId
        })
        .select()
        .single()

      if (error) {
        console.error('Insert error:', error)
        throw error
      }

      const mappedProduct = {
        productId: data.id,
        sellerId: data.seller_id,
        name: data.name,
        description: data.description,
        price: data.price,
        category: data.category,
        isAvailable: data.is_available
      }

      return new Response(JSON.stringify({ message: 'Product created successfully', product: mappedProduct }), {
        status: 201,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (req.method === 'PUT' && productId) {
      const body = await req.json()
      const { name, description, price, category, isAvailable, imageUrl } = body

      const updateData: any = {}
      if (name !== undefined) updateData.name = name
      if (description !== undefined) updateData.description = description
      if (price !== undefined) updateData.price = parseFloat(price)
      if (category !== undefined) updateData.category = category
      if (isAvailable !== undefined) updateData.is_available = isAvailable
      if (imageUrl !== undefined) updateData.image_url = imageUrl

      const { data, error } = await supabaseClient
        .from('products')
        .update(updateData)
        .eq('id', productId)
        .select()
        .single()

      if (error) {
        console.error('Update error:', error)
        throw error
      }

      const mappedProduct = {
        productId: data.id,
        sellerId: data.seller_id,
        name: data.name,
        description: data.description,
        price: data.price,
        category: data.category,
        isAvailable: data.is_available,
        imageUrl: data.image_url
      }

      return new Response(JSON.stringify({ message: 'Product updated successfully', product: mappedProduct }), {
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
