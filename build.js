import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { execFileSync } from "node:child_process";
import { pathToFileURL } from "node:url";

let minifyHtml = null;
try {
  ({ minify: minifyHtml } = await import("html-minifier-terser"));
} catch {
  console.warn("⚠️  html-minifier-terser not installed. Using lightweight minifier.");
}

/* ---------------- CLI FLAGS & CONFIG ---------------- */
const rawArgs = process.argv.slice(2);
const argSet = new Set(rawArgs);
function getArgVal(prefix, fallback) {
  const hit = rawArgs.find(a => a.startsWith(prefix + "="));
  return hit ? hit.slice(prefix.length + 1) : fallback;
}

const CONFIG = {
  templateFile: "template.html",
  lessonsDir: "lessons",
  outDir: "dist",
  cacheDir: ".tts-cache",
  voiceA: getArgVal("--voiceA", "af_heart"),
  voiceB: getArgVal("--voiceB", "am_michael"),
  pauseMs: parseInt(getArgVal("--pause", "320"), 10),
  mp3Bitrate: getArgVal("--bitrate", "40k"),
  onlyLesson: getArgVal("--only", ""),
  generateAudio: !argSet.has("--no-tts"),
  embedAudio: argSet.has("--embed"),
  compressHtml: !argSet.has("--no-minify"),
};

fs.mkdirSync(CONFIG.outDir, { recursive: true });
fs.mkdirSync(CONFIG.cacheDir, { recursive: true });

function getPythonBin() {
  const venvWin = path.join(".venv", "Scripts", "python.exe");
  const venvNix = path.join(".venv", "bin", "python");
  if (fs.existsSync(venvWin)) return venvWin;
  if (fs.existsSync(venvNix)) return venvNix;
  return "python";
}

function hashText(str) {
  return crypto.createHash("sha1").update(str).digest("hex").slice(0, 12);
}

async function loadLessonFile(filePath) {
  const raw = fs.readFileSync(filePath, "utf8");
  if (filePath.endsWith(".json")) {
    const data = JSON.parse(raw);
    return { data, rawScript: `window.LESSON_DATA = ${JSON.stringify(data)};` };
  }
  const prevWindow = globalThis.window;
  globalThis.window = {};
  let data = null;
  try {
    if (/\bexport\s+default\b/.test(raw)) {
      const mod = await import(`${pathToFileURL(filePath).href}?t=${Date.now()}`);
      data = mod.default;
      const stripped = raw.replace(/\bexport\s+default\s+/, "window.LESSON_DATA = ");
      return { data, rawScript: stripped };
    } else {
      new Function(raw)();
      data = globalThis.window.LESSON_DATA;
      return { data, rawScript: raw };
    }
  } finally {
    globalThis.window = prevWindow;
  }
}

async function compressHtmlOutput(html) {
  if (!CONFIG.compressHtml) return html;
  if (minifyHtml) {
    return await minifyHtml(html, {
      collapseWhitespace: true,
      removeComments: true,
      minifyCSS: true,
      minifyJS: { compress: { drop_console: false }, mangle: true },
    });
  }
  return html.replace(/<!--(?!\s*__LESSON_DATA__)[\s\S]*?-->/g, "").replace(/\n\s+/g, "\n");
}

