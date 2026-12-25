// Cầu nối giữa game Flutter và trang chứa nó (cùng tên miền).
(() => {
  const origin = location.origin;
  let callback, last;
  window.mingoHost = {
    emit: (json) => window.parent.postMessage(JSON.parse(json), origin),
    subscribe: (fn) => { callback = fn; if (last) fn(last); },
  };
  addEventListener('message', (e) => {
    if (e.origin !== origin || e.source !== window.parent) return;
    if (!e.data || typeof e.data.type !== 'string' || !e.data.type.startsWith('mingo.')) return;
    last = JSON.stringify(e.data);
    if (callback) callback(last);
  });
})();
