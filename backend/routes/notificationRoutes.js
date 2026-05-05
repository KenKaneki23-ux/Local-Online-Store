const express = require('express');
const { requireAuth } = require('../middleware/authMiddleware');
const supabase = require('../lib/supabase');

const router = express.Router();

// GET all notifications for the logged-in user
router.get('/', requireAuth, async (req, res) => {
  try {
    const { id } = req.user;

    const { data, error } = await supabase
      .from('notifications')
      .select('*')
      .eq('user_id', id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    res.json(data);
  } catch (error) {
    console.error('Error fetching notifications:', error);
    res.status(500).json({ error: 'Failed to fetch notifications' });
  }
});

// PUT mark a single notification as read
router.put('/:id/read', requireAuth, async (req, res) => {
  try {
    const { id: userId } = req.user;
    const notificationId = req.params.id;

    const { data: existing } = await supabase
      .from('notifications')
      .select('id, user_id')
      .eq('id', notificationId)
      .maybeSingle();

    if (!existing || existing.user_id !== userId) {
      return res.status(404).json({ error: 'Notification not found' });
    }

    const { data, error } = await supabase
      .from('notifications')
      .update({ is_read: true })
      .eq('id', notificationId)
      .select()
      .single();

    if (error) throw error;
    res.json(data);
  } catch (error) {
    console.error('Error updating notification:', error);
    res.status(500).json({ error: 'Failed to update notification' });
  }
});

// PUT mark all notifications as read
router.put('/read-all', requireAuth, async (req, res) => {
  try {
    const { id: userId } = req.user;

    const { error } = await supabase
      .from('notifications')
      .update({ is_read: true })
      .eq('user_id', userId)
      .eq('is_read', false);

    if (error) throw error;
    res.json({ message: 'All notifications marked as read' });
  } catch (error) {
    console.error('Error updating notifications:', error);
    res.status(500).json({ error: 'Failed to update notifications' });
  }
});

module.exports = router;
