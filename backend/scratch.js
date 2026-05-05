const prisma = require('./lib/prisma.js');

async function check() {
  const latestAssignments = await prisma.deliveryAssignment.findMany({
    orderBy: { assignedAt: 'desc' },
    take: 5,
    include: { order: true, rider: true }
  });
  console.log("Latest Assignments:", JSON.stringify(latestAssignments, null, 2));

  const onlineRiders = await prisma.rider.findMany({ where: { isOnline: true } });
  console.log("Online Riders:", JSON.stringify(onlineRiders, null, 2));

  const latestOrders = await prisma.order.findMany({
    orderBy: { createdAt: 'desc' },
    take: 5
  });
  console.log("Latest Orders:", JSON.stringify(latestOrders, null, 2));
}

check().then(() => prisma.$disconnect()).catch(e => { console.error(e); prisma.$disconnect(); });
