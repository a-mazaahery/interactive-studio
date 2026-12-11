@echo off
setlocal EnableDelayedExpansion
title Interactive Lesson Studio - Build CLI (WIP)

set "CFG_FILE=.build-cli.cfg"

:CHECK_ENV
where node >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Node.js not found. Please run setup.bat first!
    pause
    exit /b 1
)
if not exist "build.js" (
    echo [ERROR] build.js not found. Please run setup.bat first!
    pause
    exit /b 1
)
if not exist "lessons\" (
    mkdir "lessons"
)

:MAIN_MENU
cls
set "COUNT=0"
for %%F in (lessons\*.js lessons\*.mjs lessons\*.json) do (
    set /a COUNT+=1
    set "L_FILE_!COUNT!=%%~nxF"
)

set "VENV_STAT=System Python"
if exist ".venv\Scripts\python.exe" set "VENV_STAT=.venv Ready"

set "MODEL_STAT=MISSING (Run setup.bat)"
if exist "models\kokoro-v1.0.int8.onnx" (
    if exist "models\voices-v1.0.bin" set "MODEL_STAT=Kokoro int8 Ready"
) else if exist "models\kokoro-v1.0.onnx" (
    if exist "models\voices-v1.0.bin" set "MODEL_STAT=Kokoro fp32 Ready"
)

set "CACHE_COUNT=0"
if exist ".tts-cache\*.mp3" (
    for %%C in (.tts-cache\*.mp3) do set /a CACHE_COUNT+=1
)

call :LOAD_CFG

