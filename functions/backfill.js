/**
 * One-time admin backfill script to populate `city_stats/overview` from
 * existing documents in the `reports` collection.
 *
 * Usage (with Application Default Credentials or GOOGLE_APPLICATION_CREDENTIALS):
 *   cd functions && npm run backfill
 */
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { computeCityStats } = require('./stats');

async function main() {
  initializeApp();
  const db = getFirestore();

  const snapshot = await db.collection('reports').get();
  const docs = snapshot.docs.map((doc) => doc.data());
  const stats = computeCityStats(docs);

  await db
    .collection('city_stats')
    .doc('overview')
    .set({
      ...stats,
      updatedAt: FieldValue.serverTimestamp(),
    });

  console.log('Successfully updated city_stats/overview:', JSON.stringify(stats, null, 2));
}

main().catch((err) => {
  console.error('Failed to backfill city_stats/overview:', err);
  process.exit(1);
});
