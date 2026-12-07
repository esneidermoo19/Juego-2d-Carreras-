#!/usr/bin/env python3
"""Genera los archivos de audio de Neon Drag para Godot a partir de audio_data.js (muestras reales)
y de sintesis propia (efectos, sirena, multitud, motores sinteticos). Uso: build_audio.py audio_data.js sounds.json salida/"""
import sys, json, base64, os, random, wave
import numpy as np
from scipy import signal

SR = 32000
src_js, sounds_json, out = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(out + '/engine', exist_ok=True); os.makedirs(out + '/fx', exist_ok=True); os.makedirs(out + '/music', exist_ok=True)
random.seed(7); np.random.seed(7)

def save(path, x, sr=SR):
    x = np.clip(x, -1, 1)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes((x * 32767).astype('<i2').tobytes())

def env_exp(n, v0, v1=0.0001):
    return v0 * (v1 / v0) ** (np.arange(n) / max(1, n - 1))

def osc(kind, freq):  # freq: array de Hz por muestra
    ph = np.cumsum(freq) / SR
    f = ph - np.floor(ph)
    if kind == 'sine': return np.sin(2 * np.pi * ph)
    if kind == 'square': return np.where(f < 0.5, 1.0, -1.0)
    if kind == 'sawtooth': return 2 * f - 1
    if kind == 'triangle': return 4 * np.abs(f - 0.5) - 1
    raise ValueError(kind)

def tone(freq, dur, kind='square', vol=0.15, slide=None):
    n = int(dur * SR)
    fr = np.full(n, freq, float) if slide is None else freq * (slide / freq) ** (np.arange(n) / n)
    return osc(kind, fr) * env_exp(n, vol)

def band(x, f, q):
    bw = f / q
    lo, hi = max(20, f - bw / 2), min(SR / 2 - 100, f + bw / 2)
    sos = signal.butter(2, [lo, hi], 'bandpass', fs=SR, output='sos')
    return signal.sosfilt(sos, x)

def burst(dur, f, vol, kind='band', q=1.0):
    n = int(dur * SR); x = np.random.uniform(-1, 1, n)
    if kind == 'band': x = band(x, f, q)
    else:
        sos = signal.butter(2, min(f, SR / 2 - 100), 'highpass', fs=SR, output='sos'); x = signal.sosfilt(sos, x)
    return x * env_exp(n, vol) * (1.6 if kind == 'band' else 1.0)

def mix(parts, total):
    y = np.zeros(int(total * SR))
    for delay, x in parts:
        i = int(delay * SR); y[i:i + len(x)] += x[:len(y) - i]
    return y

def seamless_noise(f, q, seconds):
    n = int(seconds * SR); x = np.random.uniform(-1, 1, n * 3)
    y = band(x, f, q)[n:2 * n]
    return y / (np.max(np.abs(y)) + 1e-9)

# ---------- Muestras reales ----------
d = json.loads(open(src_js).read()[open(src_js).read().index('{'):open(src_js).read().rindex('}') + 1])
manifest = {'sets': {}, 'bed': None, 'blip': [], 'music': [], 'boo': {}}
for name, arr in d['sets'].items():
    lst = []
    for i, it in enumerate(sorted(arr, key=lambda a: a['f'])):
        p = f'engine/{name}_{i}.wav'; open(f'{out}/{p}', 'wb').write(base64.b64decode(it['b'])); lst.append({'f': it['f'], 'file': p})
    if name == 'bed': manifest['bed'] = lst[0]['file']
    else: manifest['sets'][name] = lst
for i, b in enumerate(d['blip']):
    p = f'fx/blip_{i}.wav'; open(f'{out}/{p}', 'wb').write(base64.b64decode(b)); manifest['blip'].append(p)
for k in ('loop', 'hit'):
    p = f'fx/boo_{k}.wav'; open(f'{out}/{p}', 'wb').write(base64.b64decode(d['boo'][k])); manifest['boo'][k] = p
for i, m in enumerate(d['music']):
    p = f'music/track_{i}.mp3'; open(f'{out}/{p}', 'wb').write(base64.b64decode(m)); manifest['music'].append(p)