echo ============================================================
echo        Interactive Lesson Studio - Build CLI v2.0 (WIP)
echo ============================================================
echo   Lessons: !COUNT!   ^|  Python: !VENV_STAT!
echo   Models : !MODEL_STAT!   ^|  Cached MP3s: !CACHE_COUNT!
echo ============================================================
echo.
if defined LAST_CMD (
    echo   [F] Quick Build ^(Last: !LAST_DESC!^)
)
echo   [1] Custom Build Wizard ^(Select lesson, voices, speed, mode^)
echo   [2] Fast HTML-Only Rebuild ALL ^(--no-tts^)
echo   [3] Single-File Portable Build ALL ^(--embed^)
echo   [D] System Doctor ^& Cache Manager
echo   [S] Start Local Preview Server ^(http://localhost:8080^)
echo   [E] Open dist\ Folder in Explorer
echo   [Q] Quit
echo.

set "MENU_CHOICE=1"
if defined LAST_CMD set "MENU_CHOICE=F"
set /p "MENU_CHOICE=Choose action [default !MENU_CHOICE!]: "

if /I "!MENU_CHOICE!"=="Q" exit /b 0
if /I "!MENU_CHOICE!"=="E" (
    if not exist "dist" mkdir "dist"
    start "" explorer "dist"
    goto MAIN_MENU
)
if /I "!MENU_CHOICE!"=="S" goto START_SERVER
if /I "!MENU_CHOICE!"=="D" goto DOCTOR_MENU
if /I "!MENU_CHOICE!"=="2" (
    set "CMD_ARGS=--no-tts"
    set "BUILD_DESC=Fast HTML-Only ALL"
    goto RUN_BUILD
)
if /I "!MENU_CHOICE!"=="3" (
    set "CMD_ARGS=--embed"
    set "BUILD_DESC=Single-File Embedded ALL"
    goto RUN_BUILD
)
if /I "!MENU_CHOICE!"=="F" (
    if defined LAST_CMD (
        set "CMD_ARGS=!LAST_CMD!"
        set "BUILD_DESC=!LAST_DESC!"
        goto RUN_BUILD
    )
)
if not "!MENU_CHOICE!"=="1" goto MAIN_MENU

:: ---------------- WIZARD STEP 1: LESSON ----------------
:WIZ_LESSON
cls
echo ============================================================
echo   Step 1/6: Select Lesson ^(0 = ALL, B = Back to Menu^)
echo ============================================================
echo.
if !COUNT! EQU 0 (
    echo [!] No .js, .mjs, or .json files found in "lessons\".
    pause
    goto MAIN_MENU
)
echo   [0] ALL lessons ^(!COUNT! found^)
for /L %%I in (1,1,!COUNT!) do (
    echo   [%%I] !L_FILE_%%I!
)
echo   [B] Back
echo.
set "TARGET_CHOICE=0"
set /p "TARGET_CHOICE=Select lesson [0]: "
if /I "!TARGET_CHOICE!"=="B" goto MAIN_MENU

set "ARG_ONLY="
set "DESC_TARGET=ALL"
if not "!TARGET_CHOICE!"=="0" (
    if defined L_FILE_!TARGET_CHOICE! (
        call set "CHOSEN_FILE=%%L_FILE_!TARGET_CHOICE!%%"
        set "ARG_ONLY=--only="!CHOSEN_FILE!""
        set "DESC_TARGET=!CHOSEN_FILE!"
    ) else (
        echo [!] Invalid lesson number "!TARGET_CHOICE!".
        pause
        goto WIZ_LESSON
    )
)

:: ---------------- WIZARD STEP 2: MODE ----------------
:WIZ_MODE
echo.
echo Step 2/6: Output Mode ^(Target: !DESC_TARGET!^)
echo   [1] Standard Build    ^(External MP3s in dist\^<lesson^>\^)
echo   [2] Single-File HTML  ^(Embeds MP3s inside 1 HTML [--embed]^)
echo   [3] Fast HTML-Only    ^(Skip TTS generation [--no-tts]^)
echo   [B] Back
set "MODE_CHOICE=1"
set /p "MODE_CHOICE=Choose mode [1-3, default 1]: "
if /I "!MODE_CHOICE!"=="B" goto WIZ_LESSON

set "ARG_MODE="
set "NEED_TTS=1"
set "DESC_MODE=Standard"
if "!MODE_CHOICE!"=="2" (
    set "ARG_MODE=--embed"
    set "DESC_MODE=Embedded"
) else if "!MODE_CHOICE!"=="3" (
    set "ARG_MODE=--no-tts"
    set "NEED_TTS=0"
    set "DESC_MODE=No-TTS"
) else if not "!MODE_CHOICE!"=="1" (
    echo [!] Invalid choice.
    goto WIZ_MODE
)

set "ARG_VOICE_A="
set "ARG_VOICE_B="
set "ARG_PAUSE="
set "ARG_BITRATE="
if "!NEED_TTS!"=="0" goto WIZ_MINIFY

:: ---------------- WIZARD STEP 3: VOICE A ----------------
:WIZ_VA
echo.
echo Step 3/6: Speaker A ^(Teacher / Primary Voice^)
echo   [1] af_heart    ^(US Female - Warm, Recommended^)
echo   [2] af_bella    ^(US Female - Bright^)
echo   [3] af_sarah    ^(US Female - Clear^)
echo   [4] bf_emma     ^(UK Female - RP^)
echo   [5] am_michael  ^(US Male^)
echo   [6] bm_george   ^(UK Male^)
echo   [7] Custom voice ID
echo   [B] Back
set "VA_CHOICE=1"
set /p "VA_CHOICE=Voice A [1-7, default 1]: "
if /I "!VA_CHOICE!"=="B" goto WIZ_MODE

set "VA_VAL=af_heart"
if "!VA_CHOICE!"=="2" set "VA_VAL=af_bella"
if "!VA_CHOICE!"=="3" set "VA_VAL=af_sarah"
if "!VA_CHOICE!"=="4" set "VA_VAL=bf_emma"
if "!VA_CHOICE!"=="5" set "VA_VAL=am_michael"
if "!VA_CHOICE!"=="6" set "VA_VAL=bm_george"
if "!VA_CHOICE!"=="7" (
    set "CUSTOM_VA="
    set /p "CUSTOM_VA=Enter Kokoro Voice A ID: "
    if "!CUSTOM_VA!"=="" (
        echo [!] Voice ID cannot be empty.
        goto WIZ_VA
    )
    set "VA_VAL=!CUSTOM_VA!"
)
set "ARG_VOICE_A=--voiceA=!VA_VAL!"

:: ---------------- WIZARD STEP 4: VOICE B ----------------
:WIZ_VB
echo.
echo Step 4/6: Speaker B ^(Student / Partner Voice^)
echo   [1] am_michael  ^(US Male - Recommended^)
echo   [2] am_adam     ^(US Male - Deep^)
echo   [3] am_fenrir   ^(US Male - Expressive^)
echo   [4] bm_george   ^(UK Male^)
echo   [5] af_bella    ^(US Female^)
echo   [6] bf_isabella ^(UK Female^)
echo   [7] Custom voice ID
echo   [B] Back
set "VB_CHOICE=1"
set /p "VB_CHOICE=Voice B [1-7, default 1]: "
if /I "!VB_CHOICE!"=="B" goto WIZ_VA

set "VB_VAL=am_michael"
if "!VB_CHOICE!"=="2" set "VB_VAL=am_adam"
if "!VB_CHOICE!"=="3" set "VB_VAL=am_fenrir"
if "!VB_CHOICE!"=="4" set "VB_VAL=bm_george"
if "!VB_CHOICE!"=="5" set "VB_VAL=af_bella"
if "!VB_CHOICE!"=="6" set "VB_VAL=bf_isabella"
if "!VB_CHOICE!"=="7" (
    set "CUSTOM_VB="
    set /p "CUSTOM_VB=Enter Kokoro Voice B ID: "
    if "!CUSTOM_VB!"=="" (
        echo [!] Voice ID cannot be empty.
        goto WIZ_VB
    )
    set "VB_VAL=!CUSTOM_VB!"
)
set "ARG_VOICE_B=--voiceB=!VB_VAL!"

:: ---------------- WIZARD STEP 5: PAUSE & BITRATE ----------------
echo.
echo Step 5/6: Turn Pause ^& MP3 Bitrate
echo   Pause: [1] 200ms Snappy   [2] 320ms Natural ^(Rec^)   [3] 500ms Slow
set "P_CHOICE=2"
set /p "P_CHOICE=Pause [1-3, default 2]: "
set "P_VAL=320"
if "!P_CHOICE!"=="1" set "P_VAL=200"
if "!P_CHOICE!"=="3" set "P_VAL=500"
set "ARG_PAUSE=--pause=!P_VAL!"

echo   Bitrate: [1] 32k Compact   [2] 40k Balanced ^(Rec^)   [3] 64k High   [4] 96k Studio
set "BR_CHOICE=2"
set /p "BR_CHOICE=Bitrate [1-4, default 2]: "
set "BR_VAL=40k"
if "!BR_CHOICE!"=="1" set "BR_VAL=32k"
if "!BR_CHOICE!"=="3" set "BR_VAL=64k"
if "!BR_CHOICE!"=="4" set "BR_VAL=96k"
set "ARG_BITRATE=--bitrate=!BR_VAL!"

:: ---------------- WIZARD STEP 6: MINIFY & CACHE ----------------
:WIZ_MINIFY
echo.
echo Step 6/6: HTML Compression ^& Cache
set "MIN_CHOICE=Y"
set /p "MIN_CHOICE=Minify output HTML? [Y/n, default Y]: "
set "ARG_MINIFY="
if /I "!MIN_CHOICE!"=="N" set "ARG_MINIFY=--no-minify"

if "!NEED_TTS!"=="1" (
    set "CLEAR_CACHE=N"
    set /p "CLEAR_CACHE=Clear .tts-cache\ before building? [y/N, default N]: "
    if /I "!CLEAR_CACHE!"=="Y" (
        if exist ".tts-cache" (
            echo [*] Clearing .tts-cache\ ...
            rmdir /s /q ".tts-cache"
        )
    )
)

set "CMD_ARGS=!ARG_ONLY! !ARG_MODE! !ARG_VOICE_A! !ARG_VOICE_B! !ARG_PAUSE! !ARG_BITRATE! !ARG_MINIFY!"
set "BUILD_DESC=!DESC_TARGET! / !DESC_MODE!"
if "!NEED_TTS!"=="1" set "BUILD_DESC=!BUILD_DESC! / !VA_VAL!+!VB_VAL! @ !BR_VAL!"
call :SAVE_CFG

:: ---------------- RUN BUILD ----------------
:RUN_BUILD
echo.
echo ============================================================
echo   Running: node build.js !CMD_ARGS!
echo ============================================================
echo.

node build.js !CMD_ARGS!
set "BUILD_ERR=%ERRORLEVEL%"

echo.
if not "%BUILD_ERR%"=="0" (
    echo [ERROR] Build failed with exit code %BUILD_ERR%.
    pause
    goto MAIN_MENU
)

echo ============================================================
echo   [OK] Build complete! ^(!BUILD_DESC!^)
echo ============================================================

:POST_MENU
echo.
echo Next action:
echo   [O] Open dist\index.html in browser
echo   [P] Start Local Preview Server ^(http://localhost:8080^)
echo   [E] Open dist\ folder in Explorer
echo   [R] Return to Main Menu
echo   [Q] Quit
set "NEXT_ACT=O"
set /p "NEXT_ACT=Choice [O/P/E/R/Q, default O]: "

if /I "!NEXT_ACT!"=="O" (
    if exist "dist\index.html" start "" "dist\index.html"
    goto POST_MENU
)
if /I "!NEXT_ACT!"=="P" goto START_SERVER
if /I "!NEXT_ACT!"=="E" (
    start "" explorer "dist"
    goto POST_MENU
)
if /I "!NEXT_ACT!"=="R" goto MAIN_MENU
if /I "!NEXT_ACT!"=="Q" exit /b 0
goto POST_MENU

:: ---------------- LOCAL PREVIEW SERVER ----------------
:START_SERVER
if not exist "dist\index.html" (
    echo [!] dist\index.html does not exist yet. Build a lesson first!
    pause
    goto MAIN_MENU
)
echo.
echo [*] Starting local server on http://localhost:8080 ...
echo     Press Ctrl+C in the server window to stop it.
start "Interactive Studio Preview (Port 8080)" cmd /c "cd /d dist && (if exist ..\.venv\Scripts\python.exe (..\.venv\Scripts\python.exe -m http.server 8080) else (python -m http.server 8080 || npx --yes serve -l 8080))"
timeout /t 2 >nul
start "" "http://localhost:8080"
goto MAIN_MENU

:: ---------------- SYSTEM DOCTOR & CACHE ----------------
:DOCTOR_MENU
cls
echo ============================================================
echo           System Doctor ^& Cache Manager
echo ============================================================
echo.
echo [Node.js]
node -v 2>nul || echo   MISSING
echo [Python .venv]
if exist ".venv\Scripts\python.exe" (
    ".venv\Scripts\python.exe" --version
    ".venv\Scripts\python.exe" -c "import kokoro_onnx, soundfile, imageio_ffmpeg; print('  kokoro_onnx + soundfile + imageio_ffmpeg: OK')" 2>nul || echo   [WARN] Some Python packages failed to import!
) else (
    echo   .venv NOT FOUND ^(Run setup.bat^)
)
echo [Models]
if exist "models\kokoro-v1.0.int8.onnx" (echo   kokoro-v1.0.int8.onnx: OK) else (echo   kokoro-v1.0.int8.onnx: MISSING)
if exist "models\voices-v1.0.bin" (echo   voices-v1.0.bin: OK) else (echo   voices-v1.0.bin: MISSING)
echo [Files]
if exist "template.html" (echo   template.html: OK) else (echo   template.html: MISSING)
echo   Lessons in lessons\: !COUNT!
echo   Cached MP3 files in .tts-cache\: !CACHE_COUNT!
echo.
echo   [1] Clear .tts-cache\ ^(Force re-synthesize audio^)
echo   [2] Clean dist\ folder
echo   [3] Run setup.bat to repair/update dependencies
echo   [B] Back to Main Menu
echo.
set "DOC_ACT=B"
set /p "DOC_ACT=Choice [1/2/3/B]: "
if /I "!DOC_ACT!"=="1" (
    if exist ".tts-cache" rmdir /s /q ".tts-cache"
    mkdir ".tts-cache"
    echo [OK] .tts-cache\ cleared.
    pause
    goto DOCTOR_MENU
)
if /I "!DOC_ACT!"=="2" (
    if exist "dist" rmdir /s /q "dist"
    mkdir "dist"
    echo [OK] dist\ cleaned.
    pause
    goto DOCTOR_MENU
)
if /I "!DOC_ACT!"=="3" (
    if exist "setup.bat" call setup.bat
    goto MAIN_MENU
)
goto MAIN_MENU

:: ---------------- CONFIG PERSISTENCE ----------------
:LOAD_CFG
set "LAST_CMD="
set "LAST_DESC="
if exist "!CFG_FILE!" (
    for /f "usebackq tokens=1* delims==" %%A in ("!CFG_FILE!") do (
        if "%%A"=="LAST_CMD" set "LAST_CMD=%%B"
        if "%%A"=="LAST_DESC" set "LAST_DESC=%%B"
    )
)
goto :eof

:SAVE_CFG
(
    echo LAST_CMD=!CMD_ARGS!
    echo LAST_DESC=!BUILD_DESC!
) > "!CFG_FILE!"
goto :eof
