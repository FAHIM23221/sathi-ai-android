# Sathi AI (সাথী AI) — Android Companion App

<p align="center">
  <img src="assets/sathi_ai_logo.png" alt="Sathi AI Logo" width="128" />
</p>

`@Stonic_AI`-এর আদলে তৈরি একটি **Flutter Android AI অ্যাসিস্ট্যান্ট** (ডিফল্ট বাংলা + ইংরেজি মিক্স, Gemini API এবং লোকাল-ফার্স্ট + অপশনাল Supabase ক্লাউড সিঙ্ক)।

## সরাসরি APK ডাউনলোড (`v1.8.0` — YouTube Play, Search Bar, Video Seek & Auto Camera)
- **[Sathi-AI-v1.8.0-arm64-v8a.apk (19.4 MB)](https://github.com/FAHIM23221/sathi-ai-android/raw/main/apk/Sathi-AI-v1.8.0-arm64-v8a.apk)** — বেশিরভাগ আধুনিক Android ফোনের জন্য *(রিকমেন্ডেড)*
- **[Sathi-AI-v1.8.0-armeabi-v7a.apk (17.1 MB)](https://github.com/FAHIM23221/sathi-ai-android/raw/main/apk/Sathi-AI-v1.8.0-armeabi-v7a.apk)** — পুরোনো 32-bit Android ফোনের জন্য

## মূল ফিচারসমূহ
- **স্মার্ট অটোমেশন ও Accessibility কন্ট্রোল (`v1.8.0`):**
  - **YouTube সরাসরি ভিডিও প্লে:** "ইউটিউব ওপেন করে নির্দিষ্ট গান/ভিডিও প্লে করো" বললে টপ ভিডিও আইডি বের করে সরাসরি প্লে করে (`vnd.youtube:` — Accessibility ছাড়াই কাজ করে!)।
  - **সার্চ বার অটোমেশন:** যেকোনো অ্যাপের (YouTube, Facebook, WhatsApp, Play Store, Chrome বা চালু থাকা অ্যাপ) সার্চ বারে গিয়ে অটো লিখে সার্চ।
  - **ভিডিও ±১০s স্কিপ/কাট:** "ভিডিও ১০ সেকেন্ড কাটো/পিছনে নাও" বললে Accessibility ডাবল-ট্যাপ জেসচার দিয়ে ঠিক ১০/২০/৩০ সেকেন্ড সামনে-পিছে করে।
  - **অটো ক্যামেরা ছবি ও ভিডিও:** "ক্যামেরা ওপেন করে ছবি ক্লিক করো" বা "ভিডিও শুরু/বন্ধ করো" বললে ক্যামেরা খুলে অটো শাটার/রেকর্ড ক্লিক করে। *(অটো ক্লিক/সার্চ/±১০s স্কিপের জন্য `SETTING` → **স্মার্ট অটোমেশন (Accessibility)** চালু করুন।)*
- **Gemini Native Audio Mic (`v1.7.0`):** Android `SpeechRecognizer` ছাড়াই সরাসরি অডিও (`AAC/M4A`) শুনে Banglish বোঝে — কোনো বীপ বা ব্লিঙ্কিং নেই, ১ ট্যাপে শুরু ও ১ ট্যাপে পাঠানো (`SETTING`-এ টগলসহ; API Key থাকলে অটো চালু)।
- **ভলিউম, ডিসপ্লে ও মিডিয়া কন্ট্রোল (`v1.7.0`):** ভয়েস বা চ্যাটেই `volume up/down/mute/unmute/70%`, `ভলিউম ৫০%`, `ব্রাইটনেস`, `গান পজ/চালাও/পরের গান/আগের গান`।
- **ভয়েস আয়-খরচ ট্র্যাকার (`v1.7.0`, BDT ৳):** "আজকে ১৫০ টাকা রিকশা" বললেই অটো সেভ; `SKILLS` ট্যাবে আজকের খরচ, মাসের খরচ, আয় সামারি, দ্রুত `+` যোগ/ডিলিট এবং অফলাইন JSON ব্যাকআপ/রিস্টোর।
- **ভয়েস রিপ্লাই ও স্থির মাইক ফিক্স (`v1.6.0`):** কথা বলে ১.৬ সেকেন্ড থামলেই অটো-সেন্ড, `isFinal` ছাড়াও ট্রান্সক্রিপ্ট ফ্লাশ, ট্যাপ-টু-সেন্ড পিল, স্মার্ট এরর মেসেজ ও স্থির Tap-to-Talk ডিফল্ট (পুরোনো ব্লিঙ্কিং সেটিং অটো-মাইগ্রেশনসহ)।
- **দৈনিক ব্রিফিং (`v1.5.0`):** বাংলাদেশের ৮টি শহরের লাইভ আবহাওয়া (Open-Meteo) ও ৫ ওয়াক্ত নামাজের সময় (AlAdhan) — কোনো API Key ছাড়াই।
- **স্মার্ট রুটিন (`v1.5.0`):** ১ ট্যাপ বা ভয়েসেই একাধিক কাজ (`গুড মর্নিং`, `গুড নাইট`, `ফোকাস মোড 25m`, `ফ্ল্যাশ অ্যালার্ট`)।
- **প্রো-অ্যাক্টিভ কেয়ার নোটিফিকেশন (`v1.5.0`):** সকাল ৯টা ও রাত ১১:৩০-এ দৈনিক নোটিফিকেশন চেক-ইন (`SETTING`-এ টেস্ট বাটনসহ)।
- **Share to Sathi, চ্যাট সার্চ, মুড ডায়েরি, ৪-সংখ্যার পিন লক ও অফলাইন JSON ব্যাকআপ/রিস্টোর (`v1.5.0`)।**
- **HD ভয়েস ফিক্স ও স্থির `LIVE` মাইক (`v1.4.0`):** `AudioPlayer`-এ HD A2DP মিডিয়া অডিও রাউটিং + স্পিচ লক যাতে Bluetooth/স্পিকারে ভয়েস কখনো বিকৃত বা কল-মোডে না নামে, এবং ফ্লিকারিং ছাড়া স্থির সবুজ `LIVE` মাইক বাটন।
- **কাস্টম অ্যাপ লোগো (`v1.3.0`):** সাথীর গ্লোয়িং অর্ভের সাথে মিলিয়ে Adaptive Icon (`mdpi`–`xxxhdpi` + round icon)।
- **বীপ ছাড়া অলওয়েজ-অন মাইক্রোফোন (`v1.3.0`):** অ্যাপ খোলা থাকলে `SpeechRecognizer`-এর বীপ সাউন্ড মিউট রেখে চুপচাপ লাইভ (`LIVE`) শুনতে থাকে, সাথী কথা বলার সময় থামে এবং বলা শেষ হলে আবার চালু হয়। ব্যাকগ্রাউন্ডে গেলে সিস্টেম সাউন্ড আগের মতো ফিরিয়ে দেয়।
- **Gemini অটো-ফলব্যাক (`v1.3.0`):** `503`/`429` "high demand" স্পাইক হলে নিজেই বিকল্প Flash/TTS মডেলে রাইট্রাই করে।
- **সরাসরি ফোন কন্ট্রোল (`v1.2.0`):** চ্যাট বা ভয়েস থেকেই ক্যামেরা খোলা (`open camera` / `ক্যামেরা খোলো`), গ্যালারি, টর্চ/ফ্ল্যাশলাইট অন-অফ, অ্যালার্ম/টাইমার, Wi-Fi/Settings, কল ডায়াল এবং YouTube, WhatsApp, Facebook, Chrome, bKash, Nagad-সহ যেকোনো ইনস্টল করা অ্যাপ চালু করার সুবিধা।
- **Stonic-স্টাইল ন্যাচারাল AI ভয়েস (`v1.1.0`):** **Gemini 3.8 Neural TTS** (`gemini-3.8-flash-lite-tts` / `gemini-3.8-flash-tts`) — মুড ও গভীর রাত অনুযায়ী ইমোশনাল মানুষের মতো ভয়েস (`Aoede`, `Sulafat`, `Leda`, `Kore`, `Zephyr`, `Charon`, `Puck`, `Fenrir`, `Orus`)। একই Gemini API Key দিয়েই চলে; অফলাইন বা Key না থাকলে সিস্টেম TTS ফলব্যাক।
- **অ্যানিমেটেড Sathi Orb (`VOICE`):** মুড, ভয়েস ইনপুট ও স্পিকিং সাউন্ড লেভেল অনুযায়ী গ্লোয়িং অ্যানিমেশন।
- **বাংলা + ইংরেজি ভয়েস চ্যাট:** `speech_to_text` (`bn_BD` / `bn_IN` / `en_US`) এবং ন্যাচারাল Neural TTS।
- **পারসিস্টেন্ট মেমোরি (`MEMORY`):** কথোপকথন থেকে নাম, অভ্যাস, পছন্দ, পরিবার ও ঘটনা নিজেই সেভ করে রাখে।
- **স্কিলস ও অ্যাওয়্যারনেস (`SKILLS`):**
  - আসল Android ব্যাটারি ও সময় সচেতনতা (লো-ব্যাটারি/গভীর রাতের কেয়ার চেক-ইন)
  - টু-ডু / রিমাইন্ডার লিস্ট
  - ক্যামেরা / গ্যালারি ভিশন (Gemini Multimodal)
  - Google সার্চ, YouTube সার্চ, Maps এবং কুইক ডায়াল
- **ক্যারেক্টার ও পার্সোনালিটি (`PERSONA`):** **সাথী (Sathi)**, **জারভিস (Jarvis)**, **বন্ধু (Bondhu)** এবং কাস্টম ক্যারেক্টার তৈরি করার সুবিধা।
- **সেটিংস ও ক্লাউড সিঙ্ক (`SETTING`):**
  - Gemini API Key (Google AI Studio থেকে ফ্রি Key বসিয়ে টেস্ট করা যায়; Key ছাড়াও স্মার্ট ডেমো মোডে চলে)
  - ডিফল্ট মডেল: `gemini-3.5-flash-lite` (প্রেসেট: `gemini-3.8-flash`, `gemini-helium`, `gemini-2.5-flash-lite`)
  - অপশনাল **Supabase** ব্যাকআপ/রিস্টোর (অ্যাপের ভেতর থেকেই SQL কপি করা যায়)

## Supabase Cloud Sync (অপশনাল)
Supabase SQL Editor-এ নিচের SQL চালিয়ে Project URL ও Anon Key অ্যাপের `SETTING` ট্যাবে বসান:

```sql
create table if not exists public.sathi_sync (
  user_id text primary key,
  memories jsonb default '[]'::jsonb,
  tasks jsonb default '[]'::jsonb,
  updated_at timestamptz default now()
);
alter table public.sathi_sync enable row level security;
create policy "Allow anon personal sync" on public.sathi_sync
  for all using (true) with check (true);
```

## বিল্ড ও রান
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
*(চাইলে বিল্ডের সময় `--dart-define=GEMINI_API_KEY=YOUR_KEY` পাস করতে পারেন।)*
