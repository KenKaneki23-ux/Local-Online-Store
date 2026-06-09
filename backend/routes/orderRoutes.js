const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');
const { geocodeAddress } = require('../lib/geocodingService');

const router = express.Router();

// In-memory timeouts for rider assignment
const activeTimeouts = new Map();

// Helper: create a notification for a user
async function createNotification(userId, title, body, type = 'order') {
  try {
    await supabase.from('notifications').insert({ user_id: userId, title, body, type });
  } catch (err) {
    console.error('Failed to create notification:', err);
  }
}

// Helper: assign a random online rider to an order
async function assignRider(orderId) {
  try {
    const { data: riders } = await supabase
      .from('users')
      .select('id, full_name, fcm_token')
      .eq('role', 'rider');

    // Filter to online riders via rider_profiles
    const { data: onlineProfiles } = await supabase
      .from('rider_profiles')
      .select('rider_id')
      .eq('is_online', true);

    const onlineIds = new Set((onlineProfiles || []).map(p => p.rider_id));
    const available = (riders || []).filter(r => onlineIds.has(r.id));

    if (available.length === 0) {
      await supabase.from('orders').update({ status: 'no_rider_available' }).eq('id', orderId);
      const { data: order } = await supabase.from('orders').select('customer_id').eq('id', orderId).single();
      if (order) await createNotification(order.customer_id, 'No Riders Available', 'Sorry, no riders are available right now. Please try again later.');
      return;
    }

    const selectedRider = available[Math.floor(Math.random() * available.length)];

    const { data: assignment } = await supabase
      .from('delivery_assignments')
      .insert({
        order_id: orderId,
        rider_id: selectedRider.id,
        status: 'assigned',
        accept_deadline: new Date(Date.now() + 20000).toISOString(),
      })
      .select()
      .single();

    console.log(`Assigned order ${orderId} to rider ${selectedRider.full_name}`);

    if (selectedRider.fcm_token) {
      console.log(`[FCM Mock] Notify rider ${selectedRider.full_name}: NEW_ORDER_ASSIGNMENT orderId=${orderId}`);
    }

    // 20-second timeout for rider acceptance
    const timeout = setTimeout(async () => {
      try {
        const { data: current } = await supabase
          .from('delivery_assignments')
          .select('status')
          .eq('id', assignment.id)
          .single();

        if (current && current.status === 'assigned') {
          await supabase.from('delivery_assignments').update({ status: 'cancelled' }).eq('id', assignment.id);
          await supabase.from('orders').update({ status: 'no_rider_available' }).eq('id', orderId);
          console.log(`Rider ${selectedRider.full_name} timed out for order ${orderId}`);
        }
      } catch (err) {
        console.error('Error in timeout handler:', err);
      }
    }, 20000);

    activeTimeouts.set(assignment.id, timeout);
  } catch (err) {
    console.error('Error assigning rider:', err);
  }
}

// 1. Customer places an order
router.post('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can place orders' });

    const { items, totalAmount, deliveryAddress, shopId, deliveryCoordinates } = req.body;
    if (!items || items.length === 0) return res.status(400).json({ error: 'Order must contain items' });

    // Build the order insert payload
    const orderPayload = {
      customer_id: id,
      shop_id: shopId,
      status: 'pending',
      total_amount: totalAmount,
      delivery_address: deliveryAddress,
      payment_status: 'pending',
    };

    // If the customer sent GPS coordinates, store them as a PostGIS geography point
    // Format expected: "lat,lng" string (e.g. "12.9716,77.5946")
    if (deliveryCoordinates) {
      const parts = deliveryCoordinates.split(',');
      if (parts.length === 2) {
        const lat = parseFloat(parts[0]);
        const lng = parseFloat(parts[1]);
        if (!isNaN(lat) && !isNaN(lng)) {
          // PostGIS geography point: ST_MakePoint(lng, lat)
          orderPayload.delivery_location = `POINT(${lng} ${lat})`;
        }
      }
    }

    const { data: order, error: orderError } = await supabase
      .from('orders')
      .insert(orderPayload)
      .select()
      .single();

    if (orderError) throw orderError;

    const orderItems = items.map(item => ({
      order_id: order.id,
      product_id: item.productId,
      quantity: item.quantity,
      unit_price: item.finalPrice,
    }));

    const { error: itemsError } = await supabase.from('order_items').insert(orderItems);
    if (itemsError) throw itemsError;

    res.status(201).json({ message: 'Order placed successfully', order });
  } catch (error) {
    console.error('Error placing order:', error);
    res.status(500).json({ error: 'Failed to place order' });
  }
});

