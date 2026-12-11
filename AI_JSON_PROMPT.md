# AI Lesson File-to-JSON Prompt & Guide (English & فارسی)

## How to Send Just Files & Get a Valid Lesson JSON (Any AI — Zero API Setup)
1. **Prepare your files:** Extract or cut just the target unit pages from your textbook PDF (you can use `Interactive_Studio_Builder.html` -> **Apply Cut** -> **Save Cut PDF**).
2. **Recommendation for Prospect (1–3) & Vision (1–3) Textbooks:**
   Upload these **4 files together** to your AI of choice (Google AI Studio / Gemini, ChatGPT, Claude, DeepSeek):
   1. **Student Book** (unit pages)
   2. **Workbook** (matching unit exercises)
   3. **Teacher's Guide** (listening scripts, `tgNotes` teaching tips & answer keys)
   4. **`example-lesson.json`** (from the root of this repository)
3. **Copy & Paste the Prompt below** along with your uploaded files.
4. Save the returned raw JSON as `lessons/<unit_id>.json` and push to GitHub (or load it into `Interactive_Studio_Builder.html` to embed audio & export standalone HTML).

---

## راهنمای فارسی: ارسال مستقیم فایل به هر هوش مصنوعی و دریافت JSON
1. اگر فایل PDF کل کتاب را دارید، ابتدا صفحات درس مورد نظر را جدا کنید (با ابزار برش PDF داخل `Interactive_Studio_Builder.html`).
2. **توصیه برای کتب Prospect (۱ تا ۳) و Vision (۱ تا ۳):**
   برای دریافت کامل‌ترین و دقیق‌ترین خروجی، **هر ۴ مورد زیر را هم‌زمان** همراه با پرامپت زیر به هوش مصنوعی دلخواه خود بدهید:
   - **کتاب دانش‌آموز (Student Book)** صفحات همان درس
   - **کتاب کار (Workbook)** صفحات همان درس
   - **کتاب معلم / راهنمای تدریس (Teacher's Guide)** (شامل متن فایل‌های صوتی و کلید پاسخ‌ها)
   - **فایل نمونه `example-lesson.json`** (موجود در کنار همین فایل)
3. پرامپت زیر را کپی کرده و همراه فایل‌ها ارسال کنید و خروجی JSON را در پوشه `lessons/` ذخیره نمایید.

---

## Copy-Paste Prompt

```text
Please convert the attached textbook/lesson files into ONE pure, strictly valid JSON file for Interactive Lesson Studio.

Instructions:
1. Follow the exact field names, structure, and conventions of the attached `example-lesson.json` (and the schema below).
2. Output ONLY raw valid JSON (no JavaScript functions, no `window.LESSON_DATA =`, no extra explanation outside the JSON).
3. If I uploaded a **Student Book**, **Workbook**, and **Teacher's Guide** (such as **Prospect 1–3** or **Vision 1–3**):
   - Extract dialogues, vocabulary, pronunciation/phonics, reading passages, and grammar rules from the **Student Book**.
   - Convert the matching exercises into `workbook`, `matching`, `unscramble`, and `dictation` slides from the **Workbook**.
   - Extract audio/listening transcripts into `tracks[].script`, classroom teaching methodology tips into `tgNotes[]`, and verified answer keys from the **Teacher's Guide**.
4. Ensure every `trackId` in slides exists inside `tracks[]`, every `ans` exactly matches an entry inside `opts[]`, and include natural Persian (`fa`, `subtitleFa`, `ruleFa`) translations for students.
5. Include an `assessment` self-check quiz and an `exam` section (`exam.questions` and/or `type: "exam"` slide) with both `mcq` and short `text` questions.

Required top-level JSON structure:
- id (lowercase slug, e.g. "p2_u1")
- badge (e.g. "P2 U1")
- shortTitle, pageTitle, introSpeech
- tracks: [{ id, num, label, script: [{ role, text }] }]
- tgNotes: [{ title, slideIndex, html }]
- slides: array using types: overview, flashcards, conversation, practice, phonics, listening, workbook, unscramble, matching, reading, dictation, grammar, spinner, assessment, exam
- exam: { questions: [{ id, type: "mcq"|"text", q, opts?, ans?, explain?, points }] }
```
