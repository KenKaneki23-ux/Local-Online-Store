const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');

const router = express.Router();

// Add a new product (seller only)
router.post('/', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can add products' });

    const { name, description, price, category, isAvailable } = req.body;
    if (!name || !price || !category) {
      return res.status(400).json({ error: 'Name, price, and category are required' });
    }

    const { data: product, error } = await supabase
      .from('products')
      .insert({
        seller_id: id,
        name,
        description: description || '',
        price: parseFloat(price),
        category,
        is_available: isAvailable !== undefined ? isAvailable : true,
      })
      .select()
      .single();

    if (error) throw error;

    res.status(201).json({ message: 'Product created successfully', product });
  } catch (error) {
    console.error('Error adding product:', error);
    res.status(500).json({ error: 'Failed to add product' });
  }
});

// Update a product (seller only)
router.put('/:id', requireAuth, async (req, res) => {
  try {
    const { id: userId, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can update products' });

    const productId = req.params.id;
    const { name, description, price, category, isAvailable } = req.body;

    // Verify ownership
    const { data: existing, error: fetchError } = await supabase
      .from('products')
      .select('id, seller_id')
      .eq('id', productId)
      .maybeSingle();

    if (fetchError || !existing) return res.status(404).json({ error: 'Product not found' });
    if (existing.seller_id !== userId) return res.status(403).json({ error: 'You can only update your own products' });

    const updateData = {};
    if (name !== undefined) updateData.name = name;
    if (description !== undefined) updateData.description = description;
    if (price !== undefined) updateData.price = parseFloat(price);
    if (category !== undefined) updateData.category = category;
    if (isAvailable !== undefined) updateData.is_available = isAvailable;

    const { data: product, error } = await supabase
      .from('products')
      .update(updateData)
      .eq('id', productId)
      .select()
      .single();

    if (error) throw error;

    res.json({ message: 'Product updated successfully', product });
  } catch (error) {
    console.error('Error updating product:', error);
    res.status(500).json({ error: 'Failed to update product' });
  }
});

// Delete a product (seller only) — FR-S-04
router.delete('/:id', requireAuth, async (req, res) => {
  try {
    const { id: userId, role } = req.user;
    if (role !== 'seller') return res.status(403).json({ error: 'Only sellers can delete products' });

    const productId = req.params.id;

    // Verify ownership
    const { data: existing, error: fetchError } = await supabase
      .from('products')
      .select('id, seller_id')
      .eq('id', productId)
      .maybeSingle();

    if (fetchError || !existing) return res.status(404).json({ error: 'Product not found' });
    if (existing.seller_id !== userId) return res.status(403).json({ error: 'You can only delete your own products' });

    const { error } = await supabase
      .from('products')
      .delete()
      .eq('id', productId);

    if (error) throw error;

    res.json({ message: 'Product deleted successfully' });
  } catch (error) {
    console.error('Error deleting product:', error);
    res.status(500).json({ error: 'Failed to delete product' });
  }
});

// Get products by seller/shop
router.get('/shop/:sellerId', async (req, res) => {
  try {
    const { sellerId } = req.params;

    const { data: products, error } = await supabase
      .from('products')
      .select('*')
      .eq('seller_id', sellerId)
      .eq('is_available', true);

    if (error) throw error;

    res.json(products);
  } catch (error) {
    console.error('Error fetching products:', error);
    res.status(500).json({ error: 'Failed to fetch products' });
  }
});

module.exports = router;
