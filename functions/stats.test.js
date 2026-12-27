const test = require('node:test');
const assert = require('node:assert/strict');
const { computeCityStats } = require('./stats');

test('aggregates Citizen A (3) and Citizen B (5) into 8 city-wide reports without PII', () => {
  const reports = [
    { citizenId: 'A', citizenName: 'Alice', status: 'Reported', category: 'Water Supply', departmentId: 'water' },
    { citizenId: 'A', citizenName: 'Alice', status: 'In progress', category: 'Roads', departmentId: 'roads' },
    { citizenId: 'A', citizenName: 'Alice', status: 'Resolved', category: 'Water Supply', departmentId: 'water' },
    { citizenId: 'B', citizenName: 'Bob', status: 'Verified', category: 'Electricity', departmentId: 'electricity' },
    { citizenId: 'B', citizenName: 'Bob', status: 'Assigned', category: 'Roads', departmentId: 'roads' },
    { citizenId: 'B', citizenName: 'Bob', status: 'Accepted', category: 'Sanitation', departmentId: 'sanitation' },
    { citizenId: 'B', citizenName: 'Bob', status: 'Submitted for verification', category: 'Water Supply', departmentId: 'water' },
    { citizenId: 'B', citizenName: 'Bob', status: 'Rejected', category: 'Gas', departmentId: 'gas' },
  ];

  const stats = computeCityStats(reports);

  assert.equal(stats.totalReports, 8);
  assert.equal(stats.reportedCount, 1);
  assert.equal(stats.verifiedCount, 1);
  assert.equal(stats.assignedCount, 1);
  assert.equal(stats.acceptedCount, 1);
  assert.equal(stats.inProgressCount, 1);
  assert.equal(stats.submittedForVerificationCount, 1);
  assert.equal(stats.resolvedCount, 1);
  assert.equal(stats.rejectedCount, 1);
  assert.equal(stats.otherStatusCount, 0);

  const sum =
    stats.reportedCount +
    stats.verifiedCount +
    stats.assignedCount +
    stats.acceptedCount +
    stats.inProgressCount +
    stats.submittedForVerificationCount +
    stats.resolvedCount +
    stats.rejectedCount +
    stats.otherStatusCount;
  assert.equal(sum, stats.totalReports);

  // Verify no personal information is included in the aggregate payload.
  const serialized = JSON.stringify(stats);
  assert.equal(serialized.includes('Alice'), false);
  assert.equal(serialized.includes('Bob'), false);
  assert.equal(serialized.includes('citizenId'), false);
  assert.equal(serialized.includes('citizenName'), false);
});

test('handles unknown statuses and status updates accurately and idempotently', () => {
  const reports = [
    { status: 'Submitted for verification', departmentId: 'water' },
    { status: 'CustomStatus', departmentId: 'roads' },
    null,
  ];

  const first = computeCityStats(reports);
  const second = computeCityStats(reports);
  assert.deepEqual(first, second);
  assert.equal(first.totalReports, 3);
  assert.equal(first.submittedForVerificationCount, 1);
  assert.equal(first.otherStatusCount, 2);

  reports[0].status = 'Resolved';
  const updated = computeCityStats(reports);
  assert.equal(updated.totalReports, 3);
  assert.equal(updated.submittedForVerificationCount, 0);
  assert.equal(updated.resolvedCount, 1);
  assert.equal(updated.otherStatusCount, 2);
});
