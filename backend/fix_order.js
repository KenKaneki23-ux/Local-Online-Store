const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function run() {
  // Find the order that starts with 6d8c817e
  const orders = await prisma.order.findMany();
  const order = orders.find(o => o.orderId.startsWith('6d8c817e'));
  
  if (order) {
    console.log('Found order:', order.orderId);
    
    // We can't update delivery_location through Prisma because it's not in the Prisma schema!
    // But wait, Prisma has $executeRaw!
    await prisma.$executeRaw`UPDATE "Order" SET delivery_location = 'POINT(75.818981 26.912433)' WHERE "orderId" = ${order.orderId}`;
    
    // Let's also check if shops is missing shopCoordinates!
    console.log('Updated delivery_location!');
  } else {
    console.log('Order not found!');
  }
}
run().catch(console.error).finally(() => prisma.$disconnect());
