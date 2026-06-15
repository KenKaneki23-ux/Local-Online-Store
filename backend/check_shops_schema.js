const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY
);

async function run() {
  const { data: shops, error } = await supabase
    .from('shops')
    .select('*')
    .limit(1);
    
  if (error) {
    console.error('Error fetching shops:', error);
    return;
  }
  
  if (shops && shops.length > 0) {
    console.log('Columns in shops:', Object.keys(shops[0]));
    console.log('Sample shop:', shops[0]);
  } else {
    console.log('No shops found to inspect.');
  }
}

run();
