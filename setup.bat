@echo off
setlocal EnableDelayedExpansion
title Interactive Lesson Studio - Full Standalone Setup

echo ========================================================
echo   Interactive Lesson Studio - Full Standalone Setup
echo ========================================================
echo.

:: Helper: check winget availability
set "HAS_WINGET=0"
where winget >nul 2>nul
if not errorlevel 1 set "HAS_WINGET=1"

:: --------------------------------------------------------
:: 1. Ensure Node.js LTS & npm
:: --------------------------------------------------------
where node >nul 2>nul
if errorlevel 1 (
    echo [*] Node.js not found. Installing Node.js LTS...
    if "!HAS_WINGET!"=="1" (
        winget install -e --id OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements
    ) else (
        echo [*] winget not found. Downloading Node.js v20 LTS MSI...
        curl.exe -L -# -o "%TEMP%\node-lts.msi" "https://nodejs.org/dist/v20.18.3/node-lts.msi"
        if not errorlevel 1 msiexec /i "%TEMP%\node-lts.msi" /qn /norestart
        del /q "%TEMP%\node-lts.msi" 2>nul
    )
    call :REFRESH_PATH
)

where node >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Node.js installation failed or requires terminal restart.
    echo         Install Node.js LTS from https://nodejs.org/ and re-run setup.bat.
    pause
    exit /b 1
)
for /f "delims=" %%V in ('node -v') do echo [OK] Node.js %%V ready.

where npm >nul 2>nul
if errorlevel 1 (
    echo [ERROR] npm not found in PATH. Restart terminal and re-run setup.bat.
    pause
    exit /b 1
)

:: --------------------------------------------------------
:: 2. Ensure Python 3.10 - 3.13 (required by kokoro-onnx)
:: --------------------------------------------------------
call :FIND_PYTHON
if "%SYS_PY%"=="" (
    echo [*] Compatible Python 3.10-3.13 not found. Installing Python 3.12...
    if "!HAS_WINGET!"=="1" (
        winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
    ) else (
        echo [*] Downloading Python 3.12.9 installer...
        curl.exe -L -# -o "%TEMP%\py312.exe" "https://www.python.org/ftp/python/3.12.9/python-3.12.9-amd64.exe"
        if not errorlevel 1 "%TEMP%\py312.exe" /quiet InstallAllUsers=0 PrependPath=1 Include_test=0
        del /q "%TEMP%\py312.exe" 2>nul
    )
    call :REFRESH_PATH
    call :FIND_PYTHON
)

if "%SYS_PY%"=="" (
    echo [ERROR] Python 3.10 to 3.13 is required for kokoro-onnx.
    echo         Install Python 3.12 from https://www.python.org/downloads/
    echo         Check "Add python.exe to PATH" and re-run setup.bat.
    pause
    exit /b 1
)
echo [OK] Found compatible Python ^(%SYS_PY%^).

:: --------------------------------------------------------
:: 3. Ensure VC++ 2015-2022 Redistributable (for onnxruntime)
:: --------------------------------------------------------
reg query "HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Installed >nul 2>nul
if errorlevel 1 (
    echo [*] Installing Microsoft VC++ Redistributable x64 ^(needed by ONNX Runtime^)...
    if "!HAS_WINGET!"=="1" (
        winget install -e --id Microsoft.VCRedist.2015+.x64 --accept-package-agreements --accept-source-agreements
    ) else (
        curl.exe -L -# -o "%TEMP%\vc_redist.x64.exe" "https://aka.ms/vs/17/release/vc_redist.x64.exe"
        if not errorlevel 1 "%TEMP%\vc_redist.x64.exe" /install /quiet /norestart
        del /q "%TEMP%\vc_redist.x64.exe" 2>nul
    )
) else (
    echo [OK] Microsoft VC++ x64 Runtime detected.
)

:: Clean aborted kokoro-js install if present
if exist "node_modules\kokoro-js" (
    echo [*] Removing partial kokoro-js node_modules...
    rmdir /s /q "node_modules"
)
if exist "package-lock.json" del /q "package-lock.json"