// 2. Seller accepts/rejects order
router.put('/:id/accept-seller', requireAuth, async (req, res) => {
  try {
    const orderId = req.params.id;
    const { id: userId, role } = req.user;
    const { action } = req.body;

    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can accept/reject orders' });

    // Verify order belongs to this seller's shop
    const { data: shop } = await supabase.from('shops').select('id').eq('seller_id', userId).single();
    if (!shop) return res.status(403).json({ error: 'Shop not found' });

    const { data: order } = await supabase.from('orders').select('id, customer_id, shop_id').eq('id', orderId).single();
    if (!order || order.shop_id !== shop.id) return res.status(403).json({ error: 'Order does not belong to your shop' });

    if (action === 'REJECT') {
      await supabase.from('orders').update({ status: 'seller_rejected' }).eq('id', orderId);
      await createNotification(order.customer_id, 'Order Rejected', 'Unfortunately, the seller has rejected your order.');
      return res.json({ message: 'Order rejected' });
    }

    if (action === 'ACCEPT') {
      await supabase.from('orders').update({ status: 'seller_accepted' }).eq('id', orderId);
      await createNotification(order.customer_id, 'Order Accepted', 'Great news! The seller has accepted your order and is preparing it.');
      assignRider(orderId);
      return res.json({ message: 'Order accepted, assigning rider...' });
    }

    res.status(400).json({ error: 'Invalid action' });
  } catch (error) {
    console.error('Error accepting/rejecting order:', error);
    res.status(500).json({ error: 'Failed to process order' });
  }
});

// 2.5 Seller marks order as prepared
router.put('/:id/prepared', requireAuth, async (req, res) => {
  try {
    const orderId = req.params.id;
    const { id: userId, role } = req.user;

    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can mark orders as prepared' });

    const { data: shop } = await supabase.from('shops').select('id').eq('seller_id', userId).single();
    const { data: order } = await supabase.from('orders').select('id, customer_id, shop_id').eq('id', orderId).single();

    if (!order || order.shop_id !== shop?.id) return res.status(403).json({ error: 'Order does not belong to your shop' });

    await supabase.from('orders').update({ status: 'ready' }).eq('id', orderId);
    await createNotification(order.customer_id, 'Order Ready', 'Your order is ready! We are now finding a rider to deliver it.');

    res.json({ message: 'Order marked as prepared' });
  } catch (error) {
    console.error('Error marking order as prepared:', error);
    res.status(500).json({ error: 'Failed to process order' });
  }
});

// 3. Rider accepts/rejects delivery
router.put('/:id/accept-rider', requireAuth, async (req, res) => {
  try {
    const orderId = req.params.id;
    const { id: userId, role } = req.user;
    const { status } = req.body;

    if (role !== 'rider') return res.status(403).json({ error: 'Only riders can accept deliveries' });

    const { data: assignment } = await supabase
      .from('delivery_assignments')
      .select('id, status')
      .eq('order_id', orderId)
      .eq('rider_id', userId)
      .eq('status', 'assigned')
      .maybeSingle();

    if (!assignment) return res.status(404).json({ error: 'No pending assignment found' });

    const timeout = activeTimeouts.get(assignment.id);
    if (timeout) { clearTimeout(timeout); activeTimeouts.delete(assignment.id); }

    if (status === 'REJECTED') {
      await supabase.from('delivery_assignments').update({ status: 'cancelled' }).eq('id', assignment.id);
      assignRider(orderId);
      return res.json({ message: 'Delivery rejected' });
    }

    await supabase.from('delivery_assignments').update({ status: 'accepted', accepted_at: new Date().toISOString() }).eq('id', assignment.id);
    await supabase.from('orders').update({ status: 'rider_assigned', rider_id: userId }).eq('id', orderId);

    const { data: order } = await supabase.from('orders').select('customer_id').eq('id', orderId).single();
    if (order) await createNotification(order.customer_id, 'Rider Assigned', 'A rider has been assigned to your order and will pick it up shortly.');

    res.json({ message: 'Delivery accepted' });
  } catch (error) {
    console.error('Error accepting delivery:', error);
    res.status(500).json({ error: 'Failed to accept delivery' });
  }
});

// 4. Rider updates delivery status
router.put('/:id/status', requireAuth, async (req, res) => {
  try {
    const orderId = req.params.id;
    const { id: userId, role } = req.user;
    const { status } = req.body;

    if (role !== 'rider') return res.status(403).json({ error: 'Only riders can update delivery status' });

    const validStatuses = { picked: 'picked', in_transit: 'in_transit', delivered: 'delivered' };
    const normalized = validStatuses[status?.toLowerCase()];
    if (!normalized) return res.status(400).json({ error: 'Invalid status. Use: picked, in_transit, delivered' });

    const { data: assignment } = await supabase
      .from('delivery_assignments')
      .select('id')
      .eq('order_id', orderId)
      .eq('rider_id', userId)
      .eq('status', 'accepted')
      .maybeSingle();

    if (!assignment) return res.status(403).json({ error: 'You are not assigned to this order' });

    const assignmentUpdate = { status: normalized };
    if (normalized === 'picked') assignmentUpdate.picked_at = new Date().toISOString();
    if (normalized === 'delivered') assignmentUpdate.delivered_at = new Date().toISOString();

    await supabase.from('delivery_assignments').update(assignmentUpdate).eq('id', assignment.id);
    await supabase.from('orders').update({ status: normalized }).eq('id', orderId);

    const { data: order } = await supabase.from('orders').select('customer_id').eq('id', orderId).single();
    const messages = {
      picked: 'Your order has been picked up by the rider and is on the way!',
      in_transit: 'Your order is in transit and will arrive soon.',
      delivered: '🎉 Your order has been delivered! Enjoy your purchase.',
    };
    if (order) await createNotification(order.customer_id, 'Order Update', messages[normalized]);

    res.json({ message: 'Order status updated', status: normalized });
  } catch (error) {
    console.error('Error updating order status:', error);
    res.status(500).json({ error: 'Failed to update status' });
  }
});

