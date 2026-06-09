const { Client } = require('pg');
require('dotenv').config();

async function run() {
  // Parse Supabase DB URL
  const connectionString = process.env.DATABASE_URL; // Wait, Prisma uses DATABASE_URL
  if (!connectionString) {
    console.error('No DATABASE_URL found!');
    return;
  }

  const client = new Client({ connectionString });
  await client.connect();

  try {
    const res = await client.query(`
      SELECT pg_get_constraintdef(oid) 
      FROM pg_constraint 
      WHERE conname = 'orders_status_check'
    `);
    console.log('Constraint Definition:', res.rows[0]);
  } catch (err) {
    console.error(err);
  } finally {
    await client.end();
  }
}

run();
