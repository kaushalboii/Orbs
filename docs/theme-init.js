(function () {
  try {
    var pref = localStorage.getItem('orbs-appearance') || 'system';
    var dark = pref === 'dark' || (pref === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches);
    document.documentElement.setAttribute('data-theme', dark ? 'dark' : 'light');
    document.documentElement.setAttribute('data-appearance', pref);
  } catch (e) {}
})();
