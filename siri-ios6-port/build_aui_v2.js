// Rebuilds a standalone AssistantUI dylib from the iOS 6.1.3 dyld_shared_cache (armv7)
const fs = require('fs');
const ROOT = 'C:\\path\\to\\siri-ios6-port\\';
const cache = fs.readFileSync(ROOT + 'dyld_shared_cache_armv7');
const mapOff = cache.readUInt32LE(16), mapCnt = cache.readUInt32LE(20);
const imgOff = cache.readUInt32LE(24), imgCnt = cache.readUInt32LE(28);
const maps = [];
for (let i = 0; i < mapCnt; i++) {
  const o = mapOff + i * 32;
  maps.push({ addr: Number(cache.readBigUInt64LE(o)), size: Number(cache.readBigUInt64LE(o + 8)), fo: Number(cache.readBigUInt64LE(o + 16)) });
}
function a2f(a) {
  for (const m of maps) if (a >= m.addr && a < m.addr + m.size) return m.fo + (a - m.addr);
  return -1;
}
function findImage(path) {
  for (let i = 0; i < imgCnt; i++) {
    const o = imgOff + i * 32;
    const addr = Number(cache.readBigUInt64LE(o));
    const po = cache.readUInt32LE(o + 24);
    const end = cache.indexOf(0, po);
    if (cache.toString('latin1', po, end) === path) return addr;
  }
  throw new Error('image not found ' + path);
}
function parseMacho(addr) {
  const base = a2f(addr);
  const ncmds = cache.readUInt32LE(base + 16), sizeofcmds = cache.readUInt32LE(base + 20);
  const r = { base, ncmds, sizeofcmds, segs: {}, cmds: [] };
  let p = base + 28;
  for (let i = 0; i < ncmds; i++) {
    const cmd = cache.readUInt32LE(p), size = cache.readUInt32LE(p + 4);
    const c = { cmd, size, pos: p - base };
    if (cmd === 1) {
      const name = cache.toString('latin1', p + 8, p + 24).replace(/\0.*$/, '');
      const s = { name, lcpos: p - base, vmaddr: cache.readUInt32LE(p + 24), vmsize: cache.readUInt32LE(p + 28), fileoff: cache.readUInt32LE(p + 32), filesize: cache.readUInt32LE(p + 36), nsects: cache.readUInt32LE(p + 48), idx: Object.keys(r.segs).length, sects: [] };
      for (let k = 0; k < s.nsects; k++) {
        const sp = p + 56 + k * 68;
        s.sects.push({ name: cache.toString('latin1', sp, sp + 16).replace(/\0.*$/, ''), pos: sp - base, addr: cache.readUInt32LE(sp + 32), size: cache.readUInt32LE(sp + 36), offset: cache.readUInt32LE(sp + 40) });
      }
      r.segs[name] = s;
    }
    r.cmds.push(c);
    p += size;
  }
  return r;
}
function readUleb(b, p) { let v = 0, sh = 0, x; do { x = b[p++]; v += (x & 0x7f) * Math.pow(2, sh); sh += 7; } while (x & 0x80); return [v, p]; }
function uleb(v) { const o = []; do { let b = v & 0x7f; v = Math.floor(v / 128); if (v) b |= 0x80; o.push(b); } while (v); return o; }
// walk bind opcodes: returns {bound:Set(offsets in seg1), ops:[{bytes, isDone}]}
function walkBind(b) {
  const ops = [], bound = new Set();
  let p = 0, seg = 0, off = 0;
  while (p < b.length) {
    const s = p, op = b[p] & 0xf0, imm = b[p] & 0xf;
    p++;
    let isDone = false;
    switch (op) {
      case 0x00: isDone = true; break;
      case 0x10: case 0x30: case 0x50: case 0xb0: break;
      case 0x20: case 0x60: case 0x70: case 0x80: case 0xa0: { const r = readUleb(b, p); p = r[1]; if (op === 0x70) { seg = imm; off = r[0]; } else if (op === 0x80) off += r[0]; else if (op === 0xa0) { if (seg === 1) bound.add(off); off += 4 + r[0]; } break; }
      case 0x40: while (b[p++] !== 0); break;
      case 0x90: if (seg === 1) bound.add(off); off += 4; break;
      case 0xc0: { let r = readUleb(b, p); const cnt = r[0]; r = readUleb(b, r[1]); p = r[1]; for (let k = 0; k < cnt; k++) { if (seg === 1) bound.add(off); off += 4 + r[0]; } break; }
      default: throw new Error('bad bind op ' + op);
    }
    if (op === 0xb0) { if (seg === 1) bound.add(off); off += 4 + imm * 4; }
    ops.push({ bytes: b.slice(s, p), isDone });
  }
  return { ops, bound };
}

