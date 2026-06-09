const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY
);

async function run() {
  const { data: orders, error } = await supabase
    .from('orders')
    .select('*')
    .limit(1);
    
  if (error) {
    console.error('Error fetching orders:', error);
    return;
  }
  
  if (orders && orders.length > 0) {
    console.log('Columns in orders:', Object.keys(orders[0]));
  } else {
    console.log('No orders found to inspect.');
  }
  
  const { data: assignments, error: aError } = await supabase
    .from('delivery_assignments')
    .select('*')
    .limit(1);
    
  if (aError) {
    console.error('Error fetching assignments:', aError);
  } else if (assignments && assignments.length > 0) {
    console.log('Columns in delivery_assignments:', Object.keys(assignments[0]));
  }
}

run();