// GET orders (role-aware)
router.get('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;

    if (role === 'customer') {
      const { data, error } = await supabase
        .from('orders')
        .select('*, order_items(*, products(name, price)), delivery_assignments(*)')
        .eq('customer_id', id)
        .order('created_at', { ascending: false });
      if (error) throw error;
      return res.json(data);
    }

    if (role === 'seller') {
      const { data: shop } = await supabase.from('shops').select('id').eq('seller_id', id).single();
      if (!shop) return res.json([]);
      const { data, error } = await supabase
        .from('orders')
        .select('*, order_items(*, products(name, price)), users!orders_customer_id_fkey(full_name, phone)')
        .eq('shop_id', shop.id)
        .order('created_at', { ascending: false });
      if (error) throw error;
      return res.json(data);
    }

    if (role === 'rider') {
      const { data, error } = await supabase
        .from('delivery_assignments')
        .select('*, orders(*, order_items(*, products(name, price)), users!orders_customer_id_fkey(full_name, phone))')
        .eq('rider_id', id)
        .order('created_at', { ascending: false });
      if (error) throw error;

      // Collect unique shop_id values from nested orders (Requirement 3.1)
      const shopIds = [...new Set(
        (data || [])
          .map(a => a.orders?.shop_id)
          .filter(Boolean)
      )];

      // Batch-fetch shops to get coordinates (Requirement 3.1, 3.3, 3.4)
      let shopCoordinatesMap = {};
      if (shopIds.length > 0) {
        const { data: shops } = await supabase
          .from('shops')
          .select('id, coordinates')
          .in('id', shopIds);
        for (const shop of (shops || [])) {
          shopCoordinatesMap[shop.id] = shop.coordinates || null;
        }
      }

      // Geocode all delivery addresses in parallel (Requirement 3.2, 3.3, 3.5)
      const enrichedData = await Promise.all(
        (data || []).map(async (assignment) => {
          if (!assignment.orders) return assignment;

          const order = assignment.orders;
          const shopCoordinates = shopCoordinatesMap[order.shop_id] ?? null;

          // Prefer stored delivery_location (GPS from customer app) over Nominatim geocoding
          let deliveryCoordinates = null;
          if (order.delivery_location) {
            // PostGIS returns geography as GeoJSON or WKT — extract lat/lng
            // Supabase returns geography as a GeoJSON string: {"type":"Point","coordinates":[lng,lat]}
            try {
              const geo = typeof order.delivery_location === 'string'
                ? JSON.parse(order.delivery_location)
                : order.delivery_location;
              if (geo?.coordinates?.length === 2) {
                const [lng, lat] = geo.coordinates;
                deliveryCoordinates = `${lat},${lng}`;
              }
            } catch (_) {
              // Fall through to geocoding
            }
          }

          // Fall back to Nominatim geocoding if no stored GPS coordinates
          if (!deliveryCoordinates && order.delivery_address) {
            deliveryCoordinates = await geocodeAddress(order.delivery_address);
          }

          return {
            ...assignment,
            orders: {
              ...order,
              shopCoordinates,
              deliveryCoordinates,
            },
          };
        })
      );

      return res.json(enrichedData);
    }

    res.status(403).json({ error: 'Unknown role' });
  } catch (error) {
    console.error('Error fetching orders:', error);
    res.status(500).json({ error: 'Failed to fetch orders' });
  }
});

// GET single order by ID (customer only)
router.get('/:id', requireAuth, async (req, res) => {
  try {
    const orderId = req.params.id;
    const { id: userId, role } = req.user;

    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can view order details' });

    const { data: order, error } = await supabase
      .from('orders')
      .select('*, order_items(*, products(name, price)), delivery_assignments(*, users!delivery_assignments_rider_id_fkey(full_name, phone))')
      .eq('id', orderId)
      .single();

    if (error || !order) return res.status(404).json({ error: 'Order not found' });
    if (order.customer_id !== userId) return res.status(403).json({ error: 'Not authorized' });

    res.json(order);
  } catch (error) {
    console.error('Error fetching order:', error);
    res.status(500).json({ error: 'Failed to fetch order' });
  }
});

module.exports = router;
