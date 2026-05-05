const axios = require('axios');

async function testSignup() {
  try {
    const res = await axios.post('http://localhost:3000/api/auth/signup', {
      email: 'test5@seller.com',
      password: 'testpassword',
      role: 'SELLER',
      shopName: 'Test Shop',
      phone: '1234567890',
      address: '123 Test St'
    });
    console.log(res.data);
  } catch (error) {
    if (error.response) {
      console.error(error.response.data);
    } else {
      console.error(error.message);
    }
  }
}
testSignup();
