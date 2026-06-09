const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function run() {
  await prisma.seller.create({
    data: {
      sellerId: '9f797812-08bd-4a5d-bdfd-bc62f375e6c3', // ID from test script
      shopName: 'Dart Shop 2',
      address: 'Test Address',
      bankName: 'Test Bank',
      accountNumber: '123456',
      accountHolderName: 'Dart',
      isVerified: true
    }
  });
  console.log('Shop created');
}
run();
