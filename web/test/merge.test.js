// public/merge.js – ghép 2 file MP4 phân mảnh (hình + tiếng) trên trình duyệt. Cần ffmpeg / ffprobe để tạo & kiểm file (không có → bỏ qua).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { muxFmp4, fmp4Track } from '../public/merge.js';

let ff = true;
try { execFileSync('ffmpeg', ['-version'], { stdio: 'ignore' }); } catch { ff = false; }
const run = (a) => execFileSync('ffmpeg', ['-loglevel', 'error', '-y', ...a]);

test('muxFmp4: fMP4 thường + kiểu DASH (sidx) → 1 MP4 có hình + tiếng, phát được', { skip: !ff && 'không có ffmpeg' }, () => {
  const d = mkdtempSync(path.join(tmpdir(), 'tvamux-'));
  const f = (n) => path.join(d, n);
  const frag = ['-movflags', 'frag_keyframe+empty_moov+default_base_moof'];
  run(['-f', 'lavfi', '-i', 'testsrc=size=640x360:rate=25', '-t', '3', '-c:v', 'libx264', '-g', '25', '-an', ...frag, f('v.mp4')]);
  run(['-f', 'lavfi', '-i', 'sine=frequency=440', '-t', '3', '-c:a', 'aac', ...frag, f('a.m4a')]);
  run(['-f', 'lavfi', '-i', 'testsrc=size=640x360:rate=25', '-t', '3', '-c:v', 'libx264', '-g', '25', '-an', '-f', 'mp4', '-movflags', 'dash+global_sidx', f('vd.mp4')]);
  run(['-f', 'lavfi', '-i', 'sine=frequency=300', '-t', '3', '-c:a', 'aac', '-f', 'mp4', '-movflags', 'dash+global_sidx', f('ad.m4a')]);
  run(['-f', 'lavfi', '-i', 'testsrc', '-t', '1', '-c:v', 'libx264', f('plain.mp4')]);
  const b = (n) => readFileSync(f(n)).buffer.slice(0);
  for (const [v, a] of [['v.mp4', 'a.m4a'], ['vd.mp4', 'ad.m4a']]) {
    writeFileSync(f('o.mp4'), muxFmp4(b(v), b(a)));
    const s = execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'stream=codec_type', '-of', 'csv=p=0', f('o.mp4')]).toString().trim().split('\n');
    assert.deepEqual(s.sort(), ['audio', 'video'], v);
    run(['-i', f('o.mp4'), '-f', 'null', '-']);   // giải mã hết không lỗi
  }
  // MP4 thường (không phân mảnh) → báo notfrag để trang gợi ý bản HD / bản máy tính
  assert.throws(() => muxFmp4(b('plain.mp4'), b('a.m4a')), (e) => e.code === 'notfrag');
});

test('fmp4Track: tách đúng mẫu hình AV1 / tiếng AAC (đầu vào của chuyển AV1 → H.264 trên trình duyệt)', { skip: !ff && 'không có ffmpeg' }, () => {
  const d = mkdtempSync(path.join(tmpdir(), 'tvaav1-'));
  const f = (n) => path.join(d, n);
  let av1 = true;
  try { run(['-f', 'lavfi', '-i', 'testsrc2=size=320x568:rate=25', '-t', '2', '-c:v', 'libsvtav1', '-preset', '12', '-g', '25', '-an', '-f', 'mp4', '-movflags', 'dash+global_sidx', f('v.mp4')]); } catch { av1 = false; }
  run(['-f', 'lavfi', '-i', 'sine=frequency=300', '-t', '2', '-c:a', 'aac', '-f', 'mp4', '-movflags', 'dash+global_sidx', f('a.m4a')]);
  const a = fmp4Track(readFileSync(f('a.m4a')).buffer.slice(0));
  assert.equal(a.type, 'mp4a');
  assert.ok(a.asc && a.asc.length >= 2 && a.sampleRate === 44100 && a.samples.length > 50, JSON.stringify({ sr: a.sampleRate, n: a.samples.length }));
  if (!av1) return;   // ffmpeg không có libsvtav1
  const v = fmp4Track(readFileSync(f('v.mp4')).buffer.slice(0));
  assert.equal(v.type, 'av01');
  assert.equal(v.cfgType, 'av1C');
  assert.deepEqual([v.width, v.height, v.samples.length], [320, 568, 50]);
  assert.ok(v.samples[0].key && v.samples.filter((x) => x.key).length >= 2);
  assert.ok(v.samples.every((x, i) => i === 0 || x.dts > v.samples[i - 1].dts));
});
