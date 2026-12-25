// Ghi âm micro thành WAV 16 kHz, 16-bit, mono (định dạng máy chủ chấm điểm nhận).
(() => {
  const RATE = 16000;
  let session = null;

  async function start(onLevel) {
    if (!navigator.mediaDevices) throw new Error('Micro cần trang HTTPS');
    // Tạo AudioContext trước khi chờ quyền: Safari chỉ cho chạy trong lúc chạm.
    const ctx = new (window.AudioContext || window.webkitAudioContext)();
    const s = { ctx, chunks: [], stream: null };
    try {
      const resumed = ctx.resume();
      s.stream = await navigator.mediaDevices.getUserMedia({
        audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true },
      });
      await resumed;
      await ctx.audioWorklet.addModule('recorder-worklet.js');
      const node = new AudioWorkletNode(ctx, 'mingo-capture', { numberOfOutputs: 1 });
      let n = 0;
      node.port.onmessage = ({ data }) => {
        s.chunks.push(data);
        if (++n % 16) return;
        let sum = 0;
        for (const v of data) sum += v * v;
        // Thang 0–120 giống flutter_sound để thanh sóng âm hiển thị như app.
        onLevel(Math.max(0, 120 + 20 * Math.log10(Math.sqrt(sum / data.length) || 1e-6)));
      };
      ctx.createMediaStreamSource(s.stream).connect(node);
      node.connect(ctx.destination); // đầu ra im lặng, chỉ để Safari chịu chạy node
      session = s;
    } catch (e) {
      close(s);
      throw e;
    }
  }

  function close(s) {
    if (s.stream) s.stream.getTracks().forEach((t) => t.stop());
    s.ctx.close();
  }

  async function stop() {
    const s = session;
    session = null;
    if (!s) return '';
    const rate = s.ctx.sampleRate;
    close(s);
    const length = s.chunks.reduce((sum, c) => sum + c.length, 0);
    if (!length) return '';
    const off = new OfflineAudioContext(1, Math.ceil((length * RATE) / rate), RATE);
    const input = off.createBuffer(1, length, rate);
    let at = 0;
    for (const c of s.chunks) { input.getChannelData(0).set(c, at); at += c.length; }
    const src = off.createBufferSource();
    src.buffer = input;
    src.connect(off.destination);
    src.start();
    return base64(wav((await off.startRendering()).getChannelData(0)));
  }

  function wav(samples) {
    const view = new DataView(new ArrayBuffer(44 + samples.length * 2));
    const text = (at, t) => [...t].forEach((c, i) => view.setUint8(at + i, c.charCodeAt(0)));
    text(0, 'RIFF'); view.setUint32(4, 36 + samples.length * 2, true); text(8, 'WAVEfmt ');
    view.setUint32(16, 16, true); view.setUint16(20, 1, true); view.setUint16(22, 1, true);
    view.setUint32(24, RATE, true); view.setUint32(28, RATE * 2, true);
    view.setUint16(32, 2, true); view.setUint16(34, 16, true);
    text(36, 'data'); view.setUint32(40, samples.length * 2, true);
    samples.forEach((v, i) => view.setInt16(44 + i * 2, Math.max(-1, Math.min(1, v)) * 0x7fff, true));
    return new Uint8Array(view.buffer);
  }

  function base64(bytes) {
    let s = '';
    for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return btoa(s);
  }

  window.mingoRecorder = { start, stop };
})();
