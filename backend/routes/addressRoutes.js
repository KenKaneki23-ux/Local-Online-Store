const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');
const { geocodeAddress } = require('../lib/geocodingService');

const router = express.Router();

const formatAddress = (addr) => {
  if (!addr) return null;

  let street = '';
  let city = '';
  let state = '';
  let pincode = '';

  if (addr.address && addr.address.startsWith('{')) {
    try {
      const parsed = JSON.parse(addr.address);
      street = parsed.street || '';
      city = parsed.city || '';
      state = parsed.state || '';
      pincode = parsed.pincode || '';
    } catch (_) {
      street = addr.address;
    }
  } else {
    street = addr.address || '';
  }

  let coordinates = null;
  if (addr.location) {
    try {
      const geo = typeof addr.location === 'string'
        ? JSON.parse(addr.location)
        : addr.location;
      if (geo?.coordinates?.length === 2) {
        const [lng, lat] = geo.coordinates;
        coordinates = `${lat},${lng}`;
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
  };
};

// GET all addresses for the logged-in customer
router.get('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can manage addresses' });

    const { data, error } = await supabase
      .from('customer_addresses')
      .select('*')
      .eq('customer_id', id)
      .order('created_at', { ascending: false });

    if (error) throw error;

    const formatted = (data || []).map(formatAddress);
    res.json(formatted);
  } catch (error) {
    console.error('Error fetching addresses:', error);
    res.status(500).json({ error: 'Failed to fetch addresses' });
  }
});

// POST add a new address
router.post('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can manage addresses' });

    const { street, city, state, pincode, label, isDefault } = req.body;
    if (!street || !city || !state || !pincode) {
      return res.status(400).json({ error: 'All fields (street, city, state, pincode) are required' });
    }

    const addressJsonStr = JSON.stringify({ street, city, state, pincode });
    const fullAddressText = `${street}, ${city}, ${state} - ${pincode}`;

    let lat = null;
    let lng = null;

    try {
      const coordsStr = await geocodeAddress(fullAddressText);
      if (coordsStr) {
        const parts = coordsStr.split(',');
        if (parts.length === 2) {
          lat = parseFloat(parts[0]);
          lng = parseFloat(parts[1]);
        }
      }
    } catch (err) {
      console.error('Error geocoding address in post:', err);
    }

    const insertData = {
      customer_id: id,
      address: addressJsonStr,
      label: label || 'Home',
      is_default: isDefault || false,
    };

    if (lat !== null && lng !== null && !isNaN(lat) && !isNaN(lng)) {
      insertData.location = `POINT(${lng} ${lat})`;
    }

    const { data, error } = await supabase
      .from('customer_addresses')
      .insert(insertData)
      .select()
      .single();

    if (error) throw error;

    res.status(201).json({ message: 'Address created successfully', address: formatAddress(data) });
  } catch (error) {
    console.error('Error creating address:', error);
    res.status(500).json({ error: 'Failed to create address' });
  }
});

// PUT update an address
router.put('/:id', requireAuth, async (req, res) => {
  try {
    const { id: userId, role } = req.user;
    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can manage addresses' });

    const addressId = req.params.id;

    // Verify ownership
    const { data: existing } = await supabase
      .from('customer_addresses')
      .select('id, customer_id')
      .eq('id', addressId)
      .maybeSingle();

    if (!existing || existing.customer_id !== userId) {
      return res.status(404).json({ error: 'Address not found or unauthorized' });
    }

    const { street, city, state, pincode, label, isDefault } = req.body;
    
    // Construct new JSON block for address if any parts are modified
    let newAddress = undefined;
    if (street !== undefined || city !== undefined || state !== undefined || pincode !== undefined) {
      // Fetch current one first to preserve fields
      const { data: current } = await supabase
        .from('customer_addresses')
        .select('address')
        .eq('id', addressId)
        .single();
      
      let currentParsed = {};
      if (current && current.address && current.address.startsWith('{')) {
        try { currentParsed = JSON.parse(current.address); } catch(_) {}
      }
      
      const updatedStreet = street !== undefined ? street : (currentParsed.street || '');
      const updatedCity = city !== undefined ? city : (currentParsed.city || '');
      const updatedState = state !== undefined ? state : (currentParsed.state || '');
      const updatedPincode = pincode !== undefined ? pincode : (currentParsed.pincode || '');

      newAddress = JSON.stringify({
        street: updatedStreet,
        city: updatedCity,
        state: updatedState,
        pincode: updatedPincode
      });
    }

    const updateData = {};
    if (newAddress !== undefined) updateData.address = newAddress;
    if (label !== undefined) updateData.label = label;
    if (isDefault !== undefined) updateData.is_default = isDefault;

    // Re-geocode if address updated
    if (newAddress !== undefined) {
      const parsed = JSON.parse(newAddress);
      const fullAddressText = `${parsed.street}, ${parsed.city}, ${parsed.state} - ${parsed.pincode}`;
      try {
        const coordsStr = await geocodeAddress(fullAddressText);
        if (coordsStr) {
          const parts = coordsStr.split(',');
          if (parts.length === 2) {
            const lat = parseFloat(parts[0]);
            const lng = parseFloat(parts[1]);
            if (!isNaN(lat) && !isNaN(lng)) {
              updateData.location = `POINT(${lng} ${lat})`;
            }
          }
        }
      } catch (err) {
        console.error('Error re-geocoding address on update:', err);
      }
    }

    const { data, error } = await supabase
      .from('customer_addresses')
      .update(updateData)
      .eq('id', addressId)
      .select()
      .single();

    if (error) throw error;
    res.json({ message: 'Address updated successfully', address: formatAddress(data) });
  } catch (error) {
    console.error('Error updating address:', error);
    res.status(500).json({ error: 'Failed to update address' });
  }
});

// DELETE an address
router.delete('/:id', requireAuth, async (req, res) => {
  try {
    const { id: userId, role } = req.user;
    if (role !== 'customer') return res.status(403).json({ error: 'Only customers can manage addresses' });

    const addressId = req.params.id;

    const { data: existing } = await supabase
      .from('customer_addresses')
      .select('id, customer_id')
      .eq('id', addressId)
      .maybeSingle();

    if (!existing || existing.customer_id !== userId) {
      return res.status(404).json({ error: 'Address not found or unauthorized' });
    }

    const { error } = await supabase.from('customer_addresses').delete().eq('id', addressId);
    if (error) throw error;

    res.json({ message: 'Address deleted successfully' });
  } catch (error) {
    console.error('Error deleting address:', error);
    res.status(500).json({ error: 'Failed to delete address' });
  }
});

module.exports = router;
