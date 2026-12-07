// Grants the `admin: true` custom claim to a phone-auth user.
//
// Usage (from this folder):
//   npm install firebase-admin
//   GOOGLE_APPLICATION_CREDENTIALS=/path/to/serviceAccountKey.json \
//     node set_admin_claim.js +917213456578
//
// The user must have signed in once (so the Firebase Auth user exists).
// Keep the service account key OUT of the project folder and out of git.
// After running, sign out and back in so the app picks up the new claim.

const admin = require('firebase-admin');

const phone = process.argv[2];
if (!phone) {
  console.error('Usage: node set_admin_claim.js +91XXXXXXXXXX');
  process.exit(1);
}

admin.initializeApp({ credential: admin.credential.applicationDefault() });

admin
  .auth()
  .getUserByPhoneNumber(phone)
  .then((user) =>
    admin.auth().setCustomUserClaims(user.uid, { admin: true }).then(() => user)
  )
  .then((user) => console.log(`admin claim set for ${phone} (uid ${user.uid})`))
  .catch((e) => {
    console.error('Failed:', e.message);
    process.exit(1);
  });
