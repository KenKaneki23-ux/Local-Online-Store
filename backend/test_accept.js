const http = require('http');
const https = require('https');

async function run() {
  const payload = {
    sub: '51c40de7-6021-4cab-a7ba-e131e7b6f585', // some user id
    role: 'SELLER'
  };
  
  const token = 'header.' + Buffer.from(JSON.stringify(payload)).toString('base64') + '.signature';
  
  const orderId = '6d8c817e-486d-40e2-b016-e41caa9e1fae'; // the order from previous step

  console.log('Sending request to accept order:', orderId);
  
  const res = await fetch(`https://xuiatdwmbiumrpzhvdky.supabase.co/functions/v1/orders/${orderId}/accept-seller`, {
    method: 'PUT',
    headers: {
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({ action: 'ACCEPT' })
  });

  const body = await res.text();
  console.log('Status:', res.status);
  console.log('Response:', body);
}

run();
