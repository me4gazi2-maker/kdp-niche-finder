# KDP Niche Finder (تطبيق مجاني للبحث عن نيتشات أمازون KDP)

مشروع متكامل يتكون من:
1. **`mobile/`** — تطبيق جوال بـ **Flutter** (Android & iOS) بواجهة عربية RTL كاملة، يدعم العمل المباشر عبر الـ APIs المجانية أو الربط مع الـ Backend.
2. **`backend/`** — خادم **FastAPI** خفيف مع قاعدة بيانات **SQLite** ونظام **Caching** ودمج للـ APIs المجانية + خيار **BYOK** (Bring Your Own Key) للخدمات المتقدمة.

## مصادر الـ API المدمجة

| المصدر | التكلفة | الوظيفة |
|---|---|---|
| **Amazon Autocomplete** (`completion.amazon.com`) | مجاني بدون مفتاح | استخراج الكلمات طويلة الذيل (`a-z`) في Kindle/Books عبر 8 أسواق |
| **Open Library API** | مجاني بدون مفتاح | كتب المنافسين، الصفحات، السنوات، الأغلفة، التقييمات |
| **Gutendex API** | مجاني بدون مفتاح | كتب الملكية العامة (Public Domain) القابلة للنشر على KDP |
| **Google Books API** | مجاني (يفضّل إضافة مفتاح مجاني لتفادي 429) | بيانات الكتب والتصنيفات والأسعار |
| **RapidAPI (Real-Time Amazon Data)** | اختياري (BYOK) | نتائج أمازون الحية مع ASIN والسعر وعدد المراجعات |
| **Keepa API** | اختياري (BYOK) | تاريخ الـ BSR والأسعار الحية |

## تشغيل الـ Backend (FastAPI)

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

الاختبارات:
```bash
python3 -m unittest discover -s tests -v
```

## تشغيل تطبيق الجوال (Flutter)

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

لبناء ملف APK للأندرويد:
```bash
flutter build apk --release
```

## ربط التطبيق بالـ Backend
* على محاكي أندرويد: `http://10.0.2.2:8000`
* على جهاز حقيقي بنفس الشبكة: `http://<YOUR_PC_LOCAL_IP>:8000`
* أو عطّل خيار "استخدام خادم FastAPI Backend" من شاشة الإعدادات ليشتغل التطبيق مباشرة عبر الـ APIs المجانية من الهاتف!

## ترخيص الفكرة والمرجعية
مستوحى من بنية المشاريع المفتوحة بترخيص MIT مثل `rxpelle/kdp-scout` و`ngfw/amazon-niche-finder`.