:: --------------------------------------------------------
:: 4. Node packages
:: --------------------------------------------------------
echo.
echo [*] Step 1/4: Installing Node HTML minifier ^(IPv4 fast mode^)...
if not exist "package.json" call npm init -y >nul
call npm pkg set type=module >nul
set "NODE_OPTIONS=--dns-result-order=ipv4first"
call npm install html-minifier-terser --no-audit --no-fund --loglevel=warn
if errorlevel 1 (
    echo [WARN] npm minifier install failed; build.js will use built-in fallback minifier.
) else (
    echo [OK] html-minifier-terser installed.
)

:: --------------------------------------------------------
:: 5. Python .venv & Kokoro dependencies
:: --------------------------------------------------------
echo.
echo [*] Step 2/4: Setting up Python .venv and kokoro-onnx + ffmpeg...
if not exist ".venv\Scripts\python.exe" (
    %SYS_PY% -m venv .venv
    if errorlevel 1 (
        echo [ERROR] Failed to create .venv virtual environment.
        pause
        exit /b 1
    )
)

call ".venv\Scripts\python.exe" -m pip install --upgrade pip
call ".venv\Scripts\python.exe" -m pip install -U kokoro-onnx soundfile imageio-ffmpeg
if errorlevel 1 (
    echo [ERROR] pip install failed. Check internet connection and try again.
    pause
    exit /b 1
)

call ".venv\Scripts\python.exe" -c "import kokoro_onnx, soundfile, imageio_ffmpeg; print('[OK] Python TTS stack verified.')"
if errorlevel 1 (
    echo [ERROR] Python TTS import verification failed.
    pause
    exit /b 1
)

:: --------------------------------------------------------
:: 6. Download Kokoro ONNX models with size check
:: --------------------------------------------------------
echo.
echo [*] Step 3/4: Downloading Kokoro-82M int8 model ^(~88 MB^) + voices ^(~28 MB^)...
if not exist "models" mkdir "models"

call :DOWNLOAD_CHECK "models\kokoro-v1.0.int8.onnx" "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.int8.onnx" 50000000
if errorlevel 1 exit /b 1

call :DOWNLOAD_CHECK "models\voices-v1.0.bin" "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin" 10000000
if errorlevel 1 exit /b 1

:: --------------------------------------------------------
:: 7. Generate tts_worker.py, build.js, build-cli.bat & patch template.html
:: --------------------------------------------------------
echo.
echo [*] Step 4/4: Writing tts_worker.py, build.js, build-cli.bat ^& checking template.html...
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$txt = [IO.File]::ReadAllText($env:BAT_FILE, [Text.Encoding]::UTF8); $parts = $txt -split ('###__PS_' + 'START__###'), 2; if ($parts.Count -lt 2) { throw 'Setup payload missing' }; Invoke-Expression $parts[1]"
if errorlevel 1 (
    echo [ERROR] PowerShell setup step failed.
    pause
    exit /b 1
)

echo.
echo ========================================================
echo   [OK] Setup complete!
if not exist "template.html" (
    echo   [!] Reminder: Place template.html in this folder before building.
)
echo   Next: Double-click build-cli.bat to build your lessons!
echo ========================================================
pause
exit /b 0

:: ---------------- HELPERS ----------------
:FIND_PYTHON
set "SYS_PY="
py -3.12 -c "import sys; assert (3,10) <= sys.version_info[:2] < (3,14)" >nul 2>nul
if not errorlevel 1 ( set "SYS_PY=py -3.12" & goto :eof )
py -3 -c "import sys; assert (3,10) <= sys.version_info[:2] < (3,14)" >nul 2>nul
if not errorlevel 1 ( set "SYS_PY=py -3" & goto :eof )
python -c "import sys; assert (3,10) <= sys.version_info[:2] < (3,14)" >nul 2>nul
if not errorlevel 1 ( set "SYS_PY=python" & goto :eof )
goto :eof

:REFRESH_PATH
for /f "delims=" %%P in ('powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"') do set "PATH=%%P"
goto :eof

