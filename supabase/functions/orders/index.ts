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
  if (!authHeader) {
    console.log('[AUTH] No Authorization header provided')
    return null
  }
  if (!authHeader.startsWith('Bearer ')) {
    console.log('[AUTH] Invalid Authorization header format (missing Bearer)')
    return null
  }
  try {
    const token = authHeader.replace('Bearer ', '')
    const parts = token.split('.')
    if (parts.length < 2) {
      console.log('[AUTH] Invalid JWT format (less than 2 parts)')
      return null
    }
    
    // JWT payload is the second part
    let base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/')
    while (base64.length % 4) {
      base64 += '='
    }
    
    const payload = JSON.parse(atob(base64))
    return payload
  } catch (e) {
    console.error('[AUTH] Token decode error:', e.message)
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
    const ordersIndex = segments.indexOf('orders')
    
    // Support both /orders/:id/:action AND /orders/:action (with ID in body/elsewhere if needed)
    // For /orders/:id/:action, id is at ordersIndex + 1, action is at ordersIndex + 2
    const orderId = ordersIndex !== -1 && segments.length > ordersIndex + 1 ? segments[ordersIndex + 1] : null
    const action = ordersIndex !== -1 && segments.length > ordersIndex + 2 ? segments[ordersIndex + 2] : null

    // Robust action detection
    const isAcceptRider = segments.includes('accept-rider')
    const isAcceptSeller = segments.includes('accept-seller')
    const isPrepared = segments.includes('prepared') || segments.includes('ready')
    const isStatusUpdate = segments.includes('status')
    
    console.log(`[PATH] segments: ${JSON.stringify(segments)}, orderId: ${orderId}, action: ${action}`)
    console.log(`[ACTIONS] accept-rider: ${isAcceptRider}, accept-seller: ${isAcceptSeller}, prepared: ${isPrepared}, status: ${isStatusUpdate}`)

    // Helper to get user from token
    const payload = decodeTokenSafe(req.headers.get('Authorization'))
    if (!payload) {
      console.log('[AUTH] Rejecting request: Missing or invalid Authorization header')
      return new Response(JSON.stringify({ error: 'Invalid or missing token' }), { status: 401, headers: corsHeaders })
    }
    const { sub: userId, role } = payload
    console.log(`[REQUEST] ${req.method} ${url.pathname} | Role: ${role} | User: ${userId}`)
    console.log(`[PATH] segments: ${JSON.stringify(segments)}, ordersIndex: ${ordersIndex}, orderId: ${orderId}, action: ${action}`)

    const orderSelectQuery = '*, order_items(*, products(name)), delivery_assignments(*), customer:customer_id(full_name, phone)'

    const formatOrder = (order: any) => {
      if (!order) return null
      return {
        ...order,
        orderId: order.id,
        totalAmount: order.total_amount,
        deliveryAddress: order.delivery_address,
        createdAt: order.created_at,
        paymentStatus: order.payment_status,
        shopId: order.shop_id,
        riderId: order.rider_id,
        customerId: order.customer_id,
        items: (order.order_items || []).map((item: any) => ({
          ...item,
          orderItemId: item.id,
          productId: item.product_id,
          finalPrice: item.unit_price,
          productName: item.products?.name || item.product_name 
        })),
        customer: order.customer ? {
          name: order.customer.full_name || order.customer.name,
          phone: order.customer.phone
        } : (order.customer_profiles ? {
          name: order.customer_profiles.name,
          phone: order.customer_profiles.phone
        } : null),
        status: (order.status || '').toUpperCase(),
        assignmentId: order.delivery_assignments?.[0]?.id,
        pickupAddress: 'Store', // In a real app, this would come from the shop's address
        dropoffAddress: order.delivery_address || order.deliveryAddress
      }
    }

    if (req.method === 'POST' && !orderId) {
      // Create Order
      const body = await req.json()
      const { items, totalAmount, total_amount, deliveryAddress, delivery_address, shopId: topShopId } = body
      console.log('Placing order for user:', userId, 'Payload:', JSON.stringify(body))

      const finalTotal = totalAmount || total_amount
      const finalAddress = deliveryAddress || delivery_address

      // Extract raw ID (might be shopId or sellerId)
      const rawId = topShopId || items[0]?.shopId || items[0]?.sellerId || items[0]?.shop_id || items[0]?.seller_id
      console.log(`[ORDER_CREATE] rawId: ${rawId}, userId: ${userId}`)

      let finalShopId = rawId
      if (rawId) {
        // Check if this is a seller_id and find the actual shop_id
        const { data: shop, error: shopSearchError } = await supabaseClient
          .from('shops')
          .select('id')
          .or(`id.eq.${rawId},seller_id.eq.${rawId}`)
          .maybeSingle()
        
        if (shopSearchError) console.error('[ORDER_CREATE] Shop search error:', shopSearchError)
        
        if (shop) {
          finalShopId = shop.id
          console.log(`[ORDER_CREATE] Resolved shop ID: ${finalShopId} from raw ID: ${rawId}`)
        } else {
          console.warn(`[ORDER_CREATE] Could not resolve shop for rawId: ${rawId}. Using as is.`)
        }
      }

      console.log(`[ORDER_CREATE] Final shopId: ${finalShopId}, Total: ${finalTotal}, Address: ${finalAddress}`)

      const { data: order, error: orderError } = await supabaseClient
        .from('orders')
        .insert({
          customer_id: userId,
          status: 'pending',
          total_amount: finalTotal,
          delivery_address: finalAddress,
          shop_id: finalShopId,
          payment_status: 'pending'
        })
        .select()
        .single()

      if (orderError) {
        console.error('[ORDER_CREATE] Order insert error:', JSON.stringify(orderError))
        return new Response(JSON.stringify({ 
          error: 'Failed to create order record', 
          details: orderError.message,
          hint: 'Ensure shop_id is valid and all fields are provided',
          payload: { customer_id: userId, shop_id: finalShopId, total_amount: finalTotal }
        }), {
          status: 500,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const { error: itemsError } = await supabaseClient
        .from('order_items')
        .insert(items.map((item: any) => ({
          order_id: order.id,
          product_id: item.productId || item.product_id,
          quantity: item.quantity,
          unit_price: item.finalPrice || item.unit_price
        })))

      if (itemsError) {
        console.error('[ORDER_CREATE] Order items insert error:', itemsError)
        await supabaseClient.from('orders').delete().eq('id', order.id)
        
        return new Response(JSON.stringify({ 
          error: 'Failed to create order items', 
          details: itemsError.message,
          orderId: order.id
        }), {
          status: 500,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      // Send notification to Seller
      try {
        const { data: shop } = await supabaseClient.from('shops').select('seller_id').eq('id', finalShopId).single()
        if (shop?.seller_id) {
          await sendPushNotification(
            shop.seller_id, 
            'New Order Received!', 
            `You have a new order for $${finalTotal.toFixed(2)}`,
            { type: 'NEW_ORDER', orderId: order.id }
          )
        }
      } catch (notifyError) {
        console.error('Failed to notify seller:', notifyError)
      }

      return new Response(JSON.stringify({ 
        message: 'Order placed successfully', 
        order: formatOrder(order)
      }), {
        status: 201,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    async function sendPushNotification(userId: string, title: string, body: string, data: any = {}) {
      try {
        const { data: user, error: userError } = await supabaseClient
          .from('users')
          .select('fcm_token')
          .eq('id', userId)
          .single()

        if (userError || !user?.fcm_token) {
          console.log(`No FCM token found for user ${userId}, skipping notification`)
          return
        }

        // Priority 1: Legacy FCM API (easiest to set up)
        const serverKey = Deno.env.get('FCM_SERVER_KEY')
        if (serverKey) {
          console.log(`Sending legacy notification to ${userId}`)
          const response = await fetch('https://fcm.googleapis.com/fcm/send', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': `key=${serverKey}`,
            },
            body: JSON.stringify({
              to: user.fcm_token,
              notification: { title, body },
              data: { ...data, click_action: 'FLUTTER_NOTIFICATION_CLICK' },
            }),
          })
          const resData = await response.json()
          console.log('FCM Legacy Response:', JSON.stringify(resData))
          return
        }

        // Priority 2: FCM v1 API (requires Service Account JSON)
        const serviceAccountStr = Deno.env.get('FIREBASE_SERVICE_ACCOUNT')
        if (serviceAccountStr) {
          console.warn('FCM v1 implementation pending. Please use FCM_SERVER_KEY for now.')
        }

        console.warn('No FCM credentials (FCM_SERVER_KEY) found in environment.')
      } catch (e) {
        console.error('Error sending push notification:', e)
      }
    }

    if (req.method === 'PUT' && isAcceptSeller) {
      const { action: sellerAction } = await req.json() // 'ACCEPT' or 'REJECT'
      
      const newStatus = sellerAction === 'REJECT' ? 'seller_rejected' : 'seller_accepted'
      
      const { data: order, error } = await supabaseClient
        .from('orders')
        .update({ status: newStatus })
        .eq('id', orderId)
        .select()
        .single()

      if (error) throw error

      let responseOrder = order
      let responseMessage = `Order ${sellerAction.toLowerCase()}ed`

      if (sellerAction === 'ACCEPT') {
        // Trigger Rider Assignment logic
        // Find an online rider
        const { data: riders } = await supabaseClient
          .from('rider_profiles')
          .select('rider_id')
          .eq('is_online', true)
          .limit(1)

        if (riders && riders.length > 0) {
          const riderId = riders[0].rider_id
          console.log(`[ASSIGNMENT] Found online rider: ${riderId} for order: ${orderId}`)
          
          const { error: assignError } = await supabaseClient.from('delivery_assignments').insert({
            order_id: orderId,
            rider_id: riderId,
            status: 'assigned',
            accept_deadline: new Date(Date.now() + 20 * 1000).toISOString()
          })
          
          if (assignError) console.error('[ASSIGNMENT] Error inserting delivery_assignment:', assignError)

          const { error: orderUpdateErr } = await supabaseClient.from('orders').update({ 
            status: 'rider_assigned',
            rider_id: riderId
          }).eq('id', orderId)

          if (orderUpdateErr) console.error('[ASSIGNMENT] Error updating order rider_id:', orderUpdateErr)
          else {
            console.log(`[ASSIGNMENT] Successfully assigned order ${orderId} to rider ${riderId}`)
            const { data: assignedOrder } = await supabaseClient
              .from('orders')
              .select(orderSelectQuery)
              .eq('id', orderId)
              .single()
            responseOrder = assignedOrder ?? responseOrder
            responseMessage = 'Order accepted and rider assigned'
          }

          // Notify Rider
          await sendPushNotification(
            riderId,
            'New Delivery Assignment',
            'You have a new delivery request. Accept it within 20 seconds!',
            { type: 'NEW_ORDER_ASSIGNMENT', orderId }
          )
        } else {
          console.log(`[ASSIGNMENT] No online riders found for order: ${orderId}`)
          responseMessage = 'Order accepted, but no rider is currently available'
        }
      }

      return new Response(JSON.stringify({ message: responseMessage, order: formatOrder(responseOrder) }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (req.method === 'PUT' && isPrepared) {
      const { data: order, error } = await supabaseClient
        .from('orders')
        .update({ status: 'ready' })
        .eq('id', orderId)
        .select()
        .single()

      if (error) throw error

      return new Response(JSON.stringify({ message: 'Order marked as prepared', order: formatOrder(order) }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    if (req.method === 'PUT' && (isAcceptRider || isStatusUpdate)) {
      const body = await req.json()
      const riderStatus = body.status
      console.log(`[RIDER_ACTION] Rider ${userId} action: ${riderStatus} for order ${orderId}`)
      
      if (riderStatus === 'ACCEPTED' || riderStatus === 'REJECTED') {
        // Update delivery_assignments table
        const { error: assignmentError } = await supabaseClient
          .from('delivery_assignments')
          .update({ 
            status: riderStatus === 'ACCEPTED' ? 'accepted' : 'cancelled',
            accepted_at: riderStatus === 'ACCEPTED' ? new Date().toISOString() : null,
            cancelled_at: riderStatus === 'REJECTED' ? new Date().toISOString() : null,
            cancel_reason: riderStatus === 'REJECTED' ? 'Rider rejected or timed out' : null
          })
          .eq('order_id', orderId)
          .eq('rider_id', userId)

        if (assignmentError) {
          console.error('[RIDER_ACTION] Error updating delivery_assignments:', assignmentError)
        } else {
          console.log('[RIDER_ACTION] Successfully updated delivery_assignments')
        }

        // Update orders table
        const updateData: any = { 
          status: riderStatus === 'ACCEPTED' ? 'accepted' : 'seller_accepted' 
        }
        if (riderStatus === 'REJECTED') {
          updateData.rider_id = null // Clear rider if rejected
        }

        const { data: updatedOrder, error: orderUpdateError } = await supabaseClient
          .from('orders')
          .update(updateData)
          .eq('id', orderId)
          .select()
          .single()

        if (orderUpdateError) {
          console.error('[RIDER_ACTION] Error updating order status:', orderUpdateError)
          throw orderUpdateError
        }

        console.log(`[RIDER_ACTION] Successfully updated order ${orderId} to ${updateData.status}`)

        return new Response(JSON.stringify({ 
          message: `Order ${riderStatus.toLowerCase()}`, 
          order: formatOrder(updatedOrder) 
        }), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const statusMap: Record<string, string> = {
        'PICKED_UP': 'picked',
        'DELIVERED': 'delivered'
      }

      if (statusMap[riderStatus]) {
        const assignmentUpdate: any = { status: statusMap[riderStatus] }
        if (riderStatus === 'PICKED_UP') {
          assignmentUpdate.picked_at = new Date().toISOString()
        } else if (riderStatus === 'DELIVERED') {
          assignmentUpdate.delivered_at = new Date().toISOString()
        }

        const { error: assignmentError } = await supabaseClient
          .from('delivery_assignments')
          .update(assignmentUpdate)
          .eq('order_id', orderId)
          .eq('rider_id', userId)

        if (assignmentError) {
          console.error('[RIDER_STATUS] Error updating delivery_assignments:', assignmentError)
        }

        const { data: order, error } = await supabaseClient
          .from('orders')
          .update({ status: statusMap[riderStatus] })
          .eq('id', orderId)
          .select()
          .single()

        if (error) throw error

        return new Response(JSON.stringify({ message: `Order ${statusMap[riderStatus]}`, order: formatOrder(order) }), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }
    }

    if (req.method === 'GET') {
      const isSingleOrder = orderId && orderId.length > 20 
      
      if (isSingleOrder) {
        const { data: order, error } = await supabaseClient
          .from('orders')
          .select(orderSelectQuery)
          .eq('id', orderId)
          .single()
        
        if (error) throw error
        return new Response(JSON.stringify(formatOrder(order)), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      let query = supabaseClient.from('orders').select(orderSelectQuery)
      
      if (role === 'CUSTOMER') {
        query = query.eq('customer_id', userId)
      } else if (role === 'SELLER') {
        const { data: shop } = await supabaseClient.from('shops').select('id').eq('seller_id', userId).single()
        if (shop) {
          query = query.eq('shop_id', shop.id)
        } else {
          return new Response(JSON.stringify([]), { headers: corsHeaders })
        }
      } else if (role === 'RIDER') {
        console.log('Fetching orders for rider:', userId)
        query = query.eq('rider_id', userId)
      }

      const { data: orders, error } = await query.order('created_at', { ascending: false })
      if (error) {
        console.error('Error fetching orders:', error)
        throw error
      }

      console.log(`Found ${orders?.length || 0} orders for role ${role}`)
      return new Response(JSON.stringify(orders.map(formatOrder)), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      })
    }

    return new Response(JSON.stringify({ 
      error: 'Not Found', 
      debug: { method: req.method, segments, orderId, isAcceptRider, isAcceptSeller, isPrepared, isStatusUpdate } 
    }), {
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
