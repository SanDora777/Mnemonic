const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { logger } = require('firebase-functions');

initializeApp();

// Self-service account deletion (Google Play account deletion policy).
// Removes the user's profile with all subcollections, leaderboard rows,
// today's community chat messages, hosted duel rooms, then the Auth user.
exports.deleteMyAccount = onCall(
  { region: 'europe-west1', timeoutSeconds: 120 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();

    // Leaderboards: /leaderboards/{board}/{periodKey}/{uid}
    const boards = await db.collection('leaderboards').listDocuments();
    for (const board of boards) {
      const periods = await board.listCollections();
      await Promise.all(periods.map((p) => p.doc(uid).delete().catch(() => {})));
    }

    // Community chat messages written by the user.
    const days = await db.collection('global_chat_days').listDocuments();
    for (const day of days) {
      const mine = await day.collection('messages').where('uid', '==', uid).get();
      await Promise.all(mine.docs.map((d) => d.ref.delete()));
    }
    await db.collection('global_chat_mutes').doc(uid).delete().catch(() => {});

    // Duel rooms hosted by the user (with their chat).
    const hosted = await db.collection('duels').where('hostId', '==', uid).get();
    for (const room of hosted.docs) {
      await db.recursiveDelete(room.ref);
    }

    // Profile, synced app data, training history, invites.
    await db.recursiveDelete(db.collection('users').doc(uid));

    await getAuth().deleteUser(uid);
    logger.info('Account deleted', { uid });
    return { ok: true };
  },
);
