// Tells the app whether it can suggest installing QR Ops on this device.
(function () {
  const INSTALLED_KEY = 'qr-ops-installed';
  const agent = navigator.userAgent;
  // iPads identify themselves as Macs, but only they have a touch screen.
  const isIos = /iPhone|iPad|iPod/.test(agent) ||
    (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1);
  const isAndroid = /Android/.test(agent);
  // Browsers inside other apps cannot install anything.
  const isInsideApp = /Instagram|FBAN|FBAV|FB_IAB|; wv\)/.test(agent);

  let prompt = null;
  let installed = false;
  let listener = () => {};

  const remember = value => {
    installed = value;
    try {
      if (value) localStorage.setItem(INSTALLED_KEY, '1');
      else localStorage.removeItem(INSTALLED_KEY);
    } catch (_) { /* Storage may be blocked. */ }
  };
  try {
    installed = localStorage.getItem(INSTALLED_KEY) === '1';
  } catch (_) { /* Storage may be blocked. */ }

  const isOpenAsApp = () => navigator.standalone === true ||
    ['standalone', 'fullscreen', 'minimal-ui']
      .some(mode => matchMedia(`(display-mode: ${mode})`).matches);

  window.qrOpsInstallState = () => {
    if (!isIos && !isAndroid) return 'none';
    if (isOpenAsApp() || installed) return 'none';
    if (isInsideApp) return 'inside-app';
    if (isIos) return 'ios';
    return prompt ? 'ready' : 'android';
  };

  window.qrOpsOnInstallChange = callback => { listener = callback; };

  // Resolves to whether the person accepted.
  window.qrOpsInstall = async () => {
    if (!prompt) return false;
    const current = prompt;
    prompt = null; // Each one can be shown only once.
    await current.prompt();
    const { outcome } = await current.userChoice;
    if (outcome === 'accepted') remember(true);
    listener();
    return outcome === 'accepted';
  };

  window.addEventListener('beforeinstallprompt', event => {
    if (!isAndroid) return;
    event.preventDefault();
    prompt = event;
    remember(false); // Offered only while the app is not installed.
    listener();
  });

  window.addEventListener('appinstalled', () => {
    prompt = null;
    remember(true);
    listener();
  });

  if (isAndroid && navigator.getInstalledRelatedApps) {
    navigator.getInstalledRelatedApps().then(apps => {
      if (apps.length === 0) return;
      remember(true);
      listener();
    }).catch(() => {});
  }
})();
