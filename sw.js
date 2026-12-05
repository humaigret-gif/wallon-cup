// Service worker de la Wallon Cup : affiche les rappels de pronos
self.addEventListener('push', (event) => {
  let d = {};
  try { d = event.data.json(); } catch (_) {}
  event.waitUntil(self.registration.showNotification(d.title || 'Wallon Cup', {
    body: d.body || '',
    icon: '/icon-192.png',
    badge: '/icon-192.png',
    tag: d.tag || 'wallon-cup',
    data: { url: d.url || '/' }
  }));
});
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
    for (const c of list) { if ('focus' in c) return c.focus(); }
    return clients.openWindow((event.notification.data && event.notification.data.url) || '/');
  }));
});
