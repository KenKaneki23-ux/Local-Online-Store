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
  } catch (e: any) {
    console.error('[AUTH] Token decode error:', e.message)
    return null
  }
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const url = new URL(req.url)
    const segments = url.pathname.split('/').filter(Boolean)
    const ordersIndex = segments.indexOf('orders')
    
    // Support both /orders/:id/:action AND /orders/:action (with ID in body/elsewhere if needed)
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

    const orderSelectQuery = '*, order_items(*, products(name)), delivery_assignments(*, users!delivery_assignments_rider_id_fkey(full_name, phone)), customer:customer_id(full_name, phone), shops(id, name, coordinates)'

    const formatOrder = (order: any) => {
      if (!order) return null

      let deliveryCoordinates = null
      if (order.delivery_location) {
        try {
          if (typeof order.delivery_location === 'string' && order.delivery_location.startsWith('POINT')) {
            const match = order.delivery_location.match(/POINT\(([-\d.]+)\s+([-\d.]+)\)/)
            if (match) {
              const lng = parseFloat(match[1])
              const lat = parseFloat(match[2])
              deliveryCoordinates = `${lat},${lng}`
            }
          } else {
            const geo = typeof order.delivery_location === 'string'
              ? JSON.parse(order.delivery_location)
              : order.delivery_location
            if (geo?.coordinates?.length === 2) {
              const [lng, lat] = geo.coordinates
              deliveryCoordinates = `${lat},${lng}`
            }
          }
        } catch (e) {
          console.error('[ORDER] Error parsing delivery_location:', e)
        }
      }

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
        assignment: order.delivery_assignments?.[0] ? {
          id: order.delivery_assignments[0].id,
          status: order.delivery_assignments[0].status,
          rider: order.delivery_assignments[0].users ? {
            name: order.delivery_assignments[0].users.full_name || order.delivery_assignments[0].users.name,
            phone: order.delivery_assignments[0].users.phone
          } : null
        } : null,
        shopName: order.shops?.name || null,
        shopCoordinates: order.shops?.coordinates || null,
        deliveryCoordinates: deliveryCoordinates,
        pickupAddress: 'Store',
        dropoffAddress: order.delivery_address || order.deliveryAddress
      }
    }

    if (req.method === 'POST' && !orderId) {
      // Create Order
      const body = await req.json()
      const { items, totalAmount, total_amount, deliveryAddress, delivery_address, shopId: topShopId, deliveryCoordinates } = body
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

      console.log(`[ORDER_CREATE] Final shopId: ${finalShopId}, Total: ${finalTotal}, Address: ${finalAddress}, Coordinates: ${deliveryCoordinates}`)

      const orderInsertData: any = {
        customer_id: userId,
        status: 'pending',
        total_amount: finalTotal,
        delivery_address: finalAddress,
        shop_id: finalShopId,
        payment_status: 'pending'
      }

      let lat: number | null = null
      let lng: number | null = null

      if (deliveryCoordinates) {
        const parts = deliveryCoordinates.split(',')
        if (parts.length === 2) {
          lat = parseFloat(parts[0])
          lng = parseFloat(parts[1])
        }
      }

      // Fallback: Geocode the address using Google Geocoding API if coordinates are missing
      if ((lat === null || lng === null || isNaN(lat) || isNaN(lng)) && finalAddress) {
        try {
          const GOOGLE_MAPS_API_KEY = Deno.env.get('GOOGLE_MAPS_API_KEY') ?? 'AIzaSyDIYQGGC76c29GRg7eBbCxPcvzjeb78GUE'
          const geocodeRes = await fetch(`https://maps.googleapis.com/maps/api/geocode/json?address=${encodeURIComponent(finalAddress)}&key=${GOOGLE_MAPS_API_KEY}`)
          const geocodeData = await geocodeRes.json()
          if (geocodeData.status === 'OK' && geocodeData.results?.[0]?.geometry?.location) {
            const loc = geocodeData.results[0].geometry.location
            lat = loc.lat
            lng = loc.lng
            console.log(`[ORDER_CREATE] Geocoded customer address "${finalAddress}" to: ${lat},${lng}`)
          } else {
            console.warn(`[ORDER_CREATE] Geocoding failed: ${geocodeData.status}`)
          }
        } catch (err) {
          console.error('[ORDER_CREATE] Geocoding exception:', err)
        }
      }

      if (lat !== null && lng !== null && !isNaN(lat) && !isNaN(lng)) {
        orderInsertData.delivery_location = `POINT(${lng} ${lat})`
      }

      const { data: order, error: orderError } = await supabaseClient
        .from('orders')
        .insert(orderInsertData)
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

    async function assignRider(orderId: string) {
      console.log(`[ASSIGNMENT] Triggering rider assignment for order: ${orderId}`)
      const { data: onlineRiders } = await supabaseClient
        .from('rider_profiles')
        .select('rider_id')
        .eq('is_online', true)

      let selectedRiderId = null;

      if (onlineRiders && onlineRiders.length > 0) {
        // Find the first online rider who has NO active assignments
        for (const rider of onlineRiders) {
          const { data: activeAssignments } = await supabaseClient
            .from('delivery_assignments')
            .select('id')
            .eq('rider_id', rider.rider_id)
            .in('status', ['assigned', 'accepted', 'picked', 'in_transit'])
            .limit(1)
            
          if (!activeAssignments || activeAssignments.length === 0) {
            selectedRiderId = rider.rider_id;
            break;
          }
        }
      }

      if (selectedRiderId) {
        console.log(`[ASSIGNMENT] Found available online rider: ${selectedRiderId} for order: ${orderId}`)
        
        const { error: assignError } = await supabaseClient.from('delivery_assignments').insert({
          order_id: orderId,
          rider_id: selectedRiderId,
          status: 'assigned',
          accept_deadline: new Date(Date.now() + 20 * 1000).toISOString()
        })
        
        if (assignError) console.error('[ASSIGNMENT] Error inserting delivery_assignment:', assignError)

        const { error: orderUpdateErr } = await supabaseClient.from('orders').update({ 
          rider_id: selectedRiderId
        }).eq('id', orderId)
        
        if (orderUpdateErr) console.error('[ASSIGNMENT] Error updating order rider_id:', orderUpdateErr)
        else {
          console.log(`[ASSIGNMENT] Successfully assigned order ${orderId} to rider ${selectedRiderId}`)
        }

        await sendPushNotification(
          selectedRiderId,
          'New Delivery Assignment',
          'You have a new delivery request. Accept it within 20 seconds!',
          { type: 'NEW_ORDER_ASSIGNMENT', orderId }
        )
      } else {
        // Leave status as accepted, just log that no rider is available right now
        console.log(`[ASSIGNMENT] Order ${orderId} remains accepted, but no available rider found right now.`)
      }
    }

    if (req.method === 'PUT' && isAcceptSeller) {
      const { action: sellerAction } = await req.json() // 'ACCEPT' or 'REJECT'
      
      const newStatus = sellerAction === 'REJECT' ? 'rejected' : 'accepted'
      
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
        await assignRider(orderId!)
        
        const { data: assignedOrder } = await supabaseClient
          .from('orders')
          .select(orderSelectQuery)
          .eq('id', orderId)
          .single()
        responseOrder = assignedOrder ?? responseOrder
        responseMessage = 'Order accepted and rider assignment triggered'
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

        const updateData: any = {}
        if (riderStatus === 'REJECTED') {
          updateData.rider_id = null // Clear rider if rejected
        }

        let updatedOrder = null;
        if (Object.keys(updateData).length > 0) {
          const { data, error: orderUpdateError } = await supabaseClient
            .from('orders')
            .update(updateData)
            .eq('id', orderId)
            .select()
            .single()

          if (orderUpdateError) {
            console.error('[RIDER_ACTION] Error updating order:', orderUpdateError)
            throw orderUpdateError
          }
          updatedOrder = data;
          console.log(`[RIDER_ACTION] Successfully updated order ${orderId}`)
        } else {
          const { data } = await supabaseClient.from('orders').select('*').eq('id', orderId).single()
          updatedOrder = data;
        }

        if (riderStatus === 'REJECTED') {
          await assignRider(orderId!)
        }

        return new Response(JSON.stringify({ 
          message: `Order ${riderStatus.toLowerCase()}`, 
          order: formatOrder(updatedOrder) 
        }), {
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        })
      }

      const statusMap: Record<string, string> = {
        'PICKED_UP': 'picked',
        'PICKED': 'picked',
        'picked': 'picked',
        'DELIVERED': 'delivered',
        'delivered': 'delivered'
      }

      const normalizedStatus = statusMap[riderStatus] || statusMap[riderStatus?.toUpperCase()]

      if (normalizedStatus) {
        const assignmentUpdate: any = { status: normalizedStatus }
        if (normalizedStatus === 'picked') {
          assignmentUpdate.picked_at = new Date().toISOString()
        } else if (normalizedStatus === 'delivered') {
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
          .update({ status: normalizedStatus })
          .eq('id', orderId)
          .select()
          .single()

        if (error) throw error

        return new Response(JSON.stringify({ message: `Order ${normalizedStatus}`, order: formatOrder(order) }), {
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

      if (role === 'RIDER') {
        console.log('Fetching assignments for rider:', userId)
        const { data: assignments, error = null } = await supabaseClient
          .from('delivery_assignments')
          .select('*, orders:orders(*, order_items(*, products(name)), customer:customer_id(full_name, phone), shops(id, name, coordinates))')
          .eq('rider_id', userId)
          .order('id', { ascending: false })

        if (error) {
          console.error('Error fetching rider assignments:', error)
          throw error
        }

        // We need to format the nested order object inside each assignment using formatOrder
        const formattedAssignments = (assignments || []).map((assignment: any) => {
          return {
            ...assignment,
            status: (assignment.status || '').toUpperCase(),
            orders: formatOrder(assignment.orders)
          }
        })

        return new Response(JSON.stringify(formattedAssignments), {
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

  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })
  }
})
