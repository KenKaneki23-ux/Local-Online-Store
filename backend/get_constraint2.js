const { Client } = require('pg');
require('dotenv').config();

async function run() {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) {
    console.error('No DATABASE_URL found!');
    return;
  }

  const client = new Client({ connectionString });
  await client.connect();

  try {
    const res = await client.query(`
      SELECT check_clause 
      FROM information_schema.check_constraints 
      WHERE constraint_name = 'orders_status_check'
    `);
    console.log('Constraint check_clause:', res.rows[0]?.check_clause);
  } catch (err) {
    console.error(err);
  } finally {
    await client.end();
  }
}

run();
