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

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    if (req.method === 'GET') {
      const { data, error } = await supabaseClient
        .from('shops')
        .select('*')
        .eq('is_active', true)
      
      if (error) throw error

      // Map Supabase fields to the names the app expects if necessary
      const shops = data.map(shop => ({
        shopId: shop.id,
        sellerId: shop.seller_id,
        shopName: shop.name,
        address: shop.address,
        phone: shop.phone || '',
        rating: 4.5, // Mock rating as per original Node logic
      }))

      return new Response(JSON.stringify(shops), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    // Update logic omitted for brevity, but can be added similarly
    return new Response(JSON.stringify({ error: 'Method Not Allowed' }), {
      status: 405,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