function parseTrie(b) {
  const out = [];
  (function walk(off, prefix) {
    let [tsz, p] = readUleb(b, off);
    if (tsz) {
      let [flags, q] = readUleb(b, p);
      if (flags & 0x8) throw new Error('reexport not supported'); // re-export
      let [addr, q2] = readUleb(b, q);
      if (flags & 0x10) { throw new Error('stub-resolver not supported'); }
      out.push({ name: prefix, flags, addr });
    }
    p = off + (tsz ? 0 : 0);
    let [t2, p2] = readUleb(b, off); p2 += tsz;
    const cnt = b[p2++];
    for (let i = 0; i < cnt; i++) {
      let s = ''; while (b[p2] !== 0) s += String.fromCharCode(b[p2++]); p2++;
      let [co, p3] = readUleb(b, p2); p2 = p3;
      walk(co, prefix + s);
    }
  })(0, '');
  return out;
}
function buildTrie(list) {
  const root = [0x00, list.length];
  const nodes = [];
  const labels = list.map(e => Buffer.from(e.name, 'latin1'));
  let rootSize = 2 + labels.reduce((a, l) => a + l.length + 1 + 3, 0);
  let pos = rootSize;
  const children = [];
  list.forEach((e, i) => {
    const info = Buffer.from([...uleb(e.flags), ...uleb(e.addr)]);
    const node = Buffer.from([info.length, ...info, 0x00]);
    children.push({ off: pos, node });
    pos += node.length;
  });
  const parts = [Buffer.from(root)];
  labels.forEach((l, i) => {
    const o = children[i].off;
    parts.push(l, Buffer.from([0]), Buffer.from([(o & 0x7f) | 0x80, ((o >> 7) & 0x7f) | 0x80, (o >> 14) & 0x7f]));
  });
  children.forEach(c => parts.push(c.node));
  return Buffer.concat(parts);
}
const target = '/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI';
const mh = parseMacho(findImage(target));
const objc = parseMacho(findImage('/usr/lib/libobjc.A.dylib'));
const mn = objc.segs['__TEXT'].sects.find(s => s.name === '__objc_methname');
const selLo = mn.addr, selHi = mn.addr + mn.size;
console.log('libobjc methname', selLo.toString(16), selHi.toString(16));

const T = mh.segs['__TEXT'], D = mh.segs['__DATA'], L = mh.segs['__LINKEDIT'];
const oT = T.vmaddr, oD = D.vmaddr;
const textData = Buffer.from(cache.slice(mh.base, mh.base + T.filesize));
const dataData = Buffer.from(cache.slice(a2f(D.vmaddr), a2f(D.vmaddr) + D.filesize));

// dyld info
const di = mh.cmds.find(c => c.cmd === 0x22 || c.cmd === 0x80000022);
const [rebOff, rebSz, bindOff, bindSz, , , lazyOff, lazySz, expOff, expSz] = Array.from({ length: 10 }, (_, i) => cache.readUInt32LE(mh.base + di.pos + 8 + i * 4));
const bindBuf = cache.slice(bindOff, bindOff + bindSz), lazyBuf = cache.slice(lazyOff, lazyOff + lazySz);
const wb = walkBind(bindBuf), wl = walkBind(lazyBuf);
const bound = new Set([...wb.bound, ...wl.bound]);
console.log('bound slots', bound.size);
// ---- image/symbol resolver over the whole cache
const imgs = [];
for (let i = 0; i < imgCnt; i++) { const o = imgOff + i * 32; const addr = Number(cache.readBigUInt64LE(o)); const po = cache.readUInt32LE(o + 24); imgs.push({ addr, path: cache.toString('latin1', po, cache.indexOf(0, po)), m: null, syms: null }); }
function ownerOf(v) {
  for (const im of imgs) {
    if (!im.m) im.m = parseMacho(im.addr);
    for (const s of Object.values(im.m.segs)) if (s.name !== '__LINKEDIT' && v >= s.vmaddr && v < s.vmaddr + s.vmsize) return { im, seg: s.name };
  }
  return null;
}
function symsOf(im) {
  if (im.syms) return im.syms;
  const m = im.m, map = new Map();
  const sy = m.cmds.find(c => c.cmd === 2);
  const [so, ns, sto] = [cache.readUInt32LE(m.base + sy.pos + 8), cache.readUInt32LE(m.base + sy.pos + 12), cache.readUInt32LE(m.base + sy.pos + 16)];
  for (let i = 0; i < ns; i++) {
    const p = so + i * 12, nt = cache[p + 4];
    if ((nt & 0x0f) !== 0x0f) continue;
    const nm = cache.toString('latin1', sto + cache.readUInt32LE(p), cache.indexOf(0, sto + cache.readUInt32LE(p)));
    const val = cache.readUInt32LE(p + 8);
    map.set(val, nm); map.set(val & ~1, nm);
  }
  im.syms = map; return map;
}
const sectOfSlot = (off) => D.sects.find(s => oD + off >= s.addr && oD + off < s.addr + s.size);
// merged bind stream (lazy -> non-lazy) + reconstructed binds
const bindOut = [0x51];
for (const o of wb.ops) if (!o.isDone) bindOut.push(...o.bytes);
bindOut.push(0x51);
for (const o of wl.ops) if (!o.isDone) bindOut.push(...o.bytes);

