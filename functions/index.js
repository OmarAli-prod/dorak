// Sends turn and queue alerts to members' phones while Dorak is closed.
// Deploy: see "Push alerts" in README.md.
const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { logger } = require('firebase-functions');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { queueAlerts, alertText } = require('./alerts');

initializeApp();

const GONE = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

exports.queueAlerts = onDocumentUpdated('machines/{machineId}', async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!after) return;
  const machineId = event.params.machineId;
  const db = getFirestore();

  await Promise.all(
    queueAlerts(before, after).map(async (alert) => {
      const wanted = alert.kind === 'turn' ? 'turnAlerts' : 'queueUpdates';
      const devices = await db
        .collection('pushTokens')
        .where('memberId', '==', alert.memberId)
        .get();
      await Promise.all(
        devices.docs
          .filter((device) => device.get(wanted) !== false)
          .map(async (device) => {
            try {
              await getMessaging().send({
                token: device.get('token'),
                notification: alertText(alert, after.name),
                android: {
                  priority: 'high',
                  // One notification per machine: "It's your turn" replaces "You're next".
                  notification: { tag: `queue-${machineId}` },
                },
              });
            } catch (error) {
              if (GONE.has(error.code)) {
                await device.ref.delete();
              } else {
                logger.warn('Queue alert not sent', { machineId, code: error.code });
              }
            }
          }),
      );
    }),
  );
});
