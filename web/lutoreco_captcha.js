(() => {
  const ids = new WeakMap();
  let loading;
  function loadGoogle() {
    if (window.grecaptcha?.render) return Promise.resolve();
    if (loading) return loading;
    loading = new Promise((resolve, reject) => {
      window.lutoRecaptchaReady = resolve;
      const script = document.createElement('script');
      script.src = 'https://www.google.com/recaptcha/api.js?onload=lutoRecaptchaReady&render=explicit';
      script.async = true;
      script.onerror = reject;
      document.head.appendChild(script);
    }).catch(error => { loading = undefined; throw error; });
    return loading;
  }
  async function mount(element, siteKey, size, callback) {
    try {
      element.textContent = 'Loading CAPTCHA...';
      await loadGoogle();
      for (let i = 0; i < 100 && !element.isConnected; i++) {
        await new Promise(resolve => setTimeout(resolve, 100));
      }
      if (!element.isConnected) return;
      callback(null);
      element.textContent = '';
      const id = window.grecaptcha.render(element, {
        sitekey: siteKey, size,
        callback: token => { if (element.isConnected) callback(token); },
        'expired-callback': () => { if (element.isConnected) callback(null); },
        'error-callback': () => { if (element.isConnected) callback(null); }
      });
      ids.set(element, id);
    } catch (error) {
      if (element.isConnected) {
        callback(null);
        element.textContent = 'CAPTCHA unavailable. Check your internet connection.';
      }
    }
  }
  function reset(element) {
    const id = ids.get(element);
    if (id !== undefined) window.grecaptcha.reset(id);
  }
  window.lutoCaptcha = { mount, reset };
})();