:DOWNLOAD_CHECK
set "DL_FILE=%~1"
set "DL_URL=%~2"
set "DL_MIN=%~3"
if exist "%DL_FILE%" (
    for %%A in ("%DL_FILE%") do (
        if %%~zA GEQ %DL_MIN% (
            echo [OK] %DL_FILE% already exists ^(%%~zA bytes^).
            goto :eof
        )
    )
    del /q "%DL_FILE%" 2>nul
)
echo     Downloading %DL_FILE%...
curl.exe -L --retry 3 --retry-delay 2 -# -o "%DL_FILE%" "%DL_URL%"
if errorlevel 1 (
    del /q "%DL_FILE%" 2>nul
    echo [ERROR] Failed to download %DL_FILE%.
    pause
    exit /b 1
)
for %%A in ("%DL_FILE%") do (
    if %%~zA LSS %DL_MIN% (
        del /q "%DL_FILE%" 2>nul
        echo [ERROR] Downloaded %DL_FILE% appears incomplete ^(%%~zA bytes^).
        pause
        exit /b 1
    )
)
echo [OK] Verified %DL_FILE%.
goto :eof

###__PS_START__###
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# --- Patch template.html safely if present ---
$tplPath = Join-Path (Get-Location) "template.html"
if (Test-Path $tplPath) {
    $tpl = [IO.File]::ReadAllText($tplPath, [Text.Encoding]::UTF8)
    if ($tpl.Contains("trackObj?.dataUri")) {
        Write-Host "[OK] template.html already supports embedded audio."
    } else {
        $bakTpl = Join-Path (Get-Location) "template.html.bak"
        if (-not (Test-Path $bakTpl)) {
            [IO.File]::WriteAllText($bakTpl, $tpl, $utf8NoBom)
            Write-Host "[*] Created backup: template.html.bak"
        }
        $oldToggle = "      const resolvedUrl = customTrackSources[trackId] ? customTrackSources[trackId].url : trackId;`n      const audio = new Audio(resolvedUrl);`n      audio.playbackRate = speechRate; audio.volume = masterVolume;`n      currentAudio = audio; currentTrackUrl = trackId; activeTrackDeck = trackId;`n      const trackObj = TRACK_META.find(t => t.id === trackId);"
        $newToggle = "      const trackObj = TRACK_META.find(t => t.id === trackId);`n      const resolvedUrl = customTrackSources[trackId] ? customTrackSources[trackId].url : (trackObj?.dataUri || trackId);`n      const audio = new Audio(resolvedUrl);`n      audio.playbackRate = speechRate; audio.volume = masterVolume;`n      currentAudio = audio; currentTrackUrl = trackId; activeTrackDeck = trackId;"
        $normTpl = $tpl -replace "`r`n", "`n"
        if ($normTpl.Contains($oldToggle)) {
            $normTpl = $normTpl.Replace($oldToggle, $newToggle)
            [IO.File]::WriteAllText($tplPath, $normTpl, $utf8NoBom)
            Write-Host "[OK] Patched template.html for embedded compressed audio."
        }
    }
} else {
    Write-Host "[WARN] template.html not found yet; skipped template patch."
}

# --- Write tts_worker.py ---
$workerPath = Join-Path (Get-Location) "tts_worker.py"
$workerContent = @'
import json
import os
import shutil
import subprocess
import sys
import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

def get_ffmpeg():
    sys_ff = shutil.which("ffmpeg")
    if sys_ff:
        return sys_ff
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return None

