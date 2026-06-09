

async function test() {
  const url = 'https://xuiatdwmbiumrpzhvdky.supabase.co/functions/v1';

  let res = await fetch(`${url}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'dart_test@seller.com', password: 'password123' })
  });
  
  if (res.status !== 200) {
    res = await fetch(`${url}/auth/signup`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'dart_test@seller.com',
        password: 'password123',
        role: 'SELLER',
        shopName: 'Dart Shop'
      })
    });
  }

  const data = await res.json();
  console.log('Login/Signup:', res.status, data);

  if (data.token) {
    const meRes = await fetch(`${url}/auth/me`, {
      method: 'GET',
      headers: { 'Authorization': `Bearer ${data.token}` }
    });
    console.log('Me status:', meRes.status);
    const meData = await meRes.text();
    console.log('Me body:', meData);
  }
}

test();
