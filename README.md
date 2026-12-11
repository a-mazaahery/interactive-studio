# Interactive Lesson Studio — Offline Client & GitHub Publisher (WIP)

Create, customize, bundle, and host interactive bilingual (**English / فارسی**) curriculum lessons from PDFs, documents, images, or JSON with zero external runtime dependencies.

> **Language / زبان راهنما:**
> - [English Architecture & Step-by-Step Guide](#english-guide)
> - [راهنمای جامع فارسی و آموزش گام‌به‌گام](#persian-guide)

---

<a id="english-guide"></a>
## Part 1: English Architecture & Step-by-Step Guide

### How It Works (System Architecture)
Interactive Lesson Studio separates **curriculum data** from the **interactive classroom engine**, making lessons portable across browsers, GitHub Pages, Cloudflare Workers, and local offline folders:

1. **Curriculum Data (`lessons/*.js` or `lessons/*.json`)**
   Each unit is a structured JSON/JS object (`LESSON_DATA`) containing:
   - Metadata (`id`, `badge`, `shortTitle`, `pageTitle`, optional `exam` block)
   - `tracks[]` and `videos[]` metadata (optional dialogue scripts or companion videos)
   - `tgNotes[]` for Teacher Guide contextual hints
   - `slides[]` using any of 17 interactive slide renderers (`overview`, `flashcards`, `conversation`, `practice`, `phonics`, `listening`, `workbook`, `unscramble`, `matching`, `reading`, `dictation`, `scene`, `spinner`, `grammar`, `video`, `assessment`, `exam`).
2. **Core Interactive Player (`template.html`)**
   A single self-contained HTML5/CSS/JS runtime that injects `LESSON_DATA` (or `LESSON_UNITS[]` for multi-unit bundles) into the `/* __LESSON_DATA__ */` slot. It provides:
   - **Teacher Mode** (staged blur reveals, ink pen, highlighter, laser pointer, reading spotlight, timer, random student picker, team scoreboard, Teacher Guide)
   - **Student Mode (`حالت دانش‌آموز`)** (full RTL Persian interface, quick-peek `فا` hints, bilingual glossary, voice shadowing recorder, interactive self-grading, **Exam Section** with JSON/TXT/Email answer submission to teacher)
   - **64+ Toggleable Features** (High Contrast Dark & Light modes, text highlighting synced with audio playback + automatic waveform timing detection, dyslexia spacing, experimental AI Coach, lockable modes, exam toggle)
   - **Save Slots & Latest-Save Auto-Memory**: Continuously auto-saves progress into `localStorage` (`autosave` + 3 manual slots `slot_1..3`) and automatically reads the newest save on boot or unit switch.
3. **Builders & AI Generators Included**
   - **`Interactive_Studio_Builder.html`**: Zero-install browser studio with PDF page-range cutting (via `pdf-lib`), Gemini & OpenAI-compatible AI JSON generation, MP3 audio embedding (Base64 data URIs), live preview, and single/multi-unit HTML export.
   - **`studio-client.mjs`**: Zero-dependency Node.js 18+ CLI for batch AI generation, multi-unit HTML compilation, and saved API profiles.
   - **`build.js` + `build-cli.bat` + `setup.bat`**: Full repository compiler & optional Windows Kokoro ONNX neural TTS MP3 generator.

### Repository File Map
```text
.
├── .github/workflows/build-pages.yml  # GitHub Actions workflow: compiles lessons/ -> dist/ & deploys Pages
├── .gitignore                         # Prevents committing API keys (.env, .interactive-studio-client.json) & caches
├── .gitattributes                     # Normalizes line endings (CRLF for .bat, LF for web source)
├── example-lesson.json                # Clean sample lesson JSON to attach when asking any AI for a lesson JSON
├── AI_JSON_PROMPT.md                  # Copy-paste AI prompt + Prospect/Vision guide (Student Book + Workbook + Teacher's Guide)
├── Interactive_Studio_Builder.html    # Zero-install browser app (PDF cutter, AI generator, audio embedder, bundler)
├── studio-client.mjs                  # Node.js 18+ CLI client for batch automation
├── template.html                      # Core 17-renderer interactive classroom HTML template
├── build.js                           # Multi-lesson HTML compiler & Kokoro TTS pipeline
├── build-cli.bat / setup.bat          # Windows setup & interactive build menu
├── lessons/                           # Place your lesson .js / .json files here
└── audio/                             # Optional MP3/WAV tracks matched automatically by filename or track number
```

---

### Step-by-Step Guide A: Host Free on GitHub Pages
1. **Create a GitHub Repository:** Log in to GitHub and create a new repository (public or private).
2. **Upload Extracted Files:** Unzip this package and upload **all files and hidden folders** (`.github`, `.gitignore`, `.gitattributes`, `lessons/`, `template.html`, `build.js`, etc.) to the `main` branch—or push via Git:
   ```bash
   git init
   git add .
   git commit -m "Initial Interactive Lesson Studio repository"
   git branch -M main
   git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO.git
   git push -u origin main
   ```
   *(Note: `.gitignore` automatically excludes `.env`, `.interactive-studio-client.json`, `node_modules/`, `dist/`, and `models/` so your API keys stay safe.)*
3. **Enable GitHub Actions for Pages:** In your repository on GitHub, open **Settings -> Pages -> Build and deployment -> Source** and select **GitHub Actions**.
4. **Automatic Build & Publish:** The included `.github/workflows/build-pages.yml` runs `node build.js --no-tts`, compiles every file inside `lessons/`, generates a bilingual `dist/index.html` Lesson Hub, and deploys it live.
5. **Add More Units Anytime:** Drop new `.json` or `.js` lesson files into `lessons/` and push; GitHub Pages updates automatically within ~30 seconds.

---

### Step-by-Step Guide B: Send Just Files & Get Lesson JSON (Any AI — No API Key Needed)
You do **not** need to configure an API key to turn textbook files into interactive lessons. You can upload your files directly to any AI of your choice (**Google AI Studio / Gemini, ChatGPT, Claude, DeepSeek**, etc.):

1. **Prepare Your Unit Files:** If your PDF contains the whole textbook, open `Interactive_Studio_Builder.html`, drop the PDF, enter just the unit pages (e.g., `12-19`), and click **Apply Cut** -> **Save Cut PDF**.
2. **Prospect (1–3) & Vision (1–3) Series Recommendation:** If your lesson is from the **Prospect** or **Vision** series, upload these **4 files together** to your AI of choice for the richest, most accurate lesson:
   - **Student Book** (unit pages — dialogues, vocabulary, phonics, grammar & reading)
   - **Workbook** (matching unit pages — practice exercises & writing drills)
   - **Teacher's Guide** (matching unit pages — listening transcripts, classroom tips `tgNotes`, and verified answer keys)
   - **`example-lesson.json`** (included in the root of this repository)
3. **Attach the Prompt:** Copy the prompt from **`AI_JSON_PROMPT.md`** (also included at the root of this repo) and send it together with your files.
4. **Save & Publish:** Save the raw JSON response as `lessons/unit_name.json` (or open it in `Interactive_Studio_Builder.html` to attach MP3 audio and toggle features), then push to GitHub or export a standalone `.html` file.

---

### Step-by-Step Guide C: Browser Client (`Interactive_Studio_Builder.html`)
1. **Open the App:** Double-click `Interactive_Studio_Builder.html` in Chrome, Edge, Firefox, or Safari (no server or install required).
2. **Configure AI API (Tab: `2. API Connections`):**
   - Choose **Google Gemini** (`gemini-2.5-flash`, etc.) or **OpenAI-Compatible** (OpenAI, OpenRouter, Groq, Ollama, LM Studio).
   - Paste your API key and save the profile locally in your browser.
3. **Upload Files & Cut PDF Pages (Tab: `1. Files to JSON`):**
   - Upload textbook PDFs, images, or text/markdown notes (you can upload just files even with an empty Instruction Box).
   - For multi-page PDFs, enter page ranges such as `1-4, 7, 10-12` and click **Apply Cut** so only the exact unit pages are sent to the AI.
   - Click **Generate Lesson JSON** (or use the quick **Copy AI Prompt** / **Download `example-lesson.json`** buttons if sending to an external AI).
4. **Embed Audio & Toggle Features (Tab: `3. JSON Editor & HTML Builder`):**
   - Drag & drop MP3/WAV files to embed directly inside the standalone HTML (matched automatically to `tracks[]`).
   - Toggle classroom & student features (Exam Section, High Contrast, Highlight Text During Audio, Experimental AI Coach, Strict Grading, etc.) or pick a 1-click preset.
   - Queue multiple lessons in **Multi-Unit HTML Bundle** if you want several units inside one HTML file with a unit switcher.
5. **Preview & Export (Tab: `4. Live Preview`):**
   - Test both Teacher Mode and Student Mode live, then download your final self-contained `.html` file (or export `.json` into `lessons/` for GitHub).

---

### Step-by-Step Guide D: Node.js CLI (`studio-client.mjs`)
Requires **Node.js 18+**:
```bash
# 1. Inspect all CLI options
node studio-client.mjs --help

# 2. Save a reusable API profile locally (stored in .interactive-studio-client.json, gitignored)
node studio-client.mjs --save-api my-gemini --provider gemini --model gemini-2.5-flash --api-key "YOUR_KEY"

# 3. Generate a lesson .json + .html directly from uploaded textbook notes/images/PDF
node studio-client.mjs --files ./unit2_pages.pdf --prompt "Create Unit 2 lesson with 5 exam questions" --out-dir ./lessons

# 4. Build a single standalone HTML with embedded MP3s
node studio-client.mjs --build ./lessons/p2_u1_full.js --embed-audio ./audio --out ./dist/p2_u1_full.html

# 5. Build a Multi-Unit HTML bundle combining multiple lessons
node studio-client.mjs --multi ./lessons/u1.json,./lessons/u2.json --title "Full Semester Pack" --out ./dist/course_bundle.html

# 6. Recompile every lesson in lessons/ into dist/
npm run build:fast
```

---

### Step-by-Step Guide E: Windows Offline Neural TTS (`setup.bat` & `build-cli.bat`)
1. On Windows, double-click **`setup.bat`** once. It installs/verifies Node.js, Python 3.12, `.venv`, `kokoro-onnx`, and neural voice models (`models/`).
2. Put your lesson scripts in `lessons/` and optional custom MP3s in `audio/`.
3. Launch **`build-cli.bat`** to generate spoken MP3 tracks locally with Kokoro TTS, compile standalone `--embed` HTMLs, or start a local preview server at `http://localhost:8080`.

---

### Step-by-Step Guide F: Exam Section & Save Slots Inside Exported HTML
- **Exam Section (`📝 Exam / آزمون`):** When `enableExamSection` is turned on, students see an **Exam** button in the topbar (and any `type: "exam"` slides). Students enter their Name, Class, and Teacher Email, answer multiple-choice & written questions, click **Submit & Grade**, and export their answer sheet via **Copy**, **Download `.json`** (importable back into Progression Tracker), **Download `.txt`**, or **Send via Email (`mailto:`)**.
- **Save Slots & Latest-Save Memory (`💾 Save Slots`):** Every interaction automatically updates `Latest Auto-Save` alongside 3 manual slots (`Save Slot 1–3`). On reload or unit switch, the player inspects all slots and automatically restores whichever save has the newest timestamp.

---

<a id="persian-guide"></a>
## بخش دوم: راهنمای جامع فارسی و آموزش گام‌به‌گام (Persian Guide)

### این سیستم چگونه کار می‌کند؟ (معماری کلی)
پروژه **Interactive Lesson Studio** داده‌های آموزشی هر درس را از موتور نمایشگر جدا می‌کند تا بدون نیاز به سرور یا اینترنت دائمی، روی **مرورگر، GitHub Pages، Cloudflare Workers** و کامپیوتر شخصی اجرا شود:

1. **فایل‌های داده درس (`lessons/*.js` یا `lessons/*.json`):**
   هر درس یک ساختار JSON شامل اطلاعات پایه (`id`، `badge`، عنوان)، لیست فایل‌های صوتی و ویدیویی (`tracks` و `videos`)، نکات راهنمای دبیر (`tgNotes`)، اسلایدها (`slides`) و بخش اختیاری آزمون (`exam`) است. سیستم از **۱۷ نوع اسلاید تعاملی** پشتیبانی می‌کند (فلش‌کارت، مکالمه، گرامر، آواشناسی، کتاب کار، جمله‌سازی، جفت‌سازی، درک مطلب، املا، ویدیو، گردونه، تصویر تعاملی، ارزشیابی و آزمون).
2. **موتور مرکزی استودیو (`template.html`):**
   یک فایل HTML مستقل و هوشمند که داده‌های یک درس (یا مجموعه‌ای از چند درس برای بسته چنددرسی) را درون خود اجرا می‌کند و شامل دو محیط است:
   - **حالت دبیر (Teacher Mode):** نمایش مرحله‌ای پاسخ‌ها، قلم‌نوری و ماژیک، اشاره‌گر لیزری، خط‌کش تمرکز مطالعه، تایمر کلاس، انتخاب تصادفی دانش‌آموز و تابلوی امتیاز گروه‌ها.
   - **حالت دانش‌آموز (Student Mode):** تمام منوها، دستورالعمل‌ها، بازخوردها، واژه‌نامه دوزبانه، کارنامه و گزارش تکالیف کاملاً به **فارسی راست‌به‌چپ** نمایش داده می‌شوند، در حالی که متن‌های آموزشی زبان مقصد چپ‌به‌راست (`LTR`) می‌مانند.
3. **ساختار فایل‌های داخل این مخزن:**
   - `example-lesson.json` و `AI_JSON_PROMPT.md`: فایل JSON نمونه و پرامپت آماده برای ساخت سریع درس از روی فایل‌های کتاب توسط هر هوش مصنوعی دلخواه.
   - `Interactive_Studio_Builder.html`: نرم‌افزار کامل تحت مرورگر (بدون نیاز به نصب؛ شامل برش صفحات PDF، اتصال به API جیمینای/OpenAI، جاسازی MP3 و ساخت HTML تکی یا چنددرسی).
   - `studio-client.mjs`: ابزار خط فرمان Node.js برای تولید گروهی فایل‌های JSON و HTML.
   - `template.html` و `build.js`: هسته اصلی و کامپایلر تمام فایل‌های داخل پوشه `lessons/`.
   - `setup.bat` و `build-cli.bat`: اسکریپت‌های ویندوزی برای نصب خودکار و ساخت فایل‌های صوتی آفلاین با هوش مصنوعی Kokoro TTS.
   - `.github/workflows/build-pages.yml`: گردش‌کار خودکار گیت‌هاب برای ساخت و انتشار رایگان سایت در GitHub Pages.
   - `.gitignore`: محافظت خودکار از کلیدهای API و فایل‌های موقت هنگام آپلود در گیت‌هاب.

---

### راهنمای گام‌به‌گام ۱: ارسال مستقیم فایل‌ها به هر هوش مصنوعی و دریافت JSON (بدون نیاز به کلید API)
برای ساخت فایل درس، حتماً نیازی به تنظیم کلید API در برنامه ندارید. می‌توانید فایل‌های درس را مستقیم به **هوش مصنوعی دلخواه خود** (Gemini / Google AI Studio، ChatGPT، Claude، DeepSeek و...) بدهید و خروجی JSON بگیرید:

1. **برش صفحات درس (اختیاری):** اگر کل کتاب در یک PDF است، فایل `Interactive_Studio_Builder.html` را باز کنید، PDF را بکشید و رها کنید، شماره صفحات همان درس (مثلاً `12-19`) را وارد کرده و **Apply Cut** و سپس **Save Cut PDF** را بزنید.
2. **توصیه ویژه برای کتاب‌های Prospect (پایه ۷ تا ۹) و Vision (پایه ۱۰ تا ۱۲):**
   اگر درس شما از مجموعه‌های **Prospect** یا **Vision** است، برای دقیق‌ترین و کامل‌ترین خروجی، **هر ۴ فایل زیر را هم‌زمان** همراه با پرامپت به هوش مصنوعی بدهید:
   - **کتاب دانش‌آموز (Student Book):** صفحات همان درس (مکالمه، واژگان، گرامر، درک مطلب و آواشناسی)
   - **کتاب کار (Workbook):** تمرین‌های همان درس
   - **کتاب معلم / راهنمای تدریس (Teacher's Guide):** نکات تدریس (`tgNotes`)، متن فایل‌های صوتی (`tracks`) و کلید پاسخ‌های صحیح
   - **فایل نمونه `example-lesson.json`:** موجود در ریشه همین مخزن گیت‌هاب (تا هوش مصنوعی دقیقاً ساختار و فیلدهای استاندارد را رعایت کند)
3. **ارسال پرامپت آماده:** متن پرامپت داخل فایل **`AI_JSON_PROMPT.md`** را کپی کرده و همراه فایل‌ها ارسال کنید.
4. **ذخیره و انتشار:** خروجی JSON خام را با نام `lessons/unit_name.json` ذخیره کنید و در گیت‌هاب Push کنید (یا در `Interactive_Studio_Builder.html` صدا و امکانات را اضافه کرده و فایل HTML مستقل بسازید).

---

### راهنمای گام‌به‌گام ۲: آپلود در GitHub و راه‌اندازی سایت رایگان (GitHub Pages)
1. **ساخت مخزن (Repository):** وارد حساب GitHub خود شوید و یک مخزن جدید بسازید.
2. **آپلود فایل‌ها:** تمام فایل‌ها و پوشه‌های داخل این فایل ZIP (از جمله پوشه مخفی `.github` و فایل `.gitignore`) را در شاخه `main` آپلود یا Push کنید. *(فایل `.gitignore` اجازه نمی‌دهد کلیدهای API داخل `.env` یا `.interactive-studio-client.json` به اشتباه منتشر شوند.)*
3. **فعال‌سازی GitHub Pages:** در گیت‌هاب وارد مسیر زیر شوید:
   **Settings → Pages → Build and deployment → Source** و گزینه **GitHub Actions** را انتخاب کنید.
4. **انتشار خودکار:** بلافاصله گردش‌کار `build-pages.yml` اجرا شده، دستور `node build.js --no-tts` را روی پوشه `lessons/` اجرا می‌کند و تمام درس‌ها را همراه با صفحه فهرست دوزبانه (`index.html`) منتشر می‌کند.
5. **افزودن درس‌های جدید:** هر زمان فایل `.json` یا `.js` جدیدی در پوشه `lessons/` قرار دهید و Push کنید، سایت شما به‌صورت خودکار به‌روزرسانی می‌شود.

---

### راهنمای گام‌به‌گام ۳: ساخت درس از PDF با ابزار مرورگر (`Interactive_Studio_Builder.html`)
1. **باز کردن برنامه:** فایل `Interactive_Studio_Builder.html` را مستقیماً در مرورگر (Chrome / Edge / Firefox) باز کنید.
2. **تنظیم API (تب دوم - API Connections):**
   - نوع سرویس را روی **Google Gemini** یا **OpenAI-Compatible** (مانند OpenAI، OpenRouter، Groq یا Ollama محلی) بگذارید، کلید API خود را وارد و ذخیره کنید (کلید فقط در مرورگر خودتان ذخیره می‌شود).
3. **آپلود فایل و برش صفحات PDF (تب اول - Files to JSON):**
   - فایل PDF کتاب یا جزوه، تصویر یا متن خود را بارگذاری کنید (حتی با کادر دستور خالی هم می‌توانید فقط فایل بفرستید).
   - اگر PDF چندصفحه‌ای است، محدوده صفحات مورد نظر مثلاً `1-4, 7` را بنویسید و دکمه **Apply Cut** را بزنید تا فقط همان صفحات درس به هوش مصنوعی ارسال شوند.
   - دستورات دلخواه را بنویسید (یا پیش‌فرض را بگذارید) و **Generate Lesson JSON** را بزنید تا فایل درس ساخته شود.
4. **جاسازی صدا، تنظیم امکانات و بسته چنددرسی (تب سوم):**
   - فایل‌های MP3 یا WAV خود را رها کنید تا بر اساس نام یا شماره با ترک‌های درس تطبیق داده شده و مستقیماً داخل HTML نهایی ذخیره شوند.
   - بیش از ۶۴ قابلیت را روشن/خاموش کنید (مانند **بخش آزمون و ارسال پاسخ**، **حالت کنتراست بالا** در تم تیره یا روشن، **هایلایت خودکار متن هنگام پخش صدا**، یا **مربی هوش مصنوعی دانش‌آموز**).
   - می‌توانید چند فایل درس را در صف **Multi-Unit Bundle** قرار دهید تا همه آن‌ها در یک فایل HTML با منوی تغییر درس خروجی گرفته شوند.
5. **پیش‌نمایش و دانلود (تب چهارم):** خروجی را در حالت دبیر یا دانش‌آموز آزمایش کنید و فایل `*.html` نهایی را دانلود کنید.

---

### راهنمای گام‌به‌گام ۴: استفاده از نسخه خط فرمان Node.js (`studio-client.mjs`)
در صورتی که Node.js 18 یا بالاتر روی سیستم دارید:
```bash
# نمایش راهنمای دستورات
node studio-client.mjs --help

# ذخیره پروفایل API روی سیستم (در فایل gitignore شده)
node studio-client.mjs --save-api my-gemini --provider gemini --model gemini-2.5-flash --api-key "YOUR_KEY"

# ساخت JSON و HTML مستقیم از روی فایل PDF یا متن
node studio-client.mjs --files ./notes.pdf --prompt "ساخت درس اول همراه با ترجمه فارسی و آزمون" --out-dir ./lessons

# ساخت فایل HTML تک‌درسی همراه با فایل‌های صوتی
node studio-client.mjs --build ./lessons/p2_u1_full.js --embed-audio ./audio --out ./dist/lesson1.html

# ساخت فایل HTML چنددرسی (چند یونیت در یک فایل)
node studio-client.mjs --multi ./lessons/u1.json,./lessons/u2.json --title "بسته کامل ترم" --out ./dist/bundle.html
```

---

### راهنمای گام‌به‌گام ۵: تولید صدای آفلاین در ویندوز با Kokoro TTS
1. در ویندوز یک بار فایل **`setup.bat`** را اجرا کنید تا پیش‌نیازها و مدل‌های صوتی Kokoro به‌صورت خودکار نصب شوند.
2. فایل‌های درس را در `lessons/` و صداهای دلخواه را در `audio/` بگذارید.
3. فایل **`build-cli.bat`** را اجرا کنید تا منوی گرافیکی متنی برای ساخت همه درس‌ها، مدیریت کش صدا و اجرای سرور پیش‌نمایش محلی باز شود.

---

### راهنمای گام‌به‌گام ۶: بخش آزمون دانش‌آموز و سیستم اسلات ذخیره (Save Slots)
- **بخش آزمون و ارسال پاسخ‌ها به دبیر (`📝 آزمون`):** در فایل HTML نهایی، دکمه **آزمون** در نوار بالایی قرار دارد (در صورت فعال بودن گزینه `enableExamSection`). دانش‌آموز نام، کلاس و ایمیل دبیر را وارد می‌کند، به سؤالات تستی و تشریحی پاسخ می‌دهد، نمره تستی خود را می‌بیند و پاسخ‌ها را به‌صورت **کپی متن**، **دانلود فایل JSON** (قابل ایمپورت مستقیم در Progression Tracker دبیر)، **دانلود فایل متنی TXT** یا **ارسال با ایمیل** برای دبیر می‌فرستد.
- **اسلات‌های ذخیره و خواندن آخرین ذخیره (`💾 اسلات‌های ذخیره`):** پیشرفت دانش‌آموز علاوه‌بر ذخیره خودکار لحظه‌ای (`Latest Auto-Save`) در ۳ اسلات دستی نیز قابل ذخیره و بازیابی است. هنگام باز شدن صفحه یا تغییر درس در بسته‌های چنددرسی، حافظه برنامه به‌صورت خودکار **جدیدترین ذخیره ثبت‌شده** را تشخیص داده و بازیابی می‌کند.

---

### نکات مهم و رفع اشکال
- **امنیت کلید API:** هرگز کلید API خود را داخل سورس درس یا مخزن عمومی قرار ندهید. فایل `.gitignore` از فایل‌های تنظیمات محلی محافظت می‌کند.
- **مربی هوش مصنوعی دانش‌آموز (آزمایشی):** این قابلیت برای پاسخ‌گویی به سرور زنده (مانند نسخه وب استودیو یا Cloudflare Worker دارای کلید API) نیاز دارد و در فایل‌های کاملاً آفلاین بدون سرور در دسترس نخواهد بود.
- **حذف کش یا ریست درس:** اگر تغییرات جدید را نمی‌بینید، از بخش `تنظیمات -> ذخیره و بازیابی` وضعیت اسلات‌ها را بررسی یا بازیابی کنید.
