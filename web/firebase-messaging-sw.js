
importScripts(
  'https://www.gstatic.com/firebasejs/13.5.1/firebase-app-compat.js'
);

importScripts(
  'https://www.gstatic.com/firebasejs/13.5.1/firebase-messaging-compat.js'
);

firebase.initializeApp({
  apiKey: 'AIzaSyC7uh3dHLnPSm8cRo9lWu_0iOmjBbWxT4c',
  authDomain: 'phuthi-e67a3.firebaseapp.com',
  projectId: 'phuthi-e67a3',
  storageBucket: 'phuthi-e67a3.firebasestorage.app',
  messagingSenderId: '651780260041',
  appId: '1:651780260041:web:e24546ebbcb197936b0d18',
  measurementId: 'G-J7YZZ791TV',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log(
    '[PHUTHI] Background notification received:',
    payload
  );

  const notificationTitle =
    payload.notification?.title || 'PHUTHI Notification';

  const notificationOptions = {
    body: payload.notification?.body || 'You have a new update.',
    icon: '/icons/Icon-192.png',
    data: payload.data || {},
  };

  self.registration.showNotification(
    notificationTitle,
    notificationOptions
  );
});