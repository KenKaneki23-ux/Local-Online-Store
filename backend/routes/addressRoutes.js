const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');

const router = express.Router();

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
    res.json(data);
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

    const { address, label, isDefault, coordinates } = req.body;
    if (!address) return res.status(400).json({ error: 'Address is required' });

    const { data, error } = await supabase
      .from('customer_addresses')
      .insert({
        customer_id: id,
        address,
        label: label || 'Home',
        is_default: isDefault || false,
      })
      .select()
      .single();

    if (error) throw error;
    res.status(201).json({ message: 'Address created successfully', address: data });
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

    const { address, label, isDefault } = req.body;
    const updateData = {};
    if (address !== undefined) updateData.address = address;
    if (label !== undefined) updateData.label = label;
    if (isDefault !== undefined) updateData.is_default = isDefault;

    const { data, error } = await supabase
      .from('customer_addresses')
      .update(updateData)
      .eq('id', addressId)
      .select()
      .single();

    if (error) throw error;
    res.json({ message: 'Address updated successfully', address: data });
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