# ---------- Motores sintetizados (Compacto y Jaguara) ----------
sounds = json.load(open(sounds_json))
def synth_layer(p, hz, rpm):
    hz = max(2, int(round(hz / 2)) * 2); n = SR  # 1 s, ciclos enteros
    t = np.arange(n * 3)
    def w(kind, f):
        ph = (t * f / SR) % 1.0
        return {'sine': np.sin(2 * np.pi * ph), 'square': np.where(ph < .5, 1., -1.), 'sawtooth': 2 * ph - 1, 'triangle': 4 * np.abs(ph - .5) - 1}[kind]
    x = w(p['w1'], hz) + p['mix2'] * w(p['w2'], hz * p['ratio']) + p['sub'] * w('sine', hz * 0.5) + p.get('h3', 0) * w('sawtooth', hz * 3)
    x = x / (1 + p['mix2'] + p['sub'] + p.get('h3', 0))
    k = p['grit']; x = np.tanh(k * x) / np.tanh(k)
    cut = min(SR / 2 - 200, p['lp'] + rpm * p['lpRange'] + p['lpThr'] * 0.5)
    sos = signal.butter(2, cut, 'lowpass', fs=SR, output='sos'); x = signal.sosfilt(sos, x)[n:2 * n]
    return x / (np.max(np.abs(x)) + 1e-9) * 0.9, hz
for cid in sounds.keys():
    p = sounds[cid]; lst = []
    for i, rpm in enumerate([0, 0.25, 0.5, 0.75, 1.0]):
        x, hz = synth_layer(p, p['base'] + rpm * p['range'], rpm)
        f = f'engine/syn_{cid}_{i}.wav'; save(f'{out}/{f}', x); lst.append({'f': float(hz), 'file': f})
    manifest['sets']['syn_' + cid] = lst

# ---------- Efectos ----------
def fx(name, x): save(f'{out}/fx/{name}.wav', x)
fx('eng_noise', seamless_noise(900, 0.8, 2) * 0.9)
fx('amber', tone(520, .18, 'square', .15)); fx('green', tone(880, .5, 'square', .18))
fx('cash', mix([(0, tone(1200, .08, 'square', .12)), (.08, tone(1600, .12, 'square', .12))], .3))
fx('win', mix([(i * .12, tone(f, .25, 'triangle', .2)) for i, f in enumerate([523, 659, 784, 1047])], .8))
fx('lose', tone(330, .5, 'sawtooth', .15, 110))
fx('jail', mix([(0, tone(220, .25, 'square', .18)), (.25, tone(165, .25, 'square', .18)), (.5, tone(110, .5, 'square', .2))], 1.1))
fx('pickup', mix([(0, tone(700, .1, 'triangle', .2)), (.08, tone(1100, .12, 'triangle', .2)), (.16, tone(1600, .2, 'triangle', .2))], .4))
fx('cuff', mix([(0, tone(1800, .05, 'square', .1)), (.12, tone(1500, .06, 'square', .1))], .25))
fx('ping', tone(2800, .07, 'triangle', .12))
fx('shot', mix([(0, burst(.09, 1800, .35)), (0, tone(240, .1, 'sawtooth', .2, 60))], .15))
fx('crash', mix([(0, burst(.3, 280, .5)), (0, tone(120, .3, 'sawtooth', .25, 40))], .35))
fx('pop', burst(.08, 900, .25)); fx('nitro_start', burst(.25, 2500, .3))
fx('engine_off', mix([(0, burst(.09, 600, .3)), (.16, burst(.1, 450, .22)), (.34, burst(.14, 300, .18))], .5))
for i in range(3):
    base = 2300 + random.random() * 900; n = int(.75 * SR); t = np.arange(n) / SR
    fr = base + (base * .35) * np.clip(t / .5, 0, 1) + 60 * np.sin(2 * np.pi * 22 * t)
    e = np.where(t < .05, env_exp(n, .0001) * 0 + (.0001 * (.16 / .0001) ** (t / .05)), .16 * (.0001 / .16) ** ((t - .05) / .65))
    fx(f'whistle_{i}', np.sin(2 * np.pi * np.cumsum(fr) / SR) * e)