const selMap = new Map(); // cache addr -> pool offset
let pool = [];
const classify = [];
let other = 0, newBinds = 0, unresolved = [];
for (let off = 0; off < dataData.length; off += 4) {
  const v = dataData.readUInt32LE(off);
  if (bound.has(off)) { classify.push('b'); continue; }
  if (v >= oT && v < oT + T.vmsize) classify.push('t');
  else if (v >= oD && v < oD + D.vmsize) classify.push('d');
  else if (v >= 0x30000000 && v < 0x40000000) {
    other++;
    const ow = ownerOf(v), sn = (sectOfSlot(off) || {}).name;
    if (ow && ow.seg === '__TEXT' && (sn === '__objc_selrefs' || sn === '__objc_const')) {
      if (!selMap.has(v)) { const f = a2f(v), e = cache.indexOf(0, f); selMap.set(v, pool.length); for (let k = f; k <= e; k++) pool.push(cache[k]); }
      classify.push('s');
    } else {
      const nm = ow ? symsOf(ow.im).get(v) : null;
      if (nm) {
        bindOut.push(0x3e, 0x40, ...Buffer.from(nm, 'latin1'), 0, 0x51, 0x71, ...uleb(off), 0x90);
        newBinds++; classify.push('y');
      } else { unresolved.push([sn, off.toString(16), v.toString(16), ow ? ow.im.path.split('/').pop() + ow.seg : '?']); classify.push('u'); }
    }
  } else classify.push('n');
}
bindOut.push(0x00);
console.log('new binds', newBinds, 'unresolved', unresolved.length, unresolved.slice(0, 25).map(x => x.join(' ')).join('\n'));
console.log('selectors', selMap.size, 'pool bytes', pool.length, 'other cache ptrs', other);const poolPages = Math.ceil(pool.length / 4096) * 4096;
const newTextSize = T.filesize + poolPages; // vm == file size
const newDataVm = oD - oT; const newDataFo = newTextSize;
const poolBase = T.filesize;
const poolBuf = Buffer.alloc(poolPages); Buffer.from(pool).copy(poolBuf);

const rebases = [];
for (let off = 0, i = 0; off < dataData.length; off += 4, i++) {
  const v = dataData.readUInt32LE(off), c = classify[i];
  if (c === 't') { dataData.writeUInt32LE(v - oT, off); rebases.push(off); }
  else if (c === 'd') { dataData.writeUInt32LE(v - oD + newDataVm, off); rebases.push(off); }
  else if (c === 's') { dataData.writeUInt32LE(poolBase + selMap.get(v), off); rebases.push(off); }
}
console.log('rebases', rebases.length);
const rebStream = [0x11];
for (const o of rebases) { rebStream.push(0x21, ...uleb(o), 0x51); }
rebStream.push(0x00);

// clear OBJC_IMAGE_OPTIMIZED_BY_DYLIB so libobjc re-uniques selectors
const ii = D.sects.find(s => s.name === '__objc_imageinfo');
const iiOff = ii.addr - oD;
const iiFlags = dataData.readUInt32LE(iiOff + 4);
dataData.writeUInt32LE(iiFlags & ~0x8, iiOff + 4);
console.log('imageinfo flags', iiFlags.toString(16), '->', (iiFlags & ~8).toString(16));

