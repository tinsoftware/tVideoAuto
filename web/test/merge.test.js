// public/merge.js – ghép 2 file MP4 phân mảnh (hình + tiếng) trên trình duyệt. Cần ffmpeg / ffprobe để tạo & kiểm file (không có → bỏ qua).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { muxFmp4 } from '../public/merge.js';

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
