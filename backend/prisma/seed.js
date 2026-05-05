const prisma = require('../lib/prisma');
const bcrypt = require('bcryptjs');

async function main() {
  const hashedPassword = await bcrypt.hash('password123', 10);

  // Create a Seller
  const seller = await prisma.seller.upsert({
    where: { email: 'fresh@store.com' },
    update: {},
    create: {
      email: 'fresh@store.com',
      password: hashedPassword,
      shopName: 'Fresh Mart',
      phone: '1234567890',
      address: '123 Main St, City',
      status: 'ACTIVE',
      rating: 4.5,
    },
  });

  console.log('Created seller:', seller.shopName);

  // Add some products for this seller
  const products = [
    { name: 'Organic Apples', price: 2.99, category: 'Groceries', description: 'Fresh organic apples from the farm.' },
    { name: 'Whole Milk', price: 3.50, category: 'Groceries', description: '1 gallon of whole milk.' },
    { name: 'Sourdough Bread', price: 4.25, category: 'Groceries', description: 'Freshly baked sourdough bread.' },
    { name: 'Avocado', price: 1.50, category: 'Groceries', description: 'Ripe avocado.' },
  ];

  for (const p of products) {
    await prisma.product.create({
      data: {
        ...p,
        sellerId: seller.sellerId,
        isAvailable: true,
      },
    });
  }

  // Create another Seller
  const seller2 = await prisma.seller.upsert({
    where: { email: 'tech@hub.com' },
    update: {},
    create: {
      email: 'tech@hub.com',
      password: hashedPassword,
      shopName: 'Tech Hub',
      phone: '0987654321',
      address: '456 Innovation Ave, City',
      status: 'ACTIVE',
      rating: 4.8,
    },
  });

  console.log('Created seller:', seller2.shopName);

  const techProducts = [
    { name: 'USB-C Cable', price: 15.00, category: 'Electronics', description: 'High-speed charging cable.' },
    { name: 'Wireless Mouse', price: 25.00, category: 'Electronics', description: 'Ergonomic wireless mouse.' },
  ];

  for (const p of techProducts) {
    await prisma.product.create({
      data: {
        ...p,
        sellerId: seller2.sellerId,
        isAvailable: true,
      },
    });
  }

  console.log('Seeding completed successfully.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
