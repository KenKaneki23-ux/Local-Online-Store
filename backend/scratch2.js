const prisma = require('./lib/prisma.js');

async function resetRiders() {
  await prisma.rider.updateMany({
    data: { isOnline: false }
  });
  console.log("All riders set to offline.");
}

resetRiders().then(() => prisma.$disconnect());
