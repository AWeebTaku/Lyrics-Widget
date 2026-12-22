// The canvas visualizer styles (plasmoid/contents/ui/viz/styles.js), run against a recording stand-in for the canvas:
// every style must run on silence, loud music and odd sizes without an error or a NaN, draw something when the music is
// loud, and the spark styles must catch every beat even when the canvas paints less often than the analysis updates.
const fs = require('fs'), path = require('path'), vm = require('vm')
const assert = require('assert')
const file = path.join(__dirname, '..', 'plasmoid/contents/ui/viz/styles.js')
const src = fs.readFileSync(file, 'utf8')

function load(extra = '') {
    const sb = { Date: { now: () => sb.T }, Math, T: 0, g: 0 }
    vm.createContext(sb)
    vm.runInContext(src.replace('for (let j = 0; j < k; ++j) {', 'g++; for (let j = 0; j < k; ++j) {') + extra, sb)
    return sb
}
function mockCtx() {
    const log = { draws: 0, bad: [] }
    const props = {}, grad = { addColorStop() {} }
    const chk = (k, a) => a.forEach((v, i) => { if (typeof v === 'number' && !isFinite(v)) log.bad.push(k + ' arg' + i + '=' + v) })
    const ctx = new Proxy({}, {
        get(_, k) {
            if (k in props) return props[k]
            if (k === 'createLinearGradient' || k === 'createRadialGradient') return (...a) => { chk(k, a); return grad }
            return (...a) => { if (['stroke', 'fill', 'fillRect', 'strokeRect'].includes(k)) log.draws++; chk(k, a) }
        },
        set(_, k, v) { if (typeof v === 'number' && !isFinite(v)) log.bad.push('set ' + k + '=' + v); props[k] = v; return true }
    })
    return { ctx, log }
}
function canvas(n, w, h, level, flags = {}) {
    const values = Array.from({ length: n }, (_, i) => level(i, n) * h)
    const bw = Math.max(1, Math.floor(w / Math.max(1, n) * 0.6))
    return Object.assign({ width: w, height: h, values, peaks: values.map(v => Math.min(h, v * 1.1)), barCount: n, barWidth: bw,
        spacing: n > 1 ? (w - n * bw) / (n - 1) : 0, blockHeight: 4, blockSpacing: 2, gradient: 'red', colors: ['#f00', '#0f0', '#00f'],
        bass: 1, beat: 1, reduced: false, byLevel: false, spin: true, ribbonCurve: 0.5, ribbonFull: 0 }, flags)
}

const styles = ['peakBars', 'ledMeter', 'mountain', 'scope', 'pixelMatrix', 'floatingDots', 'techLine', 'radialBurst', 'pulseOrb',
    'ribbon', 'sparkles', 'gravitySparks', 'orbitRing', 'stereoScope', 'crtScope', 'silkRibbon']
const levels = { silence: () => 0, loud: i => 0.4 + 0.6 * Math.abs(Math.sin(i)), full: () => 1 }
const sizes = [[64, 340, 150], [1, 340, 150], [2, 340, 150], [24, 20, 10], [128, 1360, 150], [48, 200, 400], [8, 100, 1]]
for (const name of styles) {
    const sb = load()
    assert.strictEqual(typeof sb[name], 'function', name + ' is missing')
    for (const [ln, level] of Object.entries(levels)) for (const [n, w, h] of sizes) for (const flags of [{}, { reduced: true }, { byLevel: true }, { spin: false }]) {
        const { ctx, log } = mockCtx()
        const c = canvas(n, w, h, level, flags)
        for (let f = 0; f < 6; ++f) sb[name](ctx, c)
        const where = `${name} ${ln} ${n}x${w}x${h} ${JSON.stringify(flags)}`
        assert.deepStrictEqual(log.bad, [], where + ': not a number')
        if (ln === 'loud' && n >= 8) assert.ok(log.draws > 0, where + ': drew nothing')
    }
}

// sparks: a beat is 1 for one analysis frame and decays over ~0.2 s; the canvas may paint only every few frames
for (const every of [1, 2, 3, 4]) {
    const sb = load('\nthis.step = (c) => stepParticles(c, false)')
    let beats = 0
    for (let f = 0; f < 600; ++f) {
        sb.T = f * 16.67
        const since = sb.T % 500
        const beat = since < 16.67 ? 1 : Math.exp(-since / 220)
        if (beat === 1) ++beats
        if (f % every === every - 1 || every === 1) sb.step(canvas(32, 300, 150, () => 0.4, { beat, bass: 0.8 }))
    }
    assert.strictEqual(sb.g, beats, `sparks caught ${sb.g} of ${beats} beats when painting every ${every} frame(s)`)
}
console.log('viz: ok')

// the look of the spark styles is the original one: faint bars under the sparks (only the beat catching was fixed)
{
    const body = src.slice(src.indexOf('function particles('), src.indexOf('function sparkles('))
    assert.ok(/ctx\.globalAlpha = 0\.35/.test(body), 'the bars under the sparks are drawn at 35 % opacity, as in the original look')
}
console.log('viz: original spark look ok')
