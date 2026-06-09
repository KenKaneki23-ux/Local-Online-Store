const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');

const router = express.Router();

// Get all active shops (public)
router.get('/', async (req, res) => {
  try {
    const { data: shops, error } = await supabase
      .from('shops')
      .select(`
        id,
        name,
        address,
        coordinates,
        logo_url,
        is_active,
        seller_id,
        users!shops_seller_id_fkey ( id, phone )
      `)
      .eq('is_active', true);

    if (error) throw error;

    // Fetch categories per seller separately (products link to users.id not shops.id)
    const transformed = await Promise.all(shops.map(async shop => {
      const { data: products } = await supabase
        .from('products')
        .select('category')
        .eq('seller_id', shop.seller_id)
        .eq('is_available', true);

      const categories = [...new Set((products || []).map(p => p.category).filter(Boolean))];
      return {
        sellerId: shop.seller_id,
        shopId: shop.id,
        shopName: shop.name,
        address: shop.address,
        coordinates: shop.coordinates,
        phone: shop.users?.phone,
        logoUrl: shop.logo_url,
        categories,
      };
    }));

    res.json(transformed);
  } catch (error) {
    console.error('Error fetching shops:', error);
    res.status(500).json({ error: 'Failed to fetch shops' });
  }
});

// Register or update current seller's shop
router.post('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can update shop details' });

    const { shopName, address, phone, coordinates } = req.body;

    const updateData = {};
    if (shopName) updateData.name = shopName;
    if (address) updateData.address = address;
    if (coordinates) updateData.coordinates = coordinates;

    const { data: shop, error } = await supabase
      .from('shops')
      .update(updateData)
      .eq('seller_id', id)
      .select()
      .single();

    if (error) throw error;

    if (phone) {
      await supabase.from('users').update({ phone }).eq('id', id);
    }

    res.json({ message: 'Shop details updated successfully', shop });
  } catch (error) {
    console.error('Error updating shop:', error);
    res.status(500).json({ error: 'Failed to update shop' });
  }
});

// Update shop GPS coordinates (for rider map pickup point)
router.put('/coordinates', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can update shop coordinates' });

    const { coordinates } = req.body;
    if (!coordinates) return res.status(400).json({ error: 'coordinates is required' });

    // Validate "lat,lng" format
    const coordPattern = /^-?\d+(\.\d+)?,-?\d+(\.\d+)?$/;
    if (!coordPattern.test(coordinates.trim())) {
      return res.status(400).json({ error: 'Invalid coordinate format. Expected: latitude,longitude.' });
    }

    const { data: shop, error } = await supabase
      .from('shops')
      .update({ coordinates: coordinates.trim() })
      .eq('seller_id', id)
      .select('id, coordinates')
      .single();

    if (error) throw error;

    res.json({ message: 'Shop coordinates updated successfully', coordinates: shop.coordinates });
  } catch (error) {
    console.error('Error updating shop coordinates:', error);
    res.status(500).json({ error: 'Failed to update shop coordinates' });
  }
});

// Update bank details for payouts (FR-S-08)
router.put('/bank-details', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can update bank details' });

    const { bankName, accountNumber, accountHolderName } = req.body;

    if (!bankName || !accountNumber || !accountHolderName) {
      return res.status(400).json({ error: 'All bank detail fields are required' });
    }

    const { data: shop, error } = await supabase
      .from('shops')
      .update({
        bank_account: bankName,
        account_number: accountNumber,
        bank_holder_name: accountHolderName,
      })
      .eq('seller_id', id)
      .select()
      .single();

    if (error) throw error;

    res.json({ message: 'Bank details saved successfully', shop });
  } catch (error) {
    console.error('Error updating bank details:', error);
    res.status(500).json({ error: 'Failed to update bank details' });
  }
});

module.exports = router;
