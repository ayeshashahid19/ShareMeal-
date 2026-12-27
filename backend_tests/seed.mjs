// Fills the LOCAL emulators with demo accounts and data. It can never touch a
// real project: the emulator addresses and the "demo-" project are fixed here.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';

process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
const { initializeApp } = await import('firebase-admin/app');
const { getAuth } = await import('firebase-admin/auth');
const { getFirestore, FieldValue, Timestamp, GeoPoint } = await import('firebase-admin/firestore');
const projectId = 'demo-sharemeal';
initializeApp({ projectId });
const auth = getAuth(), db = getFirestore();

for (const url of [
  `http://127.0.0.1:8080/emulator/v1/projects/${projectId}/databases/(default)/documents`,
  `http://127.0.0.1:9099/emulator/v1/projects/${projectId}/accounts`,
]) await fetch(url, { method: 'DELETE' });

// A random password, kept in a git-ignored file on this computer only.
const file = '.demo-accounts.json';
const password = existsSync(file)
  ? JSON.parse(readFileSync(file)).password
  : `demo${randomBytes(5).toString('hex')}7`;

const now = FieldValue.serverTimestamp();
const people = {
  restaurant: { name: 'Ayesha Khan', organizationName: 'Green Bowl Kitchen', registrationNumber: 'PFA-10422', phone: '0300 1234567', address: '12 Main Boulevard', area: 'Gulberg', city: 'Lahore', location: new GeoPoint(31.5165, 74.3508) },
  ngo: { name: 'Bilal Ahmed', organizationName: 'Umeed Foundation', registrationNumber: 'NGO-2217', phone: '0301 7654321', address: '8 Ferozepur Road', area: 'Ichhra', city: 'Lahore', location: new GeoPoint(31.5310, 74.3180) },
  // One delivery short of a certificate, to demonstrate reaching 50.
  volunteer: { name: 'Sana Malik', phone: '0302 1112233', address: '3 Canal View', city: 'Lahore', location: new GeoPoint(31.5200, 74.3400), verifiedDeliveries: 49 },
  admin: { name: 'ShareMeal Admin', city: 'Lahore' },
  newngo: { role: 'ngo', name: 'Hina Tariq', organizationName: 'Roshni Trust', registrationNumber: 'NGO-3090', phone: '0303 9988776', address: '21 Mall Road', city: 'Lahore', verificationStatus: 'pending' },
};
const ids = {};
for (const [key, p] of Object.entries(people)) {
  const email = `${key}@sharemeal.test`;
  const { uid } = await auth.createUser({ email, password });
  ids[key] = uid;
  await db.doc(`users/${uid}`).set({
    role: key, email, area: '', description: '', phone: '', address: '', organizationName: '', registrationNumber: '',
    location: null, verificationStatus: 'verified', verificationNote: null, verificationDocPath: null, suspended: false,
    verifiedDeliveries: 0, lastVerifiedDeliveryId: null, createdAt: now, updatedAt: now, ...p,
  });
}
const hours = (h) => Timestamp.fromMillis(Date.now() + h * 3600e3);
const food = [
  ['Chicken biryani', 'Cooked meals', 40, 'meals', 'Freshly cooked, packed in single portions.', 'Keep hot above 60 °C', 'None', 31.5165, 74.3508],
  ['Whole wheat bread', 'Bakery', 25, 'packs', 'Baked this morning.', 'Dry place, room temperature', 'Gluten', 31.5204, 74.3587],
  ['Mixed vegetables', 'Fruit & vegetables', 18, 'kg', 'Carrots, potatoes and spinach.', 'Cool and dry', 'None', 31.4697, 74.2728],
];
for (const [i, [title, category, q, unit, description, storage, allergens, lat, lng]] of food.entries()) {
  await db.doc(`donations/demo${i + 1}`).set({
    restaurantId: ids.restaurant, restaurantName: people.restaurant.organizationName, title, category, description,
    totalQuantity: q, availableQuantity: q, reservedQuantity: 0, deliveredQuantity: 0, unit, storage, allergens,
    preparedAt: hours(-1), pickupDeadline: hours(8 + i * 6), expiresAt: hours(12 + i * 6), imageUrl: null,
    address: people.restaurant.address, area: 'Gulberg', city: 'Lahore', location: new GeoPoint(lat, lng),
    status: 'available', lastRequestId: null, createdAt: now, updatedAt: now,
  });
}
writeFileSync(file, JSON.stringify({ password, emails: Object.keys(people).map((k) => `${k}@sharemeal.test`) }, null, 2));
console.log(`Demo data ready. Sign-in details: backend_tests/${file}`);
process.exit(0);
