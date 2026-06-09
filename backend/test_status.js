const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY
);

async function run() {
  const orderId = '6d8c817e-486d-40e2-b016-e41caa9e1fae';
  
  const statusesToTest = ['accepted', 'accepted_by_seller', 'assigned_to_rider', 'prepared', 'prepared_by_seller'];
  
  for (const status of statusesToTest) {
    console.log(`Testing status: ${status}`);
    const { data, error } = await supabase
      .from('orders')
      .update({ status: status })
      .eq('id', orderId);
      
    if (error) {
      console.log(`Failed for ${status}:`, error.message);
    } else {
      console.log(`SUCCESS for ${status}`);
    }
  }
}

run();
