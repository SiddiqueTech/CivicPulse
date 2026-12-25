const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { computeCityStats } = require('./stats');

initializeApp();

/**
 * Recomputes `city_stats/overview` from the `reports` collection.
 *
 * Recomputing from the collection snapshot is completely idempotent across
 * function retries, creates, status updates, and deletes, guaranteeing no
 * report is ever double-counted and that `totalReports` equals the sum of
 * mutually exclusive status counts.
 */
async function recomputeCityStats(db) {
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

  return stats;
}

/**
 * Triggered whenever any report document is created, updated, or deleted.
 * Updates the aggregate-only `city_stats/overview` document so Citizens,
 * Workers, and Admins see accurate real-time city-wide counts without
 * exposing private report documents.
 */
exports.onReportWrittenUpdateCityStats = onDocumentWritten(
  'reports/{reportId}',
  async () => {
    const db = getFirestore();
    await recomputeCityStats(db);
  }
);

exports.recomputeCityStats = recomputeCityStats;
