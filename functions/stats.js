/**
 * Pure aggregation helper for CivicPulse city-wide statistics.
 *
 * Counts only existing report status values in mutually exclusive buckets.
 * Unknown or additional statuses are captured in `otherStatusCount` so no
 * report is ever dropped or double-counted, and `totalReports` always equals
 * the sum of all status buckets.
 */

const KNOWN_STATUSES = [
  'Reported',
  'Verified',
  'Assigned',
  'Accepted',
  'In progress',
  'Submitted for verification',
  'Resolved',
  'Rejected',
];

function computeCityStats(reportDocs) {
  let reportedCount = 0;
  let verifiedCount = 0;
  let assignedCount = 0;
  let acceptedCount = 0;
  let inProgressCount = 0;
  let submittedForVerificationCount = 0;
  let resolvedCount = 0;
  let rejectedCount = 0;
  let otherStatusCount = 0;

  const categoryCounts = {};
  const departmentCounts = {};

  for (const raw of reportDocs) {
    if (!raw || typeof raw !== 'object') {
      otherStatusCount += 1;
      continue;
    }

    const status = typeof raw.status === 'string' ? raw.status.trim() : '';
    const category =
      typeof raw.category === 'string' ? raw.category.trim() : '';
    const rawDepartment =
      raw.departmentId != null ? raw.departmentId : raw.department;
    const departmentKey =
      typeof rawDepartment === 'string' && rawDepartment.trim().length > 0
        ? rawDepartment.trim().toLowerCase()
        : 'unassigned';

    if (category.length > 0) {
      categoryCounts[category] = (categoryCounts[category] || 0) + 1;
    }

    if (!departmentCounts[departmentKey]) {
      departmentCounts[departmentKey] = {
        total: 0,
        assigned: 0,
        inProgress: 0,
        submittedForVerification: 0,
        resolved: 0,
        rejected: 0,
        other: 0,
      };
    }
    const dept = departmentCounts[departmentKey];
    dept.total += 1;

    switch (status) {
      case 'Reported':
        reportedCount += 1;
        break;
      case 'Verified':
        verifiedCount += 1;
        break;
      case 'Assigned':
        assignedCount += 1;
        dept.assigned += 1;
        break;
      case 'Accepted':
        acceptedCount += 1;
        dept.assigned += 1;
        break;
      case 'In progress':
        inProgressCount += 1;
        dept.inProgress += 1;
        break;
      case 'Submitted for verification':
        submittedForVerificationCount += 1;
        dept.submittedForVerification += 1;
        break;
      case 'Resolved':
        resolvedCount += 1;
        dept.resolved += 1;
        break;
      case 'Rejected':
        rejectedCount += 1;
        dept.rejected += 1;
        break;
      default:
        otherStatusCount += 1;
        dept.other += 1;
        break;
    }
  }

  const totalReports =
    reportedCount +
    verifiedCount +
    assignedCount +
    acceptedCount +
    inProgressCount +
    submittedForVerificationCount +
    resolvedCount +
    rejectedCount +
    otherStatusCount;

  return {
    totalReports,
    reportedCount,
    verifiedCount,
    assignedCount,
    acceptedCount,
    inProgressCount,
    submittedForVerificationCount,
    resolvedCount,
    rejectedCount,
    otherStatusCount,
    categoryCounts,
    departmentCounts,
  };
}

module.exports = {
  KNOWN_STATUSES,
  computeCityStats,
};
