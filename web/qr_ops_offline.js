// Prepares QR Ops to open without a connection. Browsers allow this only on
// HTTPS and on localhost.
(function () {
  if (!('serviceWorker' in navigator)) return;

  const firstFrame = new Promise(resolve =>
    window.addEventListener('flutter-first-frame', resolve, { once: true }));

  window.addEventListener('load', async () => {
    try {
      await navigator.serviceWorker.register('qr_ops_sw.js');
      const { active } = await navigator.serviceWorker.ready;
      await firstFrame;
      // Fonts arrive right after the first frame.
      await new Promise(resolve => setTimeout(resolve, 3000));
      active.postMessage({
        type: 'save-offline-copy',
        urls: performance.getEntriesByType('resource').map(entry => entry.name),
      });
    } catch (error) {
      console.info('QR Ops: modo offline indisponível.', String(error));
    }
  });
})();