def main():
    if len(sys.argv) < 2:
        print("Usage: python tts_worker.py <jobs.json>", file=sys.stderr)
        sys.exit(1)

    with open(sys.argv[1], "r", encoding="utf-8") as f:
        jobs = json.load(f)

    if not jobs:
        return

    model_path = os.path.join("models", "kokoro-v1.0.int8.onnx")
    if not os.path.exists(model_path):
        model_path = os.path.join("models", "kokoro-v1.0.onnx")
    voices_path = os.path.join("models", "voices-v1.0.bin")

    print(f"🎙️  Loading Kokoro ONNX ({model_path})...")
    kokoro = Kokoro(model_path, voices_path)
    ffmpeg_exe = get_ffmpeg()

    for job in jobs:
        script = job.get("script", [])
        if not script:
            continue

        print(f"   🔊 Synthesizing {job['label']} ({len(script)} lines)...")
        parts = []
        cues = []
        sr = 24000
        cursor = 0
        pause_ms = int(job.get("pauseMs", 320))

        for i, line in enumerate(script):
            voice = job["voiceB"] if line.get("role") == "B" else job["voiceA"]
            samples, sr = kokoro.create(line["text"], voice=voice, speed=0.95, lang="en-us")
            start_s = round(cursor / sr, 2)
            parts.append(samples)
            cursor += len(samples)
            end_s = round(cursor / sr, 2)
            cues.append({"start": start_s, "end": end_s})

            if i < len(script) - 1:
                sil = np.zeros(int(sr * pause_ms / 1000), dtype=np.float32)
                parts.append(sil)
                cursor += len(sil)

        combined = np.concatenate(parts)
        tmp_wav = job["tmpWav"]
        out_mp3 = job["outMp3"]
        sf.write(tmp_wav, combined, sr)

        if ffmpeg_exe:
            subprocess.run([
                ffmpeg_exe, "-y", "-i", tmp_wav,
                "-ac", "1", "-ar", "22050",
                "-b:a", job.get("bitrate", "40k"),
                "-codec:a", "libmp3lame", out_mp3
            ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
            os.remove(tmp_wav)
        else:
            os.replace(tmp_wav, out_mp3)

        with open(job["outCues"], "w", encoding="utf-8") as cf:
            json.dump(cues, cf)

if __name__ == "__main__":
    main()
'@
[IO.File]::WriteAllText($workerPath, $workerContent, $utf8NoBom)
Write-Host "[OK] Wrote tts_worker.py"

# --- Write build.js ---
$buildPath = Join-Path (Get-Location) "build.js"
if (Test-Path $buildPath) {
    Copy-Item $buildPath (Join-Path (Get-Location) "build.js.bak") -Force
}

$buildJsContent = @'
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
'@
[IO.File]::WriteAllText($buildPath, $buildJsContent, $utf8NoBom)
Write-Host "[OK] Wrote build.js"

# --- Create lessons/ folder and starter demo ONLY if empty ---
$lessonsDir = Join-Path (Get-Location) "lessons"
if (-not (Test-Path $lessonsDir)) {
    New-Item -ItemType Directory -Path $lessonsDir | Out-Null
}
$existingLessons = Get-ChildItem -Path $lessonsDir -File | Where-Object { $_.Extension -match '^\.(js|mjs|json)$' }
if ($existingLessons.Count -eq 0) {
    $demoPath = Join-Path $lessonsDir "demo_lesson.js"
    $demoContent = @'
window.LESSON_DATA = {
  id: "demo_u1",
  badge: "P2 U1",
  shortTitle: "Demo Unit: Daily Routines",
  pageTitle: "Interactive Lesson Studio — Demo Unit",
  introSpeech: "Welcome to Interactive Lesson Studio. Let us practice daily routines.",
  tracks: [
    {
      id: "track1.mp3",
      num: 1,
      label: "Track 1 - Conversation",
      script: [
        { role: "A", text: "What time do you usually get up?" },
        { role: "B", text: "I usually get up at six thirty in the morning." }
      ]
    }
  ],
  tgNotes: [
    { title: "Warm-up", slideIndex: 0, html: "Ask two students what time they wake up before revealing the examples." }
  ],
  slides: [
    {
      type: "overview",
      kicker: "Lesson Overview",
      title: "Daily Routines & Telling Time",
      subtitle: "Starter demo lesson generated by setup.bat",
      cards: [
        { icon: "⏰", ref: "p. 12", title: "Asking the Time", desc: "Ask and answer about daily schedules.", example: "What time do you get up?", answer: "At 6:30 a.m.", fa: "ساعت شش و نیم صبح" }
      ]
    },
    {
      type: "conversation",
      kicker: "Conversation",
      title: "Morning Schedule",
      trackId: "track1.mp3",
      roles: [{ id: "A", label: "Speaker A" }, { id: "B", label: "Speaker B" }],
      lines: [
        { spk: "A", role: "A", who: "Ali", en: "What time do you usually get up?", fa: "معمولا چه ساعتی بیدار می‌شوی؟" },
        { spk: "B", role: "B", who: "Reza", en: "I usually get up at six thirty in the morning.", fa: "معمولا ساعت شش و نیم صبح بیدار می‌شوم." }
      ]
    }
  ]
};
'@
    [IO.File]::WriteAllText($demoPath, $demoContent, $utf8NoBom)
    Write-Host "[OK] Created sample lesson: lessons\demo_lesson.js"
}