// linkedit
const newLinkVm = newDataVm + D.vmsize; const newLinkFo = newDataFo + D.filesize;
let le = Buffer.alloc(0);
function put(b) { while (le.length % 4) le = Buffer.concat([le, Buffer.alloc(1)]); const off = newLinkFo + le.length; le = Buffer.concat([le, Buffer.from(b)]); return off; }
const nRebOff = put(rebStream), nRebSz = rebStream.length;
const nBindOff = put(bindOut), nBindSz = bindOut.length;
const trieList = parseTrie(cache.slice(expOff, expOff + expSz));
let fixedExp = 0;
for (const e of trieList) { const a = e.addr + oT; if (a >= oD && a < oD + D.vmsize) { e.addr = a - oD + newDataVm; fixedExp++; } else if (!(a >= oT && a < oT + T.vmsize)) console.log('WARN export outside', e.name, e.addr.toString(16)); }
const newTrie = buildTrie(trieList);
console.log('exports', trieList.length, 'data exports fixed', fixedExp);
const nExpOff = put(newTrie); const nExpSz = newTrie.length;
const fsC = mh.cmds.find(c => c.cmd === 0x26);
let nFsOff = 0, nFsSz = 0;
if (fsC) { const o = cache.readUInt32LE(mh.base + fsC.pos + 8), s = cache.readUInt32LE(mh.base + fsC.pos + 12); nFsOff = put(cache.slice(o, o + s)); nFsSz = s; }
const dsC = mh.cmds.find(c => c.cmd === 0xb);
const dsF = Array.from({ length: 18 }, (_, i) => cache.readUInt32LE(mh.base + dsC.pos + 8 + i * 4));
const nIndOff = put(cache.slice(dsF[12], dsF[12] + dsF[13] * 4));
const syC = mh.cmds.find(c => c.cmd === 2);
const [symoff, nsyms, stroff, strsize] = Array.from({ length: 4 }, (_, i) => cache.readUInt32LE(mh.base + syC.pos + 8 + i * 4));
const syms = Buffer.from(cache.slice(symoff, symoff + nsyms * 12));
let maxStrx = 0;
for (let i = 0; i < nsyms; i++) {
  const nt = syms[i * 12 + 4], nv = syms.readUInt32LE(i * 12 + 8);
  if ((nt & 0x0e) === 0x0e) {
    if (nv >= oT && nv < oT + T.vmsize) syms.writeUInt32LE(nv - oT, i * 12 + 8);
    else if (nv >= oD && nv < oD + D.vmsize) syms.writeUInt32LE(nv - oD + newDataVm, i * 12 + 8);
  }
  maxStrx = Math.max(maxStrx, syms.readUInt32LE(i * 12));
}
const nSymOff = put(syms);
const strEnd = cache.indexOf(0, stroff + maxStrx) + 1;
const nStrOff = put(cache.slice(stroff, strEnd)), nStrSz = strEnd - stroff;
while (le.length % 4096) le = Buffer.concat([le, Buffer.alloc(1)]);

// patch header (in textData)
const w = (o, v) => textData.writeUInt32LE(v >>> 0, o);
w(24, textData.readUInt32LE(24) & ~0x80000000 & ~0x20);
// segments
w(T.lcpos + 24, 0); w(T.lcpos + 28, newTextSize); w(T.lcpos + 32, 0); w(T.lcpos + 36, newTextSize);
for (const s of T.sects) { w(s.pos + 32, s.addr - oT); w(s.pos + 40, s.addr - oT); }
w(D.lcpos + 24, newDataVm); w(D.lcpos + 32, newDataFo); w(D.lcpos + 36, D.filesize);
for (const s of D.sects) { w(s.pos + 32, s.addr - oD + newDataVm); w(s.pos + 40, s.addr - oD + newDataFo); }
w(L.lcpos + 24, newLinkVm); w(L.lcpos + 28, le.length); w(L.lcpos + 32, newLinkFo); w(L.lcpos + 36, le.length);
// dyld info
[nRebOff, nRebSz, nBindOff, nBindSz, 0, 0, 0, 0, nExpOff, nExpSz].forEach((v, i) => w(di.pos + 8 + i * 4, v));
[nSymOff, nsyms, nStrOff, nStrSz].forEach((v, i) => w(syC.pos + 8 + i * 4, v));
dsF[12] = nIndOff; dsF[14] = 0; dsF[15] = 0; dsF[16] = 0; dsF[17] = 0;
dsF.forEach((v, i) => w(dsC.pos + 8 + i * 4, v));
if (fsC) { w(fsC.pos + 8, nFsOff); w(fsC.pos + 12, nFsSz); }
// sanity: any other linkedit_data cmd?
for (const c of mh.cmds) if (c.cmd === 0x29 || c.cmd === 0x1d || c.cmd === 0x1e) console.log('WARNING extra linkedit cmd', c.cmd.toString(16));

const out = Buffer.concat([textData, poolBuf, dataData, le]);
fs.writeFileSync(ROOT + 'AssistantUI.v2', out);
console.log('wrote AssistantUI.v2', out.length, 'data vm', newDataVm.toString(16), 'link vm', newLinkVm.toString(16));
