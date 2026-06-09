const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY
);

async function run() {
  const { data: orders, error } = await supabase
    .from('orders')
    .select('id, delivery_location');

  if (error) {
    console.error('Error fetching orders:', error);
    return;
  }

  if (orders && orders.length > 0) {
    const order = orders.find(o => o.id.startsWith('6d8c817e'));
    if (!order) {
      console.log('Order starting with 6d8c817e not found.');
      return;
    }
    console.log('Found order:', order.id);

    // Update delivery_location using string format for PostGIS
    const { data: updateData, error: updateError } = await supabase
      .from('orders')
      .update({ delivery_location: 'POINT(75.818981 26.912433)' })
      .eq('id', order.id)
      .select();

    if (updateError) {
      console.error('Error updating order:', updateError);
    } else {
      console.log('Successfully updated delivery_location:', updateData);
    }
  } else {
    console.log('Order starting with 6d8c817e not found.');
  }
}

run();
