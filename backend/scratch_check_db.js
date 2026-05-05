const prisma = require('./lib/prisma');

async function check() {
  const customerCount = await prisma.customer.count();
  const sellerCount = await prisma.seller.count();
  const productCount = await prisma.product.count();

  console.log('Customers:', customerCount);
  console.log('Sellers (Shops):', sellerCount);
  console.log('Products:', productCount);

  if (sellerCount === 0) {
    console.log('Database is empty of shops and products.');
  }
}

check()
  .catch(e => console.error(e))
  .finally(() => prisma.$disconnect());