async function main() {
  const templateHtml = fs.readFileSync(CONFIG.templateFile, "utf8");
  if (!fs.existsSync(CONFIG.lessonsDir)) {
    console.error(`❌ Folder "${CONFIG.lessonsDir}/" not found.`);
    process.exit(1);
  }

  let files = fs.readdirSync(CONFIG.lessonsDir).filter(f => /\.(js|mjs|json)$/i.test(f));
  if (CONFIG.onlyLesson) {
    const target = CONFIG.onlyLesson.toLowerCase();
    files = files.filter(f => f.toLowerCase() === target || f.replace(/\.(js|mjs|json)$/i, "").toLowerCase() === target);
    if (!files.length) {
      console.error(`❌ No lesson matching "${CONFIG.onlyLesson}" found in ${CONFIG.lessonsDir}/`);
      process.exit(1);
    }
  }

  const loaded = [];
  const ttsJobs = [];
  const queuedKeys = new Set();

  for (const file of files) {
    const { data, rawScript } = await loadLessonFile(path.join(CONFIG.lessonsDir, file));
    if (!data?.id) {
      console.warn(`⏭️  Skipping ${file} (missing LESSON_DATA.id)`);
      continue;
    }

    const baseName = file.replace(/\.(js|mjs|json)$/i, "");
    const trackMeta = [];

    if (CONFIG.generateAudio && Array.isArray(data.tracks)) {
      for (const track of data.tracks) {
        const script = track.script || [];
        if (!script.length) continue;

        const sig = hashText(JSON.stringify({
          script, vA: CONFIG.voiceA, vB: CONFIG.voiceB, pause: CONFIG.pauseMs, br: CONFIG.mp3Bitrate,
        }));
        const safeId = track.id.replace(/[^a-zA-Z0-9._-]/g, "_");
        const cacheKey = `${data.id}_${safeId}_${sig}`;
        const outMp3 = path.join(CONFIG.cacheDir, `${cacheKey}.mp3`);
        const outCues = path.join(CONFIG.cacheDir, `${cacheKey}.cues.json`);
        const tmpWav = path.join(CONFIG.cacheDir, `${cacheKey}.wav`);

        if ((!fs.existsSync(outMp3) || !fs.existsSync(outCues)) && !queuedKeys.has(cacheKey)) {
          queuedKeys.add(cacheKey);
          ttsJobs.push({
            label: `${data.id}/${track.id}`,
            script, voiceA: CONFIG.voiceA, voiceB: CONFIG.voiceB,
            pauseMs: CONFIG.pauseMs, bitrate: CONFIG.mp3Bitrate,
            outMp3, outCues, tmpWav,
          });
        }
        trackMeta.push({ id: track.id, outMp3, outCues });
      }
    }
    loaded.push({ file, baseName, data, rawScript, trackMeta });
  }

  if (ttsJobs.length > 0) {
    const jobsFile = path.join(CONFIG.cacheDir, "jobs.json");
    fs.writeFileSync(jobsFile, JSON.stringify(ttsJobs), "utf8");
    execFileSync(getPythonBin(), ["tts_worker.py", jobsFile], { stdio: "inherit" });
  }

  const builtLessons = [];
  for (const item of loaded) {
    const { baseName, data, rawScript, trackMeta } = item;
    const lessonSubDir = CONFIG.embedAudio ? CONFIG.outDir : path.join(CONFIG.outDir, baseName);
    fs.mkdirSync(lessonSubDir, { recursive: true });

    const patches = {};
    let totalAudioBytes = 0;

    for (const tm of trackMeta) {
      if (!fs.existsSync(tm.outMp3) || !fs.existsSync(tm.outCues)) continue;
      const cues = JSON.parse(fs.readFileSync(tm.outCues, "utf8"));
      const audioBytes = fs.readFileSync(tm.outMp3);
      totalAudioBytes += audioBytes.length;

      if (CONFIG.embedAudio) {
        patches[tm.id] = { cues, dataUri: `data:audio/mpeg;base64,${audioBytes.toString("base64")}` };
      } else {
        const dest = path.join(lessonSubDir, tm.id);
        fs.mkdirSync(path.dirname(dest), { recursive: true });
        fs.writeFileSync(dest, audioBytes);
        patches[tm.id] = { cues };
      }
    }

    const patchScript = Object.keys(patches).length
      ? `\n;(function(){const p=${JSON.stringify(patches)};(window.LESSON_DATA.tracks||[]).forEach(t=>{if(p[t.id])Object.assign(t,p[t.id]);});})();`
      : "";

    let outHtml = templateHtml.replace("/* __LESSON_DATA__ */", () => `${rawScript}\n${patchScript}`);
    outHtml = await compressHtmlOutput(outHtml);

    const outHtmlPath = CONFIG.embedAudio
      ? path.join(CONFIG.outDir, `${baseName}.html`)
      : path.join(lessonSubDir, "index.html");

    fs.writeFileSync(outHtmlPath, outHtml, "utf8");
    const htmlKB = (Buffer.byteLength(outHtml, "utf8") / 1024).toFixed(1);
    const audioKB = (totalAudioBytes / 1024).toFixed(1);
    console.log(`✅ Built ${outHtmlPath} (HTML: ${htmlKB} KB${totalAudioBytes ? `, Audio: ${audioKB} KB` : ""})`);

    builtLessons.push({
      id: data.id,
      badge: data.badge || baseName.toUpperCase(),
      title: data.shortTitle || data.pageTitle || baseName,
      href: CONFIG.embedAudio ? `${baseName}.html` : `${baseName}/index.html`,
    });
  }

  const hubHtml = `<!DOCTYPE html>
<html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Interactive Lesson Studio - Lessons</title>
<style>
  body{margin:0;font-family:system-ui,"Vazirmatn","Tahoma",sans-serif;background:#060913;color:#f8fafc;padding:2rem 1rem;}
  .wrap{max-width:920px;margin:0 auto;}
  h1{font-size:1.6rem;margin-bottom:0.35rem;} p{color:#94a3b8;margin-bottom:1.5rem;}
  .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:1rem;}
  a.card{display:block;text-decoration:none;color:inherit;background:#111a2e;border:1px solid #1e293b;border-radius:1rem;padding:1.1rem;transition:transform .15s,border-color .15s;}
  a.card:hover{transform:translateY(-3px);border-color:#38bdf8;}
  .badge{display:inline-block;background:rgba(56,189,248,.14);color:#38bdf8;font-family:monospace;font-weight:800;font-size:.72rem;padding:.2rem .5rem;border-radius:999px;}
  .title{font-weight:800;margin:.55rem 0;font-size:1.05rem;}
  .bar{height:7px;background:#0f172a;border-radius:999px;overflow:hidden;margin-top:.5rem;}
  .fill{height:100%;background:#34d399;width:0%;}
  .meta{font-size:.75rem;color:#94a3b8;margin-top:.35rem;display:flex;justify-content:space-between;}
</style></head><body><div class="wrap">
<h1>📘 Interactive Lesson Studio</h1>
<p>Select a lesson to launch &nbsp;•&nbsp; <span dir="rtl">برای شروع، یکی از درس‌ها را انتخاب کنید</span></p>
<div class="grid" id="grid"></div></div>
<script>
const LESSONS = ${JSON.stringify(builtLessons)};
const grid = document.getElementById('grid');
LESSONS.forEach(l => {
  const m = JSON.parse(localStorage.getItem(l.id + '_mastery') || '{}');
  const vals = Object.values(m);
  const pct = vals.length ? Math.round(vals.reduce((a,b)=>a+b,0)/vals.length) : 0;
  const a = document.createElement('a'); a.className='card'; a.href=l.href;
  a.innerHTML = '<span class="badge">'+l.badge+'</span><div class="title">'+l.title+'</div><div class="bar"><div class="fill" style="width:'+pct+'%"></div></div><div class="meta"><span>Mastery: '+pct+'%</span><span dir="rtl">تسلط: '+pct+'%</span></div>';
  grid.appendChild(a);
});
<\/script></body></html>`;

  fs.writeFileSync(path.join(CONFIG.outDir, "index.html"), await compressHtmlOutput(hubHtml), "utf8");
  console.log("🎉 Done! Open dist/index.html");
}

main().catch(err => { console.error(err); process.exit(1); });
