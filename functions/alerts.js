// Pure queue-alert logic, shared by index.js and alerts.test.js.
// Mirrors TurnWatcher in lib/main.dart, which shows the same alerts in-app.

/** Where each member stands on a machine: 0 on it, n when n-th in line. */
function standings(machine) {
  const at = new Map();
  if (!machine) return at;
  if (machine.occupant) at.set(machine.occupant.memberId, 0);
  (machine.waiting || []).forEach((entry, i) => at.set(entry.memberId, i + 1));
  return at;
}

/**
 * Members who moved up between two snapshots of one machine. Joining,
 * leaving and finishing are the member's own actions and stay silent.
 */
function queueAlerts(before, after) {
  const was = standings(before);
  const alerts = [];
  for (const [memberId, place] of standings(after)) {
    const prev = was.get(memberId);
    if (prev === undefined || place >= prev) continue;
    // A turn the member took themselves (skipping a no-show) arrives
    // claimed: no alert. Handed-over turns arrive unclaimed.
    if (place === 0 && after.occupant.claimed !== false) continue;
    alerts.push({ memberId, place, kind: place === 0 ? 'turn' : 'moved' });
  }
  return alerts;
}

/** Notification text; matches the in-app notices. */
function alertText(alert, machineName) {
  if (alert.kind === 'turn') {
    return {
      title: "It's your turn",
      body: `${machineName} is yours. Open Dorak and tap I'm here within 2 min.`,
    };
  }
  return {
    title: alert.place === 1 ? "You're next" : `You're #${alert.place}`,
    body: `In line for ${machineName}.`,
  };
}

module.exports = { standings, queueAlerts, alertText };
