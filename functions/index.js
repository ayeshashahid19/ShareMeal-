// Optional extras. Reservations, delivery verification and certificates do NOT
// depend on these functions: they are enforced by firestore.rules.
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');

initializeApp();
const db = getFirestore();
const GONE = ['messaging/installation-id-not-registered', 'messaging/registration-token-not-registered'];

// Sends a push for every in-app notification.
exports.pushNotification = onDocumentCreated('notifications/{id}', async (event) => {
  const n = event.data.data();
  const devices = await db.collection(`users/${n.userId}/devices`).get();
  if (devices.empty) return;
  const result = await getMessaging().sendEachForMulticast({
    fids: devices.docs.map((d) => d.id),
    notification: { title: n.title, body: n.body },
    data: { type: n.type, refId: n.refId ?? '' },
  });
  // Forget devices that no longer exist.
  await Promise.all(result.responses.map((r, i) =>
    GONE.includes(r.error?.code) ? devices.docs[i].ref.delete() : null));
});

// Tells verified volunteers in the same city about a new delivery task.
exports.announceDelivery = onDocumentCreated('deliveries/{id}', async (event) => {
  const d = event.data.data();
  const volunteers = await db.collection('users')
    .where('role', '==', 'volunteer').where('verificationStatus', '==', 'verified')
    .where('city', '==', d.city).limit(200).get();
  const batch = db.batch();
  volunteers.docs.filter((v) => !v.data().suspended).forEach((v) =>
    // Fixed ID: a retried event cannot notify twice.
    batch.set(db.doc(`notifications/task_${event.params.id}_${v.id}`), {
      userId: v.id, type: 'delivery_available', title: 'New delivery task',
      body: `${d.quantity} ${d.unit} of ${d.donationTitle} needs a volunteer.`,
      refId: event.params.id, read: false, createdBy: 'system', createdAt: FieldValue.serverTimestamp(),
    }));
  await batch.commit();
});

// Closes listings whose pickup deadline has passed.
exports.closeExpiredDonations = onSchedule('every 30 minutes', async () => {
  const snap = await db.collection('donations')
    .where('pickupDeadline', '<', Timestamp.now()).orderBy('pickupDeadline', 'desc').limit(400).get();
  const batch = db.batch();
  snap.docs.filter((d) => d.data().status === 'available').forEach((d) =>
    batch.update(d.ref, { status: 'closed', updatedAt: FieldValue.serverTimestamp() }));
  await batch.commit();
});
