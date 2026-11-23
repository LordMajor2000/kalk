/**
 * KALK — Tactile Web Audio Synthesizer
 * Generates ultra-clean, subtle physical/mechanical key clicks without external audio files.
 */

class TactileAudio {
  constructor() {
    this.ctx = null;
    this.mode = 'crisp'; // 'crisp' | 'soft' | 'off'
  }

  setMode(mode) {
    this.mode = mode;
  }

  getMode() {
    return this.mode;
  }

  _ensureContext() {
    if (this.mode === 'off') return null;
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return null;
      this.ctx = new AudioCtx();
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  /**
   * Play a tactile sound by type:
   * 'digit' | 'op' | 'equals' | 'delete' | 'tick' | 'copy'
   */
  play(type = 'digit') {
    const ctx = this._ensureContext();
    if (!ctx) return;

    const now = ctx.currentTime;
    const gainScale = this.mode === 'soft' ? 0.45 : 1.0;

    if (type === 'digit') {
      this._click(ctx, now, 1350, 0.018, 0.07 * gainScale, 0.008);
    } else if (type === 'op') {
      this._click(ctx, now, 980, 0.024, 0.085 * gainScale, 0.012);
    } else if (type === 'equals') {
      // Satisfying two-stage mechanical thock
      this._click(ctx, now, 620, 0.038, 0.12 * gainScale, 0.015);
      this._click(ctx, now + 0.016, 1580, 0.02, 0.06 * gainScale, 0.006);
    } else if (type === 'delete') {
      this._click(ctx, now, 480, 0.028, 0.09 * gainScale, 0.014);
    } else if (type === 'tick') {
      this._click(ctx, now, 2100, 0.012, 0.05 * gainScale, 0.004);
    } else if (type === 'copy') {
      this._tone(ctx, now, 880, 0.045, 0.05 * gainScale);
      this._tone(ctx, now + 0.045, 1320, 0.07, 0.045 * gainScale);
    }
  }

  _click(ctx, startTime, freq, duration, volume, noiseDur) {
    // Short filtered noise burst (physical keycap contact)
    const bufferSize = Math.max(1, Math.floor(ctx.sampleRate * noiseDur));
    const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < bufferSize; i++) {
      data[i] = (Math.random() * 2 - 1) * Math.exp(-i / (bufferSize * 0.35));
    }

    const noise = ctx.createBufferSource();
    noise.buffer = buffer;

    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(freq, startTime);
    filter.Q.setValueAtTime(2.2, startTime);

    const nGain = ctx.createGain();
    nGain.gain.setValueAtTime(volume, startTime);
    nGain.gain.exponentialRampToValueAtTime(0.0008, startTime + noiseDur);

    noise.connect(filter);
    filter.connect(nGain);
    nGain.connect(ctx.destination);
    noise.start(startTime);

    // Subtle body resonance
    const osc = ctx.createOscillator();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(freq * 0.42, startTime);
    osc.frequency.exponentialRampToValueAtTime(freq * 0.18, startTime + duration);

    const oGain = ctx.createGain();
    oGain.gain.setValueAtTime(volume * 0.55, startTime);
    oGain.gain.exponentialRampToValueAtTime(0.0008, startTime + duration);

    osc.connect(oGain);
    oGain.connect(ctx.destination);
    osc.start(startTime);
    osc.stop(startTime + duration + 0.005);
  }

  _tone(ctx, startTime, freq, duration, volume) {
    const osc = ctx.createOscillator();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(freq, startTime);

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(volume, startTime);
    gain.gain.exponentialRampToValueAtTime(0.0008, startTime + duration);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(startTime);
    osc.stop(startTime + duration + 0.005);
  }
}

export const audio = new TactileAudio();