for ln in (1.1, 1.6, 2.2):
    n = int(ln * SR); t = np.arange(n) / SR
    x = band(np.random.uniform(-1, 1, n), 900 + random.random() * 500, .9) * 1.6
    e = np.where(t < .25, .0001 * (1 / .0001) ** (t / .25), (.0001 / 1) ** ((t - .25) / (ln - .25)))
    y = x * e
    parts = [(0.1 + random.random() * ln * .8, burst(.04, 1500 + random.random() * 800, .5, 'band', 1.0)) for _ in range(6)]
    fx(f'cheer_{int(ln * 10)}', np.clip(y + mix(parts, ln), -1, 1) * 0.8)
# barra de la hinchada
ch = np.zeros(int(1.9 * SR))
for i, b in enumerate([0, .32, .64, .96, 1.2, 1.44]):
    hz = 196 if i % 2 else 247; n = int(.26 * SR); t = np.arange(n) / SR
    for k in range(3):
        fr = hz * (1 + k * .012) * (1 + (np.clip(t / .22, 0, 1)) * ((.93 if i % 2 else 1.08) - 1))
        v = band(osc('sawtooth', fr), 900 if i % 2 else 650, 3)
        e = np.where(t < .04, .0001 * (.1 / .0001) ** (t / .04), .1 * (.0001 / .1) ** ((t - .04) / .2))
        a = int((.05 + b) * SR); ch[a:a + n] += v * e * 6
    a = int((b + .1) * SR); c = burst(.05, 1800, .35, 'band', 1.0); ch[a:a + len(c)] += c
fx('chant', np.clip(ch, -1, 1))
fx('tunnel_in', band(np.random.uniform(-1, 1, int(.75 * SR)), 1500, 1.4) * np.linspace(0, 1, int(.75 * SR)) ** 2 * 0.5)
fx('tunnel_out', band(np.random.uniform(-1, 1, int(.75 * SR)), 1500, 1.4) * np.linspace(1, 0, int(.75 * SR)) ** 2 * 0.5)
# bucles continuos
fx('nitro_loop', seamless_noise(1600, .7, 2) * .9)
fx('murmur_a', seamless_noise(430, .7, 4) * .9); fx('murmur_b', seamless_noise(1150, .9, 4) * .9)
n = 35556; t = np.arange(n) / SR; fr = 900 + 320 * np.sin(2 * np.pi * 0.9 * t)
ph = np.cumsum(fr) / SR; ph_end = ph[-1] + fr[-1] / SR; k = round(ph_end) / ph_end
fx('siren_loop', osc('triangle', fr * k) * .9)

fx('turbo_loop', np.sin(2*np.pi*1000*np.arange(SR)/SR)*.5)

# petardeo propio de cada motor (3 variantes)
POP0 = dict(f0=150, f1=38, d=.15, thump=1, body=420, bodyG=1.2, crack=3600, snap=.8, vol=1)
def bang_one(pp, vol):
    d = pp['d']; n = int((d + .1) * SR); t = np.arange(n) / SR
    f0 = pp['f0'] * (.85 + random.random() * .3)
    fr = f0 * (pp['f1'] / f0) ** np.clip(t / (d * .85), 0, 1)
    thump = osc('triangle', fr) * env_exp(n, vol * pp['thump'])[:n] * (t < d + .03)
    return mix([(0, thump), (0, burst(d + .02, pp['body'] * (.8 + random.random() * .5), vol * pp['bodyG'], 'band', 1.1)),
                (0, burst(.05, pp['crack'] * (.85 + random.random() * .3), vol * pp['snap'], 'high'))], d + .12)
pops = json.load(open(os.path.join(os.path.dirname(sounds_json), 'pops.json')))
for cid, pp in pops.items():
    pp = {**POP0, **pp}
    for i in range(3):
        v = min(1.5, 0.85 * pp['vol'] * (1 if i == 0 else .7 + random.random() * .5))
        fx(f'bang_{cid}_{i}', bang_one(pp, v) * .5)
json.dump(manifest, open(out + '/manifest.json', 'w'))
print('ok', len(os.listdir(out + '/fx')), 'fx')
