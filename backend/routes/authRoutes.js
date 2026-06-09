const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');

const router = express.Router();

// Signup endpoint
router.post('/signup', async (req, res) => {
  try {
    const { email, password, role, name, phone, shopName, address, coordinates } = req.body;

    if (!email || !password || !role) {
      return res.status(400).json({ error: 'Email, password and role are required' });
    }

    const normalizedRole = role.toLowerCase();
    if (!['customer', 'seller', 'rider'].includes(normalizedRole)) {
      return res.status(400).json({ error: 'Invalid role' });
    }

    // Check if user already exists
    const { data: existing } = await supabase
      .from('users')
      .select('id')
      .eq('email', email)
      .maybeSingle();

    if (existing) {
      return res.status(400).json({ error: 'User with this email already exists' });
    }

    const hashedPassword = await bcrypt.hash(password, 10);

    // Create user record
    const { data: newUser, error: userError } = await supabase
      .from('users')
      .insert({
        email,
        password_hash: hashedPassword,
        full_name: name || shopName || 'New User',
        phone: phone || null,
        role: normalizedRole,
      })
      .select()
      .single();

    if (userError) throw userError;

    // For sellers, also create a shop record
    if (normalizedRole === 'seller') {
      const { error: shopError } = await supabase
        .from('shops')
        .insert({
          seller_id: newUser.id,
          name: shopName || 'My Shop',
          address: address || 'Address pending',
          coordinates: coordinates || null,
        });
      if (shopError) throw shopError;
    }

    const token = jwt.sign(
      { id: newUser.id, email: newUser.email, role: normalizedRole },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );

    const { password_hash: _, ...profile } = newUser;
    res.status(201).json({
      message: 'User created successfully',
      token,
      profile: { ...profile, name: profile.full_name },
      role: normalizedRole
    });
  } catch (error) {
    console.error('Signup error:', error);
    res.status(500).json({ error: 'Failed to create user: ' + error.message });
  }
});

// Login endpoint
router.post('/login', async (req, res) => {
  try {
    const { email, password } = req.body;

    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password are required' });
    }

    const { data: user, error } = await supabase
      .from('users')
      .select('*')
      .eq('email', email)
      .maybeSingle();

    if (error || !user) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }

    const isPasswordValid = await bcrypt.compare(password, user.password_hash);
    if (!isPasswordValid) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }

    const token = jwt.sign(
      { id: user.id, email: user.email, role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );

    const { password_hash: _, ...profile } = user;
    const responseProfile = { ...profile, name: profile.full_name };

    // For sellers, also fetch shop data
    if (user.role === 'seller') {
      const { data: shop } = await supabase
        .from('shops')
        .select('*')
        .eq('seller_id', user.id)
        .maybeSingle();
      return res.json({
        message: 'Login successful',
        token,
        profile: { ...responseProfile, shop },
        role: user.role
      });
    }

    res.json({ message: 'Login successful', token, profile: responseProfile, role: user.role });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ error: 'Failed to login' });
  }
});

// Get current user profile
router.get('/me', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;

    const { data: user, error } = await supabase
      .from('users')
      .select('*')
      .eq('id', id)
      .maybeSingle();

    if (error || !user) {
      return res.status(404).json({ error: 'User profile not found' });
    }

    const { password_hash: _, ...profile } = user;
    const responseProfile = { ...profile, name: profile.full_name };

    // For sellers, merge shop data into profile
    if (role === 'seller') {
      const { data: shop } = await supabase
        .from('shops')
        .select('*')
        .eq('seller_id', id)
        .maybeSingle();

      const merged = {
        ...responseProfile,
        sellerId: id,
        shopId: shop?.id,
        shopName: shop?.name,
        address: shop?.address,
        coordinates: shop?.coordinates,
        bankName: shop?.bank_account,
        accountNumber: shop?.account_number,
        accountHolderName: shop?.bank_holder_name,
        bankIfsc: shop?.bank_ifsc,
        rating: shop?.rating || 0,
      };
      return res.json({ role, profile: merged });
    }

    res.json({ role, profile: responseProfile });
  } catch (error) {
    console.error('Error fetching profile:', error);
    res.status(500).json({ error: 'Failed to fetch user profile' });
  }
});

// Update rider online status
router.put('/status', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;

    if (role !== 'rider') {
      return res.status(403).json({ error: 'Only riders can update online status here' });
    }

    const { isOnline, currentLocation } = req.body;

    const updateData = {};
    if (isOnline !== undefined) updateData.is_online = isOnline;

    const { data: updatedProfile, error } = await supabase
      .from('rider_profiles')
      .update(updateData)
      .eq('rider_id', id)
      .select()
      .single();

    if (error) throw error;
    res.json({ message: 'Status updated successfully', profile: updatedProfile });
  } catch (error) {
    console.error('Error updating status:', error);
    res.status(500).json({ error: 'Failed to update status' });
  }
});

// Update FCM Token
router.post('/fcm-token', requireAuth, async (req, res) => {
  try {
    const { id, role } = req.user;
    const { token } = req.body;

    if (!token) return res.status(400).json({ error: 'Token is required' });

    // Store FCM token on users table for all roles
    await supabase.from('users').update({ fcm_token: token }).eq('id', id);

    // For sellers, also store on shops table
    if (role === 'seller') {
      await supabase.from('shops').update({ fcm_token: token }).eq('seller_id', id);
    }

    res.json({ message: 'FCM Token updated' });
  } catch (error) {
    console.error('Error updating FCM token:', error);
    res.status(500).json({ error: 'Failed to update FCM token' });
  }
});

module.exports = router;
