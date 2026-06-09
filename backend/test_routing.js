require('dotenv').config();

async function run() {
  const origin = '23.2599,77.4126';
  const dest = '23.2293,77.3940';
  const token = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6IjA3ZjcwNzdjLWUxMGYtNDQwNS04OGVkLTEyM2IzMGQ4MjM1NCIsInJvbGUiOiJyaWRlciIsImlhdCI6MTcwMzYwMzQ1Nn0.abc';

  try {
    const response = await fetch(`${process.env.SUPABASE_URL}/functions/v1/routing/route?origin=${origin}&destination=${dest}`, {
      headers: {
        'Authorization': `Bearer ${token}`
      }
    });
    const data = await response.json();
    console.log('Status:', response.status);
    console.log('Response:', data);
  } catch (err) {
    console.error(err);
  }
}

run();
